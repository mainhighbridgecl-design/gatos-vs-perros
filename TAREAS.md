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


## FASE 1b — Paso a 3D (aprobado por el dueño)  ✔ hecho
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

### Fase 1d — Mundo completo y escala (Rober)  ⟵ PRIORIDAD ACTUAL
El dueño eligió como mapa mundial `referencias/mapa_mundial.png` (isla con 6 regiones). Su código de concepto está en
`herramientas/mapa_mundo_concepto.py` (grilla 72×72: tierra/costa, regiones por cercanía, alturas, río, árboles, casas, carpas).
- [ ] **Escala de personajes:** el personaje debe medir ~1,8 bloques de alto (hoy ~2,7). Los bloques del mundo deben verse grandes a su lado.
      Ajustar la escala del vóxel al exportar (o del modelo) y volver a exportar las 14 razas y el muñeco. El escalón de 1 bloque se mantiene.
- [ ] `herramientas/generar_mundo.py` → `juego/datos/mundo/` por zonas (formato de cada zona como `pantano_pulga.json`, ver regla de arquitectura abajo):
      escalar el concepto ×3 (≈216×216 bloques) respetando la forma de la isla y la ubicación de las 6 regiones:
      Bosque de los Bigotes (Nv 1–10, gatos), Pueblo Tejado (Nv 5–15, gatos, casas gatunas), Puerto Sardina (Nv 15–25, disputa, arena y muelle),
      Pantano Pulga (Nv 20–30, disputa, bloques de pantano), Montañas del Hueso (Nv 30–40, perros, nieve/hielo y piedra, picos altos),
      Fortaleza del Huargo (Nv 40–50, perros, suelo de fortaleza y ríos de lava, carpas y empalizadas).
      Mar alrededor, río con puentes, caminos entre regiones con escalones de 1 bloque, pocos árboles (densidad parecida al Pantano Pulga con 20 árboles en 40×40).
      Una torre de captura por región en disputa, aparición de gatos en el Bosque y de perros en la Fortaleza.
      Validar que todas las regiones estén conectadas caminando (como `generar_mapa.py`). Lava y agua no transitables.
- [ ] `mundo3d.gd`: cargar `mundo.json` por **trozos (chunks)** para que corra en Android, y mostrar el nombre de la región al entrar.
- [ ] `principal3d` arranca en el mundo por zonas (el Pantano Pulga de prueba queda en el repo).

#### Regla de arquitectura del mundo (pedido del dueño, obligatoria)
El mapa mundial actual es un **prototipo**: el mundo final será **gigantesco** y se irá **ampliando con zonas nuevas a los lados** con cada capítulo.
- El mundo se guarda **por zonas**, no en un solo archivo: `juego/datos/mundo/indice.json` (lista de zonas con su nombre, nivel, bando,
  posición en el mundo en bloques y tamaño) + un archivo por zona `juego/datos/mundo/<zona>.json` (alturas, tipos, objetos, puntos de unión).
- Coordenadas **globales del mundo** en bloques; cada zona tiene su origen. Agregar una zona nueva = agregar su archivo y una línea en el índice,
  sin tocar código ni las zonas existentes.
- Los bordes entre zonas deben calzar (mismas alturas en la costura) y los caminos de una zona continúan en la vecina por puntos de unión.
- `mundo3d.gd` carga y descarga **chunks** (ej. 32×32 bloques) alrededor del jugador, cruzando zonas sin pantallas de carga.
- `generar_mundo.py` genera cada zona por separado (una función por región) para poder rehacer o sumar zonas sueltas.


### Parte A — cuenta-a (mínimo, para ahorrar uso)
- Revisar visualmente, ajustar arte y datos del mapa si hace falta, y unir en `main`.

## REPARTO ACTUALIZADO (decisión del dueño, 8 dic 2026)
- **Todo lo del mapa y el mundo lo hace cuenta-a** (estilo, terreno, regiones, zonas nuevas, objetos del mapa, `herramientas/mapa_*`,
  `herramientas/generar_mundo.py`, `juego/datos/mundo/`). Rober no toca el mapa salvo que cuenta-a se lo pida.
- **Rober (cuenta-b) hace todas las demás tareas** del juego (jugador, combate, HUD, online, sistemas, menús).

