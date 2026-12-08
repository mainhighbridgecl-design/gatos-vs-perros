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
| Labrador | Lanzador de huesos |
| Beagle | Rastreador |
| Rottweiler | Berserker |
| Pastor alemán | Guardián |
| Husky siberiano | Explorador (opcional) |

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
- Loot por rareza: común, raro, épico, legendario (marcos `marco_objeto_*`).
- **Equipo**: inventario, crafteo, forja, **refinamiento** y **mejora** de equipo.
- **Energía**: máximo 30, recupera 1 cada 10 min. Croquetas (gatos) / Huesitos (perros).

## MMO
- Jugadores reales en el mismo mundo, cuentas con progreso guardado en servidor.
- **Party** (invitar, compartir EXP y botín).
- **PvP activo en la mayoría de los mapas** entre facciones; zonas seguras en aldeas.
- **Torres capturables** y **guerra de territorio semanal**.
- **Ciclo día/noche de 40 min**: de día perros +10%, de noche gatos +10%.
- **Bosses**: dragones y otros animales fuertes, con barra de vida grande y botín raro.

## Monetización (Google Play)
- Compras dentro del juego (Google Play Billing) y anuncios con recompensa (AdMob). Detalles por definir con el dueño.

## Mapa de prueba (Fase 1): "Pantano Pulga"
~40×40 bloques: varias alturas con terrazas y rampas, río con puente de madera, meseta alta con la torre de captura, árboles, arbustos, rocas, cofre y faroles. Muñeco de entrenamiento cerca del inicio.
