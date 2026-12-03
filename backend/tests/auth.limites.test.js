// Límite de peticiones por IP en recuperar y restablecer contraseña (#188).
// Se cargan la app y las rutas de nuevo en cada test con límites bajos para
// no depender del contador de otros tests.

jest.mock("../src/services/authService", () => {
  const real = jest.requireActual("../src/services/authService");
  return {
    AuthError: real.AuthError,
    solicitarRecuperacion: jest.fn(),
    restablecerPassword: jest.fn(),
  };
});

const request = require("supertest");

function cargarApp(entorno) {
  jest.resetModules();
  Object.assign(process.env, entorno);
  const authService = require("../src/services/authService");
  authService.solicitarRecuperacion.mockResolvedValue({ mensaje: "ok" });
  authService.restablecerPassword.mockRejectedValue(
    new authService.AuthError(400, "código inválido o caducado"),
  );
  return { app: require("../src/app"), authService };
}

afterEach(() => {
  delete process.env.RECOVERY_RATE_LIMIT;
  delete process.env.RESET_RATE_LIMIT;
  delete process.env.TRUST_PROXY;
});

describe("límite de peticiones en /api/auth/recuperar", () => {
  it("responde 429 con un mensaje claro al pasar del límite, sin llamar al servicio", async () => {
    const { app, authService } = cargarApp({ RECOVERY_RATE_LIMIT: "2" });
    const pedir = () =>
      request(app).post("/api/auth/recuperar").send({ email: "a@test.com" });

    expect((await pedir()).status).toBe(200);
    expect((await pedir()).status).toBe(200);
    const res = await pedir();

    expect(res.status).toBe(429);
    expect(res.body.error).toMatch(/Demasiados intentos/);
    expect(authService.solicitarRecuperacion).toHaveBeenCalledTimes(2);
  });
});

describe("límite de peticiones en /api/auth/restablecer", () => {
  it("cuenta también los intentos fallidos y responde 429 al pasar del límite", async () => {
    const { app } = cargarApp({ RESET_RATE_LIMIT: "3" });
    const probar = () =>
      request(app)
        .post("/api/auth/restablecer")
        .send({
          email: "a@test.com",
          codigo: "000000",
          password_hash: "a".repeat(64),
        });

    for (let i = 0; i < 3; i++) expect((await probar()).status).toBe(400);
    const res = await probar();

    expect(res.status).toBe(429);
    expect(res.body.error).toMatch(/Demasiados intentos/);
  });

  it("con TRUST_PROXY=1 cuenta por la IP del jugador que manda el proxy", async () => {
    const { app } = cargarApp({ RESET_RATE_LIMIT: "1", TRUST_PROXY: "1" });
    const probar = (ip) =>
      request(app)
        .post("/api/auth/restablecer")
        .set("X-Forwarded-For", ip)
        .send({
          email: "a@test.com",
          codigo: "000000",
          password_hash: "a".repeat(64),
        });

    expect((await probar("10.0.0.1")).status).toBe(400);
    expect((await probar("10.0.0.1")).status).toBe(429);
    expect((await probar("10.0.0.2")).status).toBe(400);
  });
});