## FASE 2 — Online (Rober)  ⟵ PRIORIDAD ACTUAL DE ROBER
- [ ] Servidor Nakama (docker-compose en `servidor/`) y cliente Godot (`juego3d/red/`), con instrucciones para correrlo en local.
- [ ] Cuentas: entrar con cuenta (por ahora usuario/contraseña o dispositivo; Google después), guardar en el servidor raza, bando, nivel y posición.
- [ ] Al crear personaje: elegir bando (gato o perro) y raza de su bando; aparece en el Bosque (gatos) o la Fortaleza (perros).
- [ ] Ver a otros jugadores moverse en el mundo en tiempo real (posición, dirección, animación) con su nombre encima.
- [ ] PvP entre bandos: se pueden golpear gatos contra perros (no del mismo bando), con daño flotante y KO con estrellitas (sin sangre); reaparecer en su base.
- [ ] Probar con 2 clientes en la misma PC y dejar capturas.

## Fases siguientes (no empezar hasta aprobación del dueño)
2. Online con Nakama: cuentas, facciones, ver a otros jugadores, PvP.
3. Party.
4. Bosses (dragones y animales fuertes).
5. Equipo: inventario, rarezas, crafteo, forja, refinamiento y mejora.
6. Resto: stats, builds por ramas, energía, día/noche, torres y guerra semanal, monetización.

## TAREA ROBER — Labrador pasa a ser BRUJO (aprobado por el dueño, 9 dic 2026)
Los perros no tenían clase mágica (los gatos tienen a la Esfinge Maga). El **Labrador deja de ser "Lanzador de huesos" y pasa a ser "Brujo"**.
Es además un **counter del Gato negro** (que se tira encima de los de rango y aparece a la espalda). El Beagle sigue igual (Rastreador).
Misma estructura que la Esfinge: 1 pasiva de clase + 3 ramas de 4 (activa, activa, pasiva, definitiva). Cambiar en `herramientas/habilidades.py`,
`juego3d/jugador/razas.gd`, `juego3d/combate/ataque_basico.gd`, `juego3d/habilidades/` (recetas_perros.gd), `progresion.gd`, `DISENO.md`, bots, etc.

**Arma / ataque básico:** báculo con calavera de hueso; el básico lanza un proyectil de sombra (colores morado/verde).
**Aspecto:** túnica oscura morada y negra (estilo de equipo "mago" de la Esfinge con otros colores), capucha con orejas caídas, ojos que brillan verde, collar con colgante de luna.

**Pasiva de clase — Cazador de almas:** +10% daño a enemigos con control de estado (aturdido, congelado, petrificado, dormido, enraizado, aterrorizado, etc.).

**Rama Sombra (daño)**
- Orbe sombrío (10 maná, 3 s): bola de sombra que explota al chocar (150% en área chica).
- Garras del abismo (16 maná, 14 s): garras salen del suelo en línea de 5 bloques (180%) y **petrifican 1 s**.
- Oscuridad profunda (pasiva): +15% crítico en hechizos de sombra.
- Eclipse (35 maná, 30 s): oscurece un área grande 6 s; 70% por segundo y los de adentro no ven el minimapa.

**Rama Maldiciones (debilitar)**
- Maldición de pulgas (8 maná, 6 s): 40% de daño en 6 s y el enemigo ataca 20% más lento (se rasca).
- Mirada de piedra (12 maná, 12 s): **petrifica 2 s** a un enemigo a distancia.
- Contagio (pasiva): cada tic de maldición tiene 15% de **petrificar 1 s**; al morir un maldito, su maldición salta a otro cercano.
- Maldición ancestral (35 maná, 35 s): maldice a todos en el área, 300% repartido en 8 s y −30% defensa.

**Rama Espíritus (invocación y control)**
- Hueso fantasma (10 maná, 4 s): hueso espectral que rebota entre 3 enemigos (90% cada uno).
- **Sello de piedra (14 maná, 15 s) — el counter del Gato negro:** INSTANTÁNEO (sin carga), **petrifica 1,5 s a todos los enemigos a 3 bloques alrededor** y les pega 80%.
  Petrificado = no se mueve, no ataca, no usa habilidades. Si el enemigo estaba invisible/en sigilo, se le quita y queda visible.
- Vínculo de almas (pasiva): el 10% del daño de tus hechizos te cura.
- Manada espectral (35 maná, 40 s): 4 lobos fantasma atacan 12 s; el primer golpe de cada uno aterroriza (huye 1 s).

**Estado nuevo "petrificado"** (si no existe): personaje gris piedra, quieto, sin acciones. **Regla anti-encadenar:** al terminar una petrificación,
ese personaje queda **inmune a petrificar 3 s**. Íconos de las 12 habilidades + pasiva al estilo de los existentes.
Al terminar: capturas del Labrador brujo y del Sello de piedra contra el Gato negro.

