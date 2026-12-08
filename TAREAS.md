# Tareas y reparto

Ramas: `cuenta-a` (Parte A), `cuenta-b` (Parte B, Rober), `main` (se junta lo aprobado).
Rober hace la mayor parte del trabajo. Antes de agregar algo que el dueño no pidió, preguntar.
Cada uno toca SOLO sus carpetas para no chocar al unir en `main`.

## Estructura del proyecto Godot 4 (GDScript)
- `project.godot` en la raíz del repo (así `res://arte/...` funciona directo). Renderer "gl_compatibility", horizontal, pensado para Android.
- `.godot/` y `*.import` generados van en `.gitignore` (los `.import` sí se pueden subir si Godot los necesita; decidir al primer import).

## Parte A — cuenta-a (mundo y arte)  → carpetas `juego/mundo/`, `juego/datos/`, `herramientas/`, `arte/`, `referencias/`
- Mapa "Pantano Pulga" 40×40: `juego/datos/pantano_pulga.json` (generado por `herramientas/generar_mapa.py`).
- `juego/mundo/mundo.tscn` + `mundo.gd` (class_name `Mundo`): dibuja bloques y objetos con orden de profundidad.
- Vista previa del mapa: `referencias/preview_pantano_pulga.png`.

### API de `Mundo` que usa la Parte B
```
const HW := 110.5   # medio ancho del rombo (px de arte)
const HH := 63.8    # media altura del rombo
const L  := 127.6   # alto de un bloque
func celda_a_pantalla(x: float, z: float, alto: float) -> Vector2   # centro de la cara superior
func altura(cx: int, cz: int) -> int                                 # altura de la superficie
func altura_suave(x: float, z: float) -> float                       # para personajes entre celdas
func puede_pasar(desde: Vector2i, hacia: Vector2i) -> bool           # agua, objetos, escalones
func orden_z(x: float, z: float, alto: float) -> int                 # z_index para cualquier sprite
var inicio: Vector2i                                                 # aparición del jugador
var pos_muneco: Vector2i                                             # muñeco de entrenamiento
```
Regla de paso: misma altura siempre; subir/bajar 1 bloque solo si una de las dos celdas es `camino` o `madera_puente`; nunca agua; no atravesar troncos, rocas, cofre, faroles ni la torre.
Orden: `z_index = (floor(x)+floor(z))*16 + alto*2 + 1` para personajes.

## Parte B — cuenta-b, Rober (juego)  → carpetas `juego/jugador/`, `juego/hud/`, `juego/combate/`, `juego/escenas/`, `project.godot`
- [ ] Crear `project.godot` y `juego/escenas/principal.tscn` (instancia `res://juego/mundo/mundo.tscn`, el jugador, el muñeco y el HUD).
- [ ] Maine Coon jugable con joystick virtual: 4 direcciones diagonales (`arte/personajes/gato_maine_coon/`), alterna camina1/camina2 al moverse, quieto al parar. Usa la API de `Mundo` para moverse, subir rampas y chocar.
- [ ] HUD (`arte/hud/`): vida, maná, EXP, energía 30/30, moneda, icono día/noche, marco de minimapa; botón de ataque grande + 4 `slot_habilidad_vacio` en arco, sin texto. Joystick abajo a la izquierda.
- [ ] Muñeco de entrenamiento (usar `arte/objetos/` o pedir arte a la Parte A): ataque cuerpo a cuerpo, número de daño flotante, barra de vida que se recarga.
- [ ] Cámara que sigue al jugador, zoom con pellizco y rueda.
- Debe verse como `referencias/combate.png` y `referencias/controles.png`.

## Fases siguientes (no empezar hasta aprobación del dueño)
2. Online con Nakama: cuentas, facciones, ver a otros jugadores, PvP.
3. Party.
4. Bosses (dragones y animales fuertes).
5. Equipo: inventario, rarezas, crafteo, forja, refinamiento y mejora.
6. Resto: stats, builds por ramas, energía, día/noche, torres y guerra semanal, monetización.
