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


## FASE 1b — Paso a 3D (aprobado por el dueño)  ⟵ PRIORIDAD ACTUAL
Motivo: en 2D el personaje se dibuja encima de bloques y árboles y no sube escalones. En 3D hay profundidad y colisión reales.
Estilo: idéntico al arte aprobado (cubos con la cuadrícula en cada cara, razas v2), cámara isométrica ortográfica fija.
Godot 4, renderer `gl_compatibility` (Android). Las escenas 2D actuales quedan en el repo hasta que la 3D funcione.

### Parte B — Rober (casi todo)
- [ ] `herramientas/exportar_3d.py`: exporta a `.glb` (o `.obj` + `.mtl`) los modelos de vóxeles que arma `herramientas/personajes_v2.py`
      (función `personaje(lado, p, paso)` con `paso` 0/1/-1 = quieto/camina1/camina2). Un vóxel = 1/16 de bloque.
      Unir caras ocultas (solo caras visibles), color por vértice o atlas de colores, contorno no hace falta.
      Salida: `arte3d/personajes/<lado>_<raza>/{quieto,camina1,camina2}.glb` para las 14 razas.
- [ ] Bloques: un `MeshLibrary`/`GridMap` (o MultiMesh) con cubos de 1×1×1 usando como textura las caras de `arte/terreno/bloque_*.png`
      (o una textura de 4×4 cuadros con líneas oscuras, igual al arte). Caras laterales más oscuras que la de arriba.
- [ ] `juego3d/mundo/mundo3d.gd`: lee `juego/datos/pantano_pulga.json` (alturas, tipos, objetos) y arma el mapa en 3D, con colisión.
      Objetos (árboles, torre, rocas, faroles, cofre, arbustos, muñeco): exportarlos también a 3D desde `herramientas/voxel_base.py`
      o, si no se puede aún, como Sprite3D con billboard desactivado.
- [ ] Jugador `CharacterBody3D`: joystick del HUD actual, gira hacia donde camina (8 direcciones suaves), alterna los 3 modelos al caminar.
      **Sube solo cualquier escalón de 1 bloque** (step-up), choca con paredes de 2+ bloques, no entra al agua.
- [ ] Cámara `Camera3D` ortográfica isométrica (45° de giro, ~35° de inclinación) que sigue al jugador, zoom con pellizco/rueda.
- [ ] Reusar el HUD actual (`juego/hud/`) y el combate contra el muñeco (daño flotante, barra que se recarga) en 3D.
- [ ] Escena `juego3d/escenas/principal3d.tscn` como escena principal del proyecto cuando funcione.

### Fase 1c — Todo en 3D (Rober)
- [ ] Objetos del mapa como cubos 3D reales (no imágenes): definiciones en `herramientas/objetos_bloques.json`
      (cada objeto = lista de cubos `[x, y, z, color_lado, color_arriba]` en bloques enteros, `y=0` apoyado sobre la superficie,
      `huella` 1 o 3 celdas centradas en la celda del objeto). Usar el mismo cubo con cuadrícula 4×4 y sombreado que el terreno.
- [ ] Muñeco de entrenamiento en 3D desde `herramientas/muneco_vox.py` (`muneco(0)` normal, `muneco(1)` al recibir golpe), exportado con `exportar_3d.py`.
- [ ] Revisar que no quede nada plano (Sprite3D) en el mundo salvo el HUD y los números de daño.

### Parte A — cuenta-a (mínimo, para ahorrar uso)
- Revisar visualmente, ajustar arte y datos del mapa si hace falta, y unir en `main`.

## Fases siguientes (no empezar hasta aprobación del dueño)
2. Online con Nakama: cuentas, facciones, ver a otros jugadores, PvP.
3. Party.
4. Bosses (dragones y animales fuertes).
5. Equipo: inventario, rarezas, crafteo, forja, refinamiento y mejora.
6. Resto: stats, builds por ramas, energía, día/noche, torres y guerra semanal, monetización.
