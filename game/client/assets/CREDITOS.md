# Créditos de las imágenes (PBI-23)

Los reversos de carta de `cartas/reversos/` se han hecho con una herramienta de
inteligencia artificial generativa, a partir de descripciones de texto, y después
se han recortado, enderezado y reducido a 208 × 319 píxeles (el tamaño de las
cartas del juego). No llevan texto ni logotipos de terceros.

| Fichero | Qué es | Cómo se hizo |
|---|---|---|
| `cartas/reversos/clasico.png` | Reverso verde con adornos clásicos | Generado con IA; enderezado y recortado |
| `cartas/reversos/clasico_rojo.png`, `clasico_azul.png` | El mismo, en granate y en azul | Recoloreado con código a partir del verde |
| `cartas/reversos/cachirulo.png` | Cuadros rojos y negros del cachirulo aragonés | Generado con IA; recortado |
| `cartas/reversos/liso.png` | Verde liso con adornos dorados en las esquinas | Generado con IA; recortado |
| `cartas/reversos/liso_rojo.png` | El mismo, en granate | Recoloreado con código a partir del verde |

**Herramienta usada:** Google Gemini, modelo de imagen Nano Banana, en noviembre de 2026 (durante el sprint 4).

El fondo de los menús es el tapete de la mesa (`mesa/tapete.png`) con los reversos
colocados en abanico.

Además, para el fondo de los menús: `menu/cachirulo_esquina.png` (un cachirulo doblado en
triángulo; la tela de cuadros está dibujada con código) y `menu/cinta_pilar.png` (la
cinta de la Virgen del Pilar, recortada de una imagen generada con IA). Sus textos están
deformados porque los genera la IA y a este tamaño no se leen.