## TAREA ROBER — MUNDO COMPLETO: isla de los perros + continente central (aprobado por el dueño, 9 dic 2026)
Problema: los perros aparecen en la Fortaleza (Nv 40–50) rodeados de monstruos de nivel muy alto. Solución:
**la isla actual pasa a ser la ISLA DE LOS GATOS**, se agrega una **ISLA DE LOS PERROS** del mismo tamaño y, entre las dos,
un **CONTINENTE CENTRAL** más grande (Nv 50–80, mazmorras, nadie aparece ahí). PvP en todas partes, como hoy.
Reparto y nombres: `herramientas/mapa_archipielago_concepto.py` (CONT, PERROS, CENTRO, MAZMORRAS, BIOMA) y la vista
`referencias/archipielago_concepto.png` (solo es el boceto del reparto; el arte real es el de generar_mundo_v2).

### Reglas del dueño (importantes)
- **La isla de los gatos NO cambia de forma ni se regenera**: no tocar bosque/pueblo/pantano/puerto/montana/fort .json.
  Solo en `indice.json`: Montañas del Hueso → **Montañas Ronroneo** (gatos, Nv 30–40) y Fortaleza del Huargo → **Ciudadela del León** (gatos, Nv 40–50);
  Puerto Sardina y Pantano Pulga pasan a bando "gatos".
- **Mismo estilo visual exacto que la isla actual**: generar las zonas nuevas con `herramientas/generar_mundo_v2.py`
  (refactorizarlo para generar un continente desde una especificación: forma, centros de zona, río, semilla y ORIGEN global),
  mismos cubos 3x3x3, árboles, flores, piedritas, caminos, río, pueblos con casitas, faro y muelle, castillo con lava, etc.
- Isla de los perros: **mismos biomas que la de gatos, otra forma y otro reparto** (no espejo), mismo espacio (~648 × 648 bloques).
  Prados del Hueso (Nv 1–10, bosque, AQUÍ APARECEN LOS PERROS, en la esquina lejos del centro), Villa Cola Feliz (5–15, pueblo),
  Puerto Hocico (15–25, costa con faro), Ciénaga Garrapata (20–30, pantano), Picos del Aullido (30–40, montaña nevada),
  Fortaleza del Huargo (40–50, volcán con castillo; la que hoy está en la isla gato se "muda" aquí como zona nueva).
  Lo de nivel alto mira hacia el continente central; el inicio queda rodeado de zonas de nivel bajo.
- Continente central (~900 × 900 bloques, más grande que cada isla): Ruinas del Primer Rey (50–60), Selva Esmeralda (55–65),
  Desierto de los Arenales (55–65), Glaciar Bigote Blanco (60–70), Cumbres de la Tormenta (60–70), Volcán Carbón (70–80),
  Valle de las Sombras (70–80). Biomas nuevos (selva, desierto, glaciar, tormenta, sombra, ruinas) en el mismo estilo de cubos.
  Cada bioma tiene su elemento en BIOMA["elem"] (para las debilidades por elemento que vienen después).
  **Una entrada de mazmorra por bioma** (MAZMORRAS: Cripta del Primer Rey, Nido del Dragón Esmeralda, Pirámide del Faraón Gato,
  Cueva de Hielo Eterno, Torre del Rayo, Corazón del Volcán, Abismo de las Sombras): por ahora la entrada visible (portal/edificio).
- Uniones de tierra: a cada lado **un istmo natural** y **un puente de piedra**, lo más atractivo visualmente. Sin pantallas de carga.

### Lo demás
- `indice.json`: zonas nuevas con su origen global y bando ("gatos" / "perros" / "neutral"); "inicio" por bando.
- Base y reaparición de los perros en los Prados del Hueso (cliente `Bases`, servidor `servidor/modulos/gatos_vs_perros.lua`).
- Monstruos por zona según su nivel (como ya hiciste en el inicio de los perros): Nv 1–10 alrededor de los Prados; los de nivel
  alto lejos. Monstruos nuevos de nivel 50–80 para el centro (pueden ser versiones más fuertes de los existentes por ahora).
- Bots repartidos por bando en su isla; mapa y minimapa con el mundo completo; carga por chunks y rendimiento con un mundo
  ~3,6 veces más grande (que no baje el FPS en celulares).
- **Avances con imágenes en el estilo real del juego** (`herramientas/vista_mundo.py general`), nunca mapas planos 2D.
  Primero manda la vista de la isla de los perros sola, para aprobarla antes de seguir con el centro.

