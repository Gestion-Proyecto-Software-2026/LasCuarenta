const nodemailer = require("nodemailer");

// Sin límites, nodemailer espera hasta 2 minutos a un servidor SMTP que no
// responde, y la petición POST /auth/recuperar se queda colgada todo ese rato.
const TIMEOUT_MS = 10_000;

let transporter;

function getTransporter() {
  if (!transporter) {
    transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port: Number(process.env.SMTP_PORT || 587),
      secure: process.env.SMTP_SECURE === "true",
      auth: process.env.SMTP_USER
        ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
        : undefined,
      connectionTimeout: TIMEOUT_MS,
      greetingTimeout: TIMEOUT_MS,
      socketTimeout: TIMEOUT_MS,
    });
  }
  return transporter;
}

// html es opcional; si va, el correo lleva las dos versiones y cada cliente
// muestra la que sepa.
async function enviarCorreo({ to, subject, text, html }) {
  await getTransporter().sendMail({
    from: process.env.SMTP_FROM || "no-reply@cartas-online.local",
    to,
    subject,
    text,
    ...(html ? { html } : {}),
  });
}

// Comprueba al arrancar que el servidor SMTP responde y acepta las
// credenciales. No lanza nunca: el backend debe arrancar igual, pero queda
// avisado en el log que el correo de recuperar contraseña no va a llegar.
async function verificarConexion() {
  if (!process.env.SMTP_HOST) {
    console.warn(
      "SMTP_HOST no está definido: el correo de recuperar contraseña no se enviará",
    );
    return false;
  }
  try {
    await getTransporter().verify();
    console.log(
      `Servidor SMTP ${process.env.SMTP_HOST}:${process.env.SMTP_PORT || 587} disponible`,
    );
    return true;
  } catch (err) {
    console.warn(
      `No se pudo conectar con el servidor SMTP ${process.env.SMTP_HOST}: ${err.message}. ` +
        "El correo de recuperar contraseña no se enviará hasta que se corrija.",
    );
    return false;
  }
}

module.exports = { enviarCorreo, verificarConexion };
