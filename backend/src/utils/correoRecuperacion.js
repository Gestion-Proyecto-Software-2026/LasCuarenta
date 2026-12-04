// Correo del código de recuperación de contraseña (PBI-24, #199).
//
// Los clientes de correo (Gmail, Outlook, móvil) ignoran las hojas de estilo y
// gran parte del CSS moderno: por eso la maquetación va con tablas y estilos
// en línea, sin imágenes externas ni JavaScript. Los colores son los del
// juego: tapete verde (ui/mesa/tapete_mesa.gd), dorado, papel y tinta
// (ui/reglas/panel_reglas.gd). Siempre se manda también la versión en texto
// plano para los clientes que no muestran HTML.

const COLOR = {
  tapete: "#297a42",
  tapeteOscuro: "#08291a",
  dorado: "#b8860b",
  papel: "#fdf9ec",
  pestana: "#d9c9a2",
  tinta: "#1b1612",
  marron: "#44281a",
};

const ASUNTO = "Recupera tu contraseña — Cartas Online";

function escaparHtml(texto) {
  return String(texto)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function construirTexto({ nombre, codigo, minutos }) {
  const saludo = nombre ? `Hola, ${nombre}:` : "Hola:";
  return [
    saludo,
    "",
    "Has pedido cambiar la contraseña de tu cuenta de Cartas Online.",
    "Escribe este código en el juego, en la pantalla «¿Has olvidado tu contraseña?»:",
    "",
    `    ${codigo}`,
    "",
    `Vale ${minutos} minutos y solo se puede usar una vez.`,
    "",
    "Si no lo has pedido tú, ignora este correo: tu contraseña no cambia.",
    "",
    "— Cartas Online · Guiñote, Mus y Tute",
  ].join("\n");
}

function construirHtml({ nombre, codigo, minutos }) {
  const saludo = nombre ? `Hola, ${escaparHtml(nombre)}:` : "Hola:";
  // Las cifras se separan con letter-spacing y no con espacios, para que al
  // copiar el código se pegue seguido.
  const codigoSeguro = escaparHtml(codigo);
  const fuente =
    "font-family:Georgia,'Times New Roman',serif;color:" + COLOR.tinta + ";";

  return `<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<title>${ASUNTO}</title>
</head>
<body style="margin:0;padding:0;background-color:${COLOR.tapeteOscuro};">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">Tu código para cambiar la contraseña: ${codigoSeguro}. Vale ${minutos} minutos.</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:${COLOR.tapeteOscuro};background-image:radial-gradient(circle at top,${COLOR.tapete},${COLOR.tapeteOscuro});">
  <tr>
    <td align="center" style="padding:32px 12px;">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:480px;background-color:${COLOR.papel};border:2px solid ${COLOR.dorado};border-radius:12px;">
        <tr>
          <td align="center" style="padding:28px 24px 20px;background-color:${COLOR.tapete};border-radius:10px 10px 0 0;border-bottom:3px solid ${COLOR.dorado};">
            <div style="font-family:Georgia,'Times New Roman',serif;font-size:28px;font-weight:bold;letter-spacing:1px;color:${COLOR.papel};">Cartas Online</div>
            <div style="font-family:Georgia,'Times New Roman',serif;font-size:14px;letter-spacing:3px;text-transform:uppercase;color:${COLOR.pestana};padding-top:6px;">Guiñote &middot; Mus &middot; Tute</div>
          </td>
        </tr>
        <tr>
          <td style="padding:28px 28px 8px;${fuente}font-size:17px;line-height:1.5;">
            <p style="margin:0 0 12px;">${saludo}</p>
            <p style="margin:0;">Has pedido cambiar la contraseña de tu cuenta. Escribe este código en el juego, en la pantalla <strong>«¿Has olvidado tu contraseña?»</strong>:</p>
          </td>
        </tr>
        <tr>
          <td align="center" style="padding:20px 28px;">
            <table role="presentation" cellpadding="0" cellspacing="0" border="0">
              <tr>
                <td align="center" style="padding:16px 18px 16px 28px;background-color:#ffffff;border:2px dashed ${COLOR.dorado};border-radius:10px;font-family:'Courier New',Courier,monospace;font-size:36px;font-weight:bold;letter-spacing:10px;color:${COLOR.marron};">${codigoSeguro}</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td style="padding:0 28px 24px;${fuente}font-size:15px;line-height:1.5;">
            <p style="margin:0 0 16px;text-align:center;">Vale <strong>${minutos} minutos</strong> y solo se puede usar una vez.</p>
            <p style="margin:0;padding:12px 14px;background-color:${COLOR.pestana};border-radius:8px;font-size:14px;color:${COLOR.marron};">Si no lo has pedido tú, ignora este correo: tu contraseña no cambia y nadie puede usarla sin este código.</p>
          </td>
        </tr>
        <tr>
          <td align="center" style="padding:16px 24px 20px;border-top:1px solid ${COLOR.pestana};font-family:Georgia,'Times New Roman',serif;font-size:12px;color:${COLOR.marron};">
            Correo automático de Cartas Online. No respondas a este mensaje.
          </td>
        </tr>
      </table>
    </td>
  </tr>
</table>
</body>
</html>`;
}

// nombre puede faltar (se saluda sin él); codigo es la cadena de 6 cifras.
function construirCorreoRecuperacion({ nombre, codigo, minutos }) {
  const datos = {
    nombre: nombre ? String(nombre).trim() : "",
    codigo,
    minutos,
  };
  return {
    subject: ASUNTO,
    text: construirTexto(datos),
    html: construirHtml(datos),
  };
}

module.exports = { construirCorreoRecuperacion, escaparHtml };