## TAREA ROBER — HUD nuevo (pedido del dueño, 12 dic 2026)
Captura de referencia: HUD actual con retrato arriba a la izquierda, "30/30", "Día", "Actual: Invierno / Sigue: Primavera",
oro "13", chat grande abajo a la izquierda y botones táctiles a la derecha.
1. **Número de nivel**: el círculo con el nivel (el "6") se dibuja ENCIMA de la barra y del retrato; que quede en su lugar, sin tapar nada.
2. **Barra de vida bugueada**: no baja al recibir daño (en línea marcaba 2.000/2.000). Que siga la vida real (local y la que manda el servidor).
3. **Maná**: que se gaste más rápido (subir el costo de las habilidades y/o bajar la regeneración; proponer números equilibrados).
4. **Quitar "Día" y "Actual/Sigue"** y poner un **RELOJ**: esfera que indica día/noche y la hora del juego (sol y luna que giran),
   y **alrededor, un anillo con las 4 estaciones** que muestra la estación actual y cuánto le queda (días del juego que faltan).
5. **Quitar "30/30"** del HUD (no se entiende qué es).
6. **Oro**: sacarlo del HUD y mostrarlo en la ventana de Equipo/Inventario.
7. **Chat más chico** (menos alto y menos ancho, más transparente; que se pueda expandir al tocarlo).
8. **Retrato** de arriba a la izquierda: que muestre al personaje CON el equipo que tiene puesto (y desnudo si no tiene nada), actualizándose al equipar.
9. **HUD de ataque y habilidades en dos versiones**, detectando la plataforma:
   - **Computador**: barra de habilidades abajo al centro estilo MMO, con teclas (1-4 / Q-E-R-F) y ataque con clic, tiempos de espera visibles, sin el joystick ni los botones táctiles.
   - **Celular**: el botón grande de ataque y los 4 alrededor, pero mejorados (íconos de la habilidad equipada en vez de "+", tiempo de espera en círculo, tamaño cómodo para el pulgar).
Mandar capturas de las dos versiones al terminar.

## TAREA ROBER — Husky siberiano pasa a NINJA (aprobado por el dueño, 12 dic 2026)
El Husky deja de ser "Explorador" y pasa a **Ninja** (el asesino de los perros, distinto del Gato negro). El Pastor alemán sigue Guardián.
Misma estructura que las otras razas: pasiva de clase + 3 ramas de 4 (activa, activa, pasiva, definitiva).

**Pasiva de clase — Maestro de armas** (sus armas tienen pasivas). Arma doble: **Shuriken + Ninjatō**, cambio automático:
- Shuriken (a distancia, alcance = 60% del arquero): 80% de daño; deja 1 **marca de veneno de sapo** (cada marca quita 1% de la vida
  máxima en 4 s). Con **5 marcas** estalla de golpe todo el veneno restante y **aturde 1 s**.
- Ninjatō (cuando el enemigo está a distancia de espada): 90% + hasta 30% extra según la vida perdida del enemigo (máximo con 30% o menos);
  cada golpe +2% velocidad de ataque, hasta 5 cargas (4 s).
- Sin arma: zarpazo doble (igual que las otras razas de dos armas).

**Rama Veneno de sapo**
- Abanico de shuriken (10 maná, 8 s): 5 shuriken en abanico, 60% c/u, cada uno marca.
- Bomba de sapo (14 maná, 14 s): nube 4 s, 1 marca por segundo a los de adentro.
- Veneno concentrado (pasiva): marcas duran 6 s y el estallido de 5 cargas hace +25%.
- Lluvia de mil estrellas (32 maná, 40 s): 3 s lanzando shuriken a todos en rango, 12 × 40%, cada uno marca.

**Rama Ninjatō**
- Corte relámpago (12 maná, 10 s): desliz de 5 bloques atravesando enemigos (150%); si deja a uno bajo 30% de vida, se repite 1 vez gratis.
- Iaidō (16 maná, 14 s): guardia 1 s; si recibe golpe cuerpo a cuerpo contraataca 250% y aturde 1 s; si no, corte de 150%.
- Golpe al indefenso (pasiva): +15% daño a enemigos con control de estado.
- Danza de la luna (30 maná, 35 s): salta entre hasta 3 enemigos, 6 cortes de 70% en 2 s; cada corte suma carga de velocidad.

**Rama Sombra**
- Kawarimi (18 maná, 22 s): durante 5 s esquiva el PRIMER golpe físico; deja un tronco en su lugar y el ninja salta 3 casillas atrás;
  el tronco explota al segundo (60% en área) y aturde 1 s. La magia no se esquiva.
