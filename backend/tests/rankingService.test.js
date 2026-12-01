jest.mock("../src/models/db", () => ({ query: jest.fn() }));

const pool = require("../src/models/db");
const rankingService = require("../src/services/rankingService");

beforeEach(() => {
  jest.clearAllMocks();
  pool.query.mockResolvedValue({ rows: [] });
});

describe("rankingService.obtenerRanking", () => {
  it("devuelve las filas tal cual las ordena la consulta", async () => {
    const filas = [
      {
        usuario_id: "a",
        nombre_visible: "Ana",
        puntos_totales: 300,
        posicion: 1,
      },
      {
        usuario_id: "b",
        nombre_visible: "Bea",
        puntos_totales: 120,
        posicion: 2,
      },
    ];
    pool.query.mockResolvedValue({ rows: filas });

    expect(await rankingService.obtenerRanking({ juego: "guinote" })).toEqual(
      filas,
    );
  });

  it("filtra por juego y aplica el límite por defecto", async () => {
    await rankingService.obtenerRanking({ juego: "mus" });

    const [sql, params] = pool.query.mock.calls[0];
    expect(params).toEqual(["mus", 100]);
    expect(sql).toMatch(/FROM partida_jugadores/);
    // Las partidas contra la máquina no cuentan para el ranking (PBI-20).
    expect(sql).toMatch(/contra_maquina/);
    expect(sql).toMatch(/ORDER BY puntos_totales DESC/);
  });

  it("puntúa por partidas y no por tantos: +1 gana, 0 pierde, -1 abandona, 0 si abandona el compañero", async () => {
    await rankingService.obtenerRanking();

    const [sql] = pool.query.mock.calls[0];
    expect(sql).not.toMatch(/puntos_obtenidos/);
    expect(sql).toMatch(/WHEN x\.abandono THEN -1/);
    expect(sql).toMatch(/WHEN x\.gano AND NOT x\.abandono_companero THEN 1/);
    expect(sql).toMatch(/ELSE 0/);
    // El compañero es otro jugador de la misma partida y del mismo equipo.
    expect(sql).toMatch(/c\.equipo = pj\.equipo/);
    expect(sql).toMatch(/c\.usuario_id <> pj\.usuario_id AND c\.abandono/);
    // Los empatados a puntos comparten posición (1, 1, 3).
    expect(sql).toMatch(/RANK\(\) OVER \(ORDER BY SUM\(/);
    for (const campo of [
      "partidas_jugadas",
      "partidas_ganadas",
      "partidas_perdidas",
      "partidas_abandonadas",
    ]) {
      expect(sql).toContain(`AS ${campo}`);
    }
  });

  it("sin juego agrega todos los juegos", async () => {
    await rankingService.obtenerRanking();

    expect(pool.query.mock.calls[0][1]).toEqual([null, 100]);
  });

  it("acepta un límite válido en texto (query string)", async () => {
    await rankingService.obtenerRanking({ limite: "10" });

    expect(pool.query.mock.calls[0][1]).toEqual([null, 10]);
  });

  it.each(["0", "501", "abc", "2.5"])("400 con límite %s", async (limite) => {
    await expect(
      rankingService.obtenerRanking({ limite }),
    ).rejects.toMatchObject({ status: 400 });
    expect(pool.query).not.toHaveBeenCalled();
  });

  it("400 con un juego no admitido", async () => {
    await expect(
      rankingService.obtenerRanking({ juego: "poker" }),
    ).rejects.toMatchObject({ status: 400 });
    expect(pool.query).not.toHaveBeenCalled();
  });
});
