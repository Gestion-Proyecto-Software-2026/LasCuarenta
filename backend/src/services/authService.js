const bcrypt = require("bcrypt");
const crypto = require("crypto");
const pool = require("../models/db");
const { enviarCorreo } = require("../utils/mailer");
const { construirCorreoRecuperacion } = require("../utils/correoRecuperacion");

// El cliente nunca manda la contraseña en claro: envía su SHA-256 en hex
// (64 caracteres). El backend aplica bcrypt sobre ese hash antes de guardarlo
// (ver docs/analisis_funcional_app.md §5): ni lo que viaja por la red ni lo
// que se guarda en la base de datos sirve por sí solo como contraseña.
const SALT_ROUNDS = Number(process.env.BCRYPT_SALT_ROUNDS || 10);
const CODIGO_TTL_MIN = Number(process.env.RECOVERY_CODE_TTL_MIN || 15);
// Intentos fallidos que admite cada código antes de dejar de valer.
const MAX_INTENTOS_CODIGO = Number(process.env.RECOVERY_MAX_ATTEMPTS || 5);
// Códigos que se pueden pedir para una misma cuenta en una hora: evita usar
// el formulario para llenar de correos el buzón de otra persona.
const MAX_CODIGOS_HORA = Number(process.env.RECOVERY_MAX_PER_HOUR || 3);

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const HASH_RE = /^[a-f0-9]{64}$/i;
const CODIGO_RE = /^\d{6}$/;

class AuthError extends Error {
  constructor(status, mensaje) {
    super(mensaje);
    this.status = status;
  }
}

function validarEmail(email) {
  if (typeof email !== "string" || !EMAIL_RE.test(email)) {
    throw new AuthError(400, "email inválido");
  }
}

function validarPasswordHash(hash) {
  if (typeof hash !== "string" || !HASH_RE.test(hash)) {
    throw new AuthError(
      400,
      "password_hash inválido: se espera SHA-256 en hexadecimal",
    );
  }
}

function generarCodigo() {
  return crypto.randomInt(0, 1_000_000).toString().padStart(6, "0");
}

function hashCodigo(codigo) {
  return crypto.createHash("sha256").update(codigo).digest("hex");
}

async function registrar({ email, password_hash, nombre_visible }) {
  validarEmail(email);
  validarPasswordHash(password_hash);

  const nombreVisible =
    typeof nombre_visible === "string" ? nombre_visible.trim() : "";
  if (!nombreVisible) throw new AuthError(400, "nombre_visible inválido");

  const emailNorm = email.toLowerCase();
  const hashAlmacenado = await bcrypt.hash(password_hash, SALT_ROUNDS);

  try {
    const { rows } = await pool.query(
      `INSERT INTO usuarios (email, password_hash, nombre_visible)
       VALUES ($1, $2, $3)
       RETURNING id, email, nombre_visible`,
      [emailNorm, hashAlmacenado, nombreVisible],
    );
    return rows[0];
  } catch (err) {
    if (err.code === "23505") {
      throw new AuthError(409, "el correo ya está registrado");
    }
    throw err;
  }
}

async function login({ email, password_hash }) {
  validarEmail(email);
  validarPasswordHash(password_hash);

  const { rows } = await pool.query(
    "SELECT id, email, nombre_visible, password_hash FROM usuarios WHERE email = $1",
    [email.toLowerCase()],
  );
  const usuario = rows[0];
  if (!usuario) throw new AuthError(401, "credenciales inválidas");

  const coincide = await bcrypt.compare(password_hash, usuario.password_hash);
  if (!coincide) throw new AuthError(401, "credenciales inválidas");

  return {
    id: usuario.id,
    email: usuario.email,
    nombre_visible: usuario.nombre_visible,
  };
}

// Envía el código por correo. Si falla, el fallo no puede llegar al cliente
// (solo pasaría con cuentas que existen y revelaría cuáles están
// registradas): se deja en el log y se borra el código que nadie va a recibir.
async function enviarCodigo(usuario, email, codigo, codigoHash) {
  const usuarioId = usuario.id;
  try {
    await enviarCorreo({
      to: email,
      ...construirCorreoRecuperacion({
        nombre: usuario.nombre_visible,
        codigo,
        minutos: CODIGO_TTL_MIN,
      }),
    });
  } catch (err) {
    console.error("No se pudo enviar el correo de recuperación:", err);
    try {
      await pool.query(
        "DELETE FROM codigos_recuperacion WHERE usuario_id = $1 AND codigo_hash = $2",
        [usuarioId, codigoHash],
      );
    } catch (errBorrado) {
      console.error("No se pudo borrar el código no enviado:", errBorrado);
    }
  }
}

