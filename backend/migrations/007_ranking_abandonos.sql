-- Ranking por victorias (corrección de PBI-07). Ver docs/analisis_funcional_app.md §4-§5.
--
-- Quién abandonó cada partida (PBI-17). Hasta ahora solo estaba dentro de
-- partidas.resultado_json->'abandonaron', y el ranking lo necesita por jugador:
-- abandonar resta un punto, y al compañero de quien abandona no le suma nada.
ALTER TABLE partida_jugadores
    ADD COLUMN abandono BOOLEAN NOT NULL DEFAULT false;

-- Las partidas ya registradas: se marca a quien figure en resultado_json.abandonaron.
UPDATE partida_jugadores pj
   SET abandono = true
  FROM partidas p
 WHERE p.id = pj.partida_id
   AND jsonb_typeof(p.resultado_json->'abandonaron') = 'array'
   AND EXISTS (
       SELECT 1
         FROM jsonb_array_elements_text(p.resultado_json->'abandonaron') AS a(usuario_id)
        WHERE lower(a.usuario_id) = lower(pj.usuario_id::text)
   );
