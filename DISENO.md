# Gatos vs Perros — Documento de diseño

MMO 2D isométrico de mundo abierto para Android (Google Play). Motor: **Godot 4** (GDScript). Servidor online: **Nakama** (open source).
Para todo público: sin sangre; los derrotados quedan KO con estrellitas y reaparecen.

## Regla de oro visual
- Usar **exactamente** el arte de `arte/`. No redibujar ni generar arte nuevo sin aprobación del dueño.
- Mundo de **bloques tipo voxel** con la **cuadrícula oscura visible en cada cara** de cada bloque.
- **Relieve real**: terrazas, acantilados, montañas con nieve, valle de río con cascada y puente, rampas de camino entre niveles. Muchos árboles. Look 2.5D.
- Caras laterales más oscuras que la cara superior (arriba 1.0, lado +x ≈0.64, lado +z ≈0.83).
- Orden de dibujo por profundidad (x+y+z, luego y). Lo de adelante tapa lo de atrás.
- Referencias obligatorias: `referencias/mapa_vista_general.png`, `referencias/mapa_acercamiento.png`, `referencias/combate.png`, `referencias/controles.png`.

## Facciones y razas (la raza es la clase)
**Gatos** (bonus de noche):
| Raza | Clase |
|---|---|
| Maine Coon | Guerrero |
| Esfinge | Mago |
| Mau egipcio | Arquero |
| Angora | Clérigo / sanador |
| Gato negro | Ladrón |
| Siamés | Monje |
| Gato rubio | Gato callejero (opcional) |

**Perros** (bonus de día):
| Raza | Clase |
|---|---|
| Mastín tibetano | Tanque |
| Golden retriever | Chamán sanador |
| Labrador | Brujo (counter del Gato negro) |
| Beagle | Rastreador |
| Rottweiler | Berserker |
| Pastor alemán | Guardián |
| Husky siberiano | Explorador (opcional) |

### Labrador · Brujo (9 dic 2026, aprobado por el dueño)
La clase mágica de los perros (los gatos tienen a la Esfinge maga) y **counter del Gato negro**, que se tira encima de los de
rango y aparece a la espalda. Aspecto: túnica morada y negra con capucha (las orejas caídas asoman), ojos verdes que brillan,
collar con colgante de luna y **báculo con calavera de hueso**; el ataque básico lanza un orbe de sombra morado con centro verde.
- **Pasiva de raza — Cazador de almas:** +10% de daño a enemigos con control de estado (aturdido, congelado, petrificado,
  derribado, enredado, aterrorizado).
- **Sombra (daño):** Orbe sombrío · Garras del abismo (línea de 5, petrifica 1 s) · Oscuridad profunda (pasiva, +15% crítico en
  sombra) · Eclipse (área 6 s, 70%/s y los de adentro no ven el minimapa).
- **Maldiciones (debilitar):** Maldición de pulgas (40% en 6 s, ataca 20% más lento) · Mirada de piedra (petrifica 2 s a distancia)
  · Contagio (pasiva: cada tic puede petrificar 1 s; al caer el maldito, la maldición salta) · Maldición ancestral (300% en 8 s y −30% defensa).
- **Espíritus (invocación y control):** Hueso fantasma (rebota entre 3) · **Sello de piedra** (instantáneo, sin carga: petrifica
  1,5 s a todos a 3 bloques, 80%, y revela a los invisibles) · Vínculo de almas (pasiva: 10% del daño de hechizos cura) ·
  Manada espectral (4 lobos fantasma 12 s; el primer golpe de cada uno aterroriza 1 s).
- **Petrificado** (estado nuevo): estatua gris, no se mueve, no ataca, no usa habilidades; quita el sigilo. Al terminar, **inmune a
  petrificar 3 s** (no se puede encadenar).
- Fuente: `herramientas/habilidades.py` (→ `juego/datos/habilidades.json`); efectos en `juego3d/habilidades/estados.gd`,
  `lanzador.gd` y `recetas_perros.gd`; aspecto en `herramientas/personajes_v2.py` y `equipo.py` (paleta "brujo");
  íconos con `herramientas/iconos_brujo.py`. Los Labradores que ya existían recuperan los puntos de sus habilidades viejas.

- Cada raza tiene una **pasiva propia, equilibrada** entre todas (valores en `datos/razas.json`, por definir y balancear).
- **Todas las clases deben poder farmear solas** (incluido el clérigo / sanador).

