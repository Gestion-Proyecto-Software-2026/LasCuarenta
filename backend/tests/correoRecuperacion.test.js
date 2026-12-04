const {
  construirCorreoRecuperacion,
  escaparHtml,
} = require("../src/utils/correoRecuperacion");

describe("construirCorreoRecuperacion", () => {
  const correo = construirCorreoRecuperacion({
    nombre: "Ana",
    codigo: "042917",
    minutos: 15,
  });

  it("lleva asunto, versión en texto plano y versión HTML", () => {
    expect(correo.subject).toBe("Recupera tu contraseña — Cartas Online");
    expect(correo.text).toMatch(/Hola, Ana:/);
    expect(correo.text).toMatch(/042917/);
    expect(correo.text).toMatch(/15 minutos/);
    expect(correo.html).toMatch(/^<!DOCTYPE html>/);
    expect(correo.html).toMatch(/Hola, Ana:/);
    expect(correo.html).toMatch(/15 minutos/);
  });

  it("pone el código seguido (sin espacios) para que se copie bien", () => {
    expect(correo.html).toContain(">042917</td>");
  });

  it("explica qué hacer si no lo ha pedido el jugador", () => {
    expect(correo.text).toMatch(/Si no lo has pedido tú/);
    expect(correo.html).toMatch(/Si no lo has pedido tú/);
  });

  it("no carga imágenes externas, scripts ni hojas de estilo", () => {
    expect(correo.html).not.toMatch(/<img|<script|<link|<style/i);
    expect(correo.html).not.toMatch(/https?:\/\//);
  });

  it("escapa el nombre visible para que no pueda inyectar HTML", () => {
    const { html, text } = construirCorreoRecuperacion({
      nombre: '<a href="x">Pepe</a>',
      codigo: "123456",
      minutos: 15,
    });
    expect(html).not.toContain('<a href="x">');
    expect(html).toContain("&lt;a href=&quot;x&quot;&gt;Pepe&lt;/a&gt;");
    expect(text).toContain('<a href="x">Pepe</a>'); // el texto plano no se interpreta
  });

  it("sin nombre saluda sin él", () => {
    const { html, text } = construirCorreoRecuperacion({
      codigo: "123456",
      minutos: 10,
    });
    expect(text.startsWith("Hola:")).toBe(true);
    expect(html).toMatch(/>Hola:</);
    expect(html).toMatch(/10 minutos/);
  });
});

describe("escaparHtml", () => {
  it("escapa los cinco caracteres especiales", () => {
    expect(escaparHtml(`&<>"'`)).toBe("&amp;&lt;&gt;&quot;&#39;");
  });
});