const MENSAJE_RECUPERACION =
  "si el correo existe, se ha enviado un código de recuperación";

async function solicitarRecuperacion({ email }) {
  validarEmail(email);
  const emailNorm = email.toLowerCase();

  const { rows } = await pool.query(
    "SELECT id, nombre_visible FROM usuarios WHERE email = $1",
    [emailNorm],
  );
  const usuario = rows[0];

  // Se responde siempre lo mismo exista o no la cuenta, para no filtrar qué
  // correos están registrados.
  if (usuario) {
    const { rows: recientes } = await pool.query(
      `SELECT count(*)::int AS n FROM codigos_recuperacion
       WHERE usuario_id = $1 AND creado_en > now() - interval '1 hour'`,
      [usuario.id],
    );
    if (recientes[0].n >= MAX_CODIGOS_HORA) {
      // Misma respuesta que siempre: un 429 aquí revelaría que la cuenta existe.
      console.warn(
        `Recuperación: límite de ${MAX_CODIGOS_HORA} códigos por hora alcanzado para ${usuario.id}`,
      );
      return { mensaje: MENSAJE_RECUPERACION };
    }

    // Solo vale el último código pedido: los anteriores se invalidan.
    await pool.query(
      "UPDATE codigos_recuperacion SET usado = true WHERE usuario_id = $1 AND usado = false",
      [usuario.id],
    );

    const codigo = generarCodigo();
    const codigoHash = hashCodigo(codigo);
    const expiraEn = new Date(Date.now() + CODIGO_TTL_MIN * 60_000);
    await pool.query(
      `INSERT INTO codigos_recuperacion (usuario_id, codigo_hash, expira_en)
       VALUES ($1, $2, $3)`,
      [usuario.id, codigoHash, expiraEn],
    );
    // No se espera al envío: con un SMTP real tarda alrededor de un segundo, y
    // esa diferencia de tiempo con las cuentas que no existen revelaría cuáles
    // están registradas. Los fallos se tratan dentro de enviarCodigo.
    enviarCodigo(usuario, emailNorm, codigo, codigoHash);
  }

  return { mensaje: MENSAJE_RECUPERACION };
}

async function restablecerPassword({ email, codigo, password_hash }) {
  validarEmail(email);
  validarPasswordHash(password_hash);
  if (typeof codigo !== "string" || !CODIGO_RE.test(codigo)) {
    throw new AuthError(400, "código inválido o caducado");
  }
  const emailNorm = email.toLowerCase();

  const { rows: usuarios } = await pool.query(
    "SELECT id FROM usuarios WHERE email = $1",
    [emailNorm],
  );
  const usuario = usuarios[0];
  if (!usuario) throw new AuthError(400, "código inválido o caducado");

  // Cada intento, acierte o no, gasta uno de los intentos del código vigente;
  // al llegar al máximo el código queda usado. Se hace en una sola sentencia
  // para que varias peticiones a la vez no puedan saltarse el límite.
  const { rows: vigentes } = await pool.query(
    `UPDATE codigos_recuperacion
     SET intentos = intentos + 1, usado = (intentos + 1 >= $2)
     WHERE usuario_id = $1 AND usado = false AND expira_en > now() AND intentos < $2
     RETURNING id, codigo_hash`,
    [usuario.id, MAX_INTENTOS_CODIGO],
  );
  const hashRecibido = hashCodigo(codigo);
  if (!vigentes.some((c) => c.codigo_hash === hashRecibido)) {
    throw new AuthError(400, "código inválido o caducado");
  }

  const hashAlmacenado = await bcrypt.hash(password_hash, SALT_ROUNDS);

  await pool.query("UPDATE usuarios SET password_hash = $1 WHERE id = $2", [
    hashAlmacenado,
    usuario.id,
  ]);
  // Invalida también cualquier otro código pendiente para esa cuenta.
  await pool.query(
    "UPDATE codigos_recuperacion SET usado = true WHERE usuario_id = $1 AND usado = false",
    [usuario.id],
  );

  return { mensaje: "contraseña actualizada" };
}

module.exports = {
  AuthError,
  registrar,
  login,
  solicitarRecuperacion,
  restablecerPassword,
};
