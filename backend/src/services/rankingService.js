const pool = require("../models/db");
const { ErrorHttp } = require("../utils/errorHttp");

const JUEGOS = ["guinote", "mus", "tute"];
const LIMITE_POR_DEFECTO = 100;
const LIMITE_MAXIMO = 500;

function validarJuego(juego) {
  if (!JUEGOS.includes(juego)) {
    throw new ErrorHttp(
      400,
      `juego no válido, valores admitidos: ${JUEGOS.join(", ")}`,
    );
  }
}

function validarLimite(limite) {
  if (limite === undefined) return LIMITE_POR_DEFECTO;
  const n = Number(limite);
  if (!Number.isInteger(n) || n < 1 || n > LIMITE_MAXIMO) {
    throw new ErrorHttp(
      400,
      `limite no válido (entero de 1 a ${LIMITE_MAXIMO})`,
    );
  }
  return n;
}

// Puntos de una partida para el ranking, por jugador: +1 si gana, 0 si pierde,
// −1 si la abandona (PBI-17) y 0 si la abandona su compañero, aunque la pareja
// acabe ganando con la máquina que lo sustituye. No son los tantos de la partida
// (puntos_obtenidos, que siguen en el historial): con ellos el Guiñote, de
// cientos de tantos, se comía al Mus y el ranking global no tenía sentido.
const PUNTOS_PARTIDA = `CASE
         WHEN x.abandono THEN -1
         WHEN x.gano AND NOT x.abandono_companero THEN 1
         ELSE 0
       END`;

// GET /api/ranking?juego=guinote — PBI-07. Sin `juego`, el ranking global (los
// tres juegos); con él, el de ese juego. No hay tabla propia: se agrega
// partida_jugadores (ver docs/analisis_funcional_app.md §4). Salen todos los que
// han jugado, también con 0 o con puntos negativos; las partidas contra la
// máquina no cuentan (PBI-20). Orden: puntos, y a igualdad, más partidas ganadas
// y luego nombre. `posicion` usa RANK() solo sobre los puntos, así que los
// empatados a puntos comparten puesto y el siguiente se salta (1, 1, 3...).
async function obtenerRanking({ juego, limite } = {}) {
  if (juego !== undefined) validarJuego(juego);
  const filas = validarLimite(limite);

  const { rows } = await pool.query(
    `WITH jugadas AS (
       SELECT pj.usuario_id, pj.gano, pj.abandono,
              EXISTS (
                SELECT 1 FROM partida_jugadores c
                 WHERE c.partida_id = pj.partida_id AND c.equipo = pj.equipo
                   AND c.usuario_id <> pj.usuario_id AND c.abandono
              ) AS abandono_companero
       FROM partida_jugadores pj
       JOIN partidas p ON p.id = pj.partida_id
       WHERE ($1::text IS NULL OR p.juego = $1)
         AND (p.resultado_json->>'contra_maquina') IS DISTINCT FROM 'true'
     )
     SELECT u.id AS usuario_id, u.nombre_visible,
            SUM(${PUNTOS_PARTIDA})::int AS puntos_totales,
            COUNT(*)::int AS partidas_jugadas,
            COUNT(*) FILTER (WHERE x.gano)::int AS partidas_ganadas,
            COUNT(*) FILTER (WHERE NOT x.gano AND NOT x.abandono)::int AS partidas_perdidas,
            COUNT(*) FILTER (WHERE x.abandono)::int AS partidas_abandonadas,
            RANK() OVER (ORDER BY SUM(${PUNTOS_PARTIDA}) DESC)::int AS posicion
     FROM jugadas x
     JOIN usuarios u ON u.id = x.usuario_id
     GROUP BY u.id, u.nombre_visible
     ORDER BY puntos_totales DESC, partidas_ganadas DESC, u.nombre_visible ASC
     LIMIT $2`,
    [juego ?? null, filas],
  );
  return rows;
}

module.exports = { obtenerRanking };
