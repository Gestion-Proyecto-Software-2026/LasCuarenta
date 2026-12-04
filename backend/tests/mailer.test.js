jest.mock("nodemailer", () => ({ createTransport: jest.fn() }));

const ENTORNO_ORIGINAL = { ...process.env };

function cargarMailer(transporte) {
  jest.resetModules();
  const nodemailer = require("nodemailer");
  nodemailer.createTransport.mockReturnValue(transporte);
  return { nodemailer, mailer: require("../src/utils/mailer") };
}

beforeEach(() => {
  process.env = { ...ENTORNO_ORIGINAL };
  delete process.env.SMTP_USER;
  delete process.env.SMTP_PASS;
  delete process.env.SMTP_FROM;
});

afterAll(() => {
  process.env = ENTORNO_ORIGINAL;
});

describe("mailer.enviarCorreo", () => {
  it("configura el transporte con las variables SMTP_* y límites de espera", async () => {
    process.env.SMTP_HOST = "smtp.ejemplo.com";
    process.env.SMTP_PORT = "465";
    process.env.SMTP_SECURE = "true";
    process.env.SMTP_USER = "usuario";
    process.env.SMTP_PASS = "secreto";
    process.env.SMTP_FROM = "juego@ejemplo.com";
    const sendMail = jest.fn().mockResolvedValue({});
    const { nodemailer, mailer } = cargarMailer({ sendMail });

    await mailer.enviarCorreo({ to: "ana@test.com", subject: "S", text: "T" });

    const opciones = nodemailer.createTransport.mock.calls[0][0];
    expect(opciones).toMatchObject({
      host: "smtp.ejemplo.com",
      port: 465,
      secure: true,
      auth: { user: "usuario", pass: "secreto" },
    });
    expect(opciones.connectionTimeout).toBeGreaterThan(0);
    expect(opciones.socketTimeout).toBeGreaterThan(0);
    expect(sendMail).toHaveBeenCalledWith({
      from: "juego@ejemplo.com",
      to: "ana@test.com",
      subject: "S",
      text: "T",
    });
  });

  it("sin SMTP_USER no manda credenciales (p. ej. Mailpit en local)", async () => {
    process.env.SMTP_HOST = "mailpit";
    process.env.SMTP_PORT = "1025";
    process.env.SMTP_SECURE = "false";
    const sendMail = jest.fn().mockResolvedValue({});
    const { nodemailer, mailer } = cargarMailer({ sendMail });

    await mailer.enviarCorreo({ to: "ana@test.com", subject: "S", text: "T" });

    const opciones = nodemailer.createTransport.mock.calls[0][0];
    expect(opciones).toMatchObject({
      host: "mailpit",
      port: 1025,
      secure: false,
    });
    expect(opciones.auth).toBeUndefined();
    expect(sendMail.mock.calls[0][0].from).toBe("no-reply@cartas-online.local");
  });

  it("manda también la versión HTML si se la pasan", async () => {
    process.env.SMTP_HOST = "mailpit";
    const sendMail = jest.fn().mockResolvedValue({});
    const { mailer } = cargarMailer({ sendMail });

    await mailer.enviarCorreo({
      to: "ana@test.com",
      subject: "S",
      text: "T",
      html: "<p>T</p>",
    });

    expect(sendMail.mock.calls[0][0]).toMatchObject({
      text: "T",
      html: "<p>T</p>",
    });
  });

  it("propaga el error si el servidor SMTP falla", async () => {
    process.env.SMTP_HOST = "mailpit";
    const sendMail = jest.fn().mockRejectedValue(new Error("ECONNREFUSED"));
    const { mailer } = cargarMailer({ sendMail });

    await expect(
      mailer.enviarCorreo({ to: "ana@test.com", subject: "S", text: "T" }),
    ).rejects.toThrow("ECONNREFUSED");
  });
});

describe("mailer.verificarConexion", () => {
  let aviso;
  beforeEach(() => {
    aviso = jest.spyOn(console, "warn").mockImplementation(() => {});
    jest.spyOn(console, "log").mockImplementation(() => {});
  });
  afterEach(() => jest.restoreAllMocks());

  it("devuelve true si el servidor responde", async () => {
    process.env.SMTP_HOST = "mailpit";
    const { mailer } = cargarMailer({
      verify: jest.fn().mockResolvedValue(true),
    });

    await expect(mailer.verificarConexion()).resolves.toBe(true);
    expect(aviso).not.toHaveBeenCalled();
  });

  it("avisa y devuelve false, sin lanzar, si el servidor no responde", async () => {
    process.env.SMTP_HOST = "localhost";
    const verify = jest.fn().mockRejectedValue(new Error("ECONNREFUSED"));
    const { mailer } = cargarMailer({ verify });

    await expect(mailer.verificarConexion()).resolves.toBe(false);
    expect(aviso.mock.calls[0][0]).toMatch(/ECONNREFUSED/);
  });

  it("avisa y devuelve false si falta SMTP_HOST", async () => {
    delete process.env.SMTP_HOST;
    const verify = jest.fn();
    const { mailer } = cargarMailer({ verify });

    await expect(mailer.verificarConexion()).resolves.toBe(false);
    expect(verify).not.toHaveBeenCalled();
    expect(aviso).toHaveBeenCalled();
  });
});