## Sprites de personajes
`arte/personajes/<raza>/`: 4 direcciones diagonales (`frente_izq`, `frente_der`, `espalda_der`, `espalda_izq`) × (`quieto`, `camina1`, `camina2`) + `hoja_sprites`.
Hojas combinadas: `arte/hojas/3_gatos_todas_las_razas.png` y `4_perros_todas_las_razas.png` (7 filas = razas, 12 columnas = 4 direcciones × 3 frames).

## Controles (móvil, horizontal)
- Joystick virtual abajo a la izquierda (`joystick_base`, `joystick_palanca`).
- Abajo a la derecha: **un botón de ataque grande** (`boton_ataque_principal` / `boton_ataque_presionado`) y **4 slots de habilidad** en arco alrededor. **Sin texto** en los botones.
- Zoom con pellizco; cámara isométrica que sigue al jugador.

## Sistema de builds (sin habilidades predeterminadas)
- Cada clase tiene **3-4 ramas** de talento (ej. mago: fuego, hielo, agua, electricidad).
- El jugador elige **habilidades activas** para los 4 slots y **pasivas** para los slots hexagonales.
- Iconos en `arte/hud/habilidad_*` y `arte/hud/pasiva_*`; slots vacíos `slot_habilidad_vacio` (+), `slot_pasiva_vacio`, `slot_habilidad_bloqueado`.

## Progresión (farmeo)
- Niveles, puntos de estadísticas a repartir.
- Niveles hasta el 80.
- **Botín y forja** (`herramientas/forja.py` -> `juego/datos/forja.json`): los monstruos no sueltan equipo listo, sueltan
  materiales de su tramo (8 tramos de 10 niveles) y a veces usables (poción de vida por tramo, pergamino de regreso).
  Con los materiales cualquier personaje forja desde el menú (pestaña Forja) las 5 piezas de su raza en cada tramo.
  La rareza (normal, superior, épico, legendario; marcos `marco_objeto_*`) depende de la receta: normal y superior
  con materiales comunes, épico además con esencias (minijefes y jefes), legendario además con un núcleo (jefes).
- **Cartas**: cada monstruo (normales, minijefes y jefes) suelta su carta con 0,01%. Se ponen en las ranuras de las
  piezas (normal 1, superior 1, épico 2, legendario 3), cada una en el slot que dice (o en cualquiera). Las de jefe valen
  una sola vez en todo el equipo; sacar una carta la rompe. Lista de efectos en `herramientas/forja.py` (CARTAS).
- **Equipo**: inventario, crafteo, forja, **refinamiento** y **mejora** de equipo.
- **Energía**: máximo 30, recupera 1 cada 10 min. Croquetas (gatos) / Huesitos (perros).

## MMO
- Jugadores reales en el mismo mundo, cuentas con progreso guardado en servidor.
- **Battleground** (como en Ragnarok Online; `herramientas/battleground.py`): gatos contra perros en arenas aparte,
  4 modos (captura la bandera, conquista de puntos, deathmatch por equipos, romper el cristal), mínimo 3 por equipo,
  solo jugadores reales. Se entra a la cola desde el menú (pestaña Batalla). Recompensa: monedas de batalla (gana 10,
  empate 6, pierde 4) para la tienda: equipo de batalla (fuerte solo contra jugadores) y consumibles.
- **Oro y mercado**: los monstruos sueltan oro a veces (poco; minijefes y jefes un poco más; las instancias el doble).
  Mercado entre jugadores (pestaña Mercado): se vende equipo, cartas, usables y materiales por oro; comisión 5%.
- **Chat**: global, local (cerca), party, gremio y comercio. Party mínima (invitar, aceptar, salir, máx 6, mismo
  bando) y gremio mínimo (crear, invitar, aceptar, salir, se guarda).
- **Party** (invitar, compartir EXP y botín).
- **PvP activo en la mayoría de los mapas** entre facciones; zonas seguras en aldeas.
- **Torres capturables** y **guerra de territorio semanal**.
- **Ciclo día/noche de 40 min**: de día perros +10%, de noche gatos +10%.
- **Bosses**: dragones y otros animales fuertes, con barra de vida grande y botín raro.

## Monetización (Google Play)
- Compras dentro del juego (Google Play Billing) y anuncios con recompensa (AdMob). Detalles por definir con el dueño.

## Mapa de prueba (Fase 1): "Pantano Pulga"
~40×40 bloques: varias alturas con terrazas y rampas, río con puente de madera, meseta alta con la torre de captura, árboles, arbustos, rocas, cofre y faroles. Muñeco de entrenamiento cerca del inicio.