- Kunai con cuerda (10 maná, 9 s): engancha al enemigo y lo JALA hacia el ninja, dejándolo en el alcance de los shuriken (no pegado); 1 marca.
- Sombra veloz (pasiva): tras usar una habilidad de Sombra, +20% velocidad de movimiento 3 s.
- **Pacto sombra** (ACTIVA, definitiva; 30 maná, 40 s): 6 s en que los ataques básicos EJECUTAN a enemigos con 10% de vida o menos;
  cada ejecución alarga el pacto 2 s. Contra jefes no ejecuta: hace 300%.

**Equilibrio:** el aturdimiento de las 5 marcas deja al enemigo 6 s inmune a él; el veneno por marca contra jefes tiene tope de 3× el ataque del ninja.
**Aspecto:** traje ninja negro, pañuelo rojo, máscara en el hocico, Ninjatō a la espalda, shuriken en el cinturón, sobre el pelaje gris y blanco del husky.
Efecto visual propio y coherente para cada habilidad. Capturas al terminar.

## ACTUALIZACIÓN TAREA HUD (12 dic 2026)
cuenta-a ya hizo en main/cuenta-a: reloj del mundo (hora, día/noche, anillo de estaciones), fuera energía/oro/día, oro en Equipo,
retrato con el equipo puesto, aviso de puntos sin insignia, chat más chico, barra de acción MMO en PC, destello al perder vida,
maná ×1,5. **Rober: solo revisar en Godot que todo se vea bien (PC y celular) y ajustar posiciones/encuadre del retrato.** ✅ HECHO (fb624db: además la barra de vida ya baja; el PvP la pisaba cada tick)

## TAREAS ROBER — LISTA DE PENDIENTES (por orden de prioridad, 12 dic 2026)
1. ✅ HECHO (cuenta-b 81e9873: bases, 7 mazmorras y jugadores en mapa y minimapa) **Mapa y minimapa del mundo completo**: hoy fuera de la isla de los gatos se ven azules. Foto/plano del mundo entero
   (isla gatos + centro + isla perros), marcadores de bases, mazmorras y jugadores.
2. ✅ HECHO (ya estaba: 259b4b6, cliente y servidor) **Perros guardados en la Fortaleza vieja**: al entrar, si su posición guardada está en la isla de los gatos y son de nivel bajo,
   mandarlos a su base nueva (Prados del Hueso). Lo mismo en el servidor.
3. **Interior de las 7 mazmorras del continente central** (Cripta del Primer Rey, Nido del Dragón Esmeralda, Pirámide del Faraón Gato,
   Cueva de Hielo Eterno, Torre del Rayo, Corazón del Volcán, Abismo de las Sombras): instancia por party, 3-5 salas con monstruos
   del bioma y un jefe final con botín épico/legendario. Mismo estilo de cubos del mundo.
4. ✅ HECHO en habilidades (ciclo Agua > Fuego > Tierra > Eléctrico > Agua, hielo = agua, naturaleza = tierra; Luz y Oscuridad aparte; petrificado = Tierra; PROPUESTA_ELEMENTOS.md). Monstruos SIN elemento por ahora (vendrán pato de fuego, mono de hielo…) — **Debilidades por elemento según bioma** (BIOMA["elem"] en herramientas/mapa_archipielago_concepto.py): cada habilidad ya tiene
   elemento; monstruos del bioma débiles/resistentes según una tabla (fuego > naturaleza > agua > fuego, hielo, electricidad, luz/oscuridad…).
   Proponer la tabla al dueño antes de aplicarla.
5. ✅ HECHO (https://feralwar.duckdns.org con Caddy, cliente con HTTPS, .aab firmado con servidor/android/compilar.sh) **Servidor para Google Play**: dominio + HTTPS (Caddy o Nginx con Let's Encrypt delante de Nakama en el VPS 45.66.139.11),
   cliente con usar_ssl y el dominio; exportación Android (.aab firmado, preset en export_presets.cfg) y prueba en un celular.
6. **Prueba de carga**: N clientes falsos conectados al servidor real moviéndose y peleando; medir cuántos aguanta el mundo en una
   sola partida y proponer cómo dividirlo (por isla o por canales) si no alcanza.
7. **Rendimiento en celular con el mundo 3,6× más grande**: carga por chunks, LOD de árboles y monstruos lejanos, que no baje de 30 FPS.
8. ✅ HECHO (servidor/web/privacidad.html publicada y tienda/FICHA_PLAY.md) **Textos para Google Play**: política de privacidad (página simple que se pueda publicar) y ficha (descripción corta/larga en español).
Al terminar cada una: avisar con capturas y subir a cuenta-b.
