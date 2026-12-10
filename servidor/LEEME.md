# Servidor online (Fase 2)

Nakama 3.30 + PostgreSQL. La lógica del juego está en `modulos/gatos_vs_perros.lua`
(cuentas con personaje guardado, partida del mundo en tiempo real y PvP entre bandos).

## Correrlo en local

1. Instalar Docker Desktop (o Docker Engine con el plugin `compose`).
2. En esta carpeta:

   ```
   docker compose up
   ```

   Queda escuchando en `http://localhost:7350` (juego) y `http://localhost:7351` (consola web, usuario `admin`, clave `password`).
3. Abrir el proyecto en Godot 4.7 y ejecutarlo: parte en la pantalla de entrada (`juego3d/escenas/entrada.tscn`).
   - **Crear cuenta**: usuario (3 a 20 letras o números) y contraseña de 8 caracteres o más.
   - **Crear personaje**: elegir bando (gatos o perros) y una raza de ese bando.
     Los gatos aparecen en el Bosque de los Bigotes y los perros en la Fortaleza del Huargo.
4. Para probar con dos jugadores en la misma PC: abrir el juego dos veces (en el editor: *Depurar → Ejecutar varias
   instancias → 2*, o dos veces el ejecutable) y entrar con dos cuentas distintas.

El cliente se conecta a `localhost:7350` con la clave de servidor `defaultkey`. Para otro servidor:
`godot -- --servidor=192.168.1.20` (o `--puerto=7350`, `--clave_servidor=...`).

Para detenerlo: `Ctrl+C`; para borrar las cuentas de prueba: `docker compose down -v`.

## Qué guarda el servidor

Colección `personajes`, clave `actual`, por usuario (solo el servidor la escribe):
`{ bando, raza, nivel, x, y, z }`. La posición se guarda al salir del mundo y cada 10 segundos.

## Mensajes de la partida del mundo

| op | sentido | datos |
|---|---|---|
| 1 | cliente → servidor | `{x, y, z, a, m}` posición, ángulo, caminando |
| 2 | cliente → servidor | `{objetivo}` id del jugador golpeado |
| 10 | servidor → todos | lista `{id, nombre, bando, raza, x, y, z, a, m, vida, ko}` (10 veces por segundo) |
| 11 | servidor → todos | `{atacante, objetivo, danio, vida}` |
| 12 | servidor → todos | `{atacante, objetivo}` KO |
| 13 | servidor → todos | `{objetivo}` reaparece con la vida llena (el cliente lo pone en la base de su bando) |

El servidor revisa que el golpe sea entre bandos distintos, el alcance, el enfriamiento y la vida.

## Battleground

Gatos contra perros en 4 modos (captura la bandera, conquista de puntos, deathmatch, romper el cristal), mínimo 3 por
equipo, solo jugadores reales. Reglas, arenas y tienda: `juego/datos/battleground.json` (lo escribe
`herramientas/battleground.py`). La cola vive en la partida del mundo; cuando un modo junta 3 y 3 se crea una partida
del mismo módulo (etiqueta `bg_<modo>`) y el cliente cambia de partida por el mismo socket. Al terminar, monedas de
batalla (`monedas_bg` del personaje) para comprar equipo de batalla y consumibles.

| op | sentido | datos |
|---|---|---|
| 20 | cliente → mundo | `{modo}` entrar a la cola (`""` = salir) |
| 21 | cliente → mundo | `{id}` comprar en la tienda |
| 22 | cliente → servidor | `{id}` usar una poción (cura también la vida del PvP) |
| 23 | cliente → batalla | `{bando}` su ataque básico le pegó al cristal de ese bando |
| 30 | mundo → uno | `{modo, gatos, perros, min}` cómo va la cola (cada 1 s) |
| 31 | mundo → uno | `{match_id, modo}` hay equipos: entrar a esa partida |
| 32 | batalla → uno | `{modo, bando, x, y, z}` entró: su base en la arena |
| 33 | batalla → todos | `{modo, prep, queda, puntos, banderas, altares, cristales, vida_cristal, fin}` (2 veces por segundo) |
| 34 | batalla → todos | `{ganador, puntos, monedas, ganadas}` fin de la partida |
| 35 | servidor → uno | `{monedas}` monedas de batalla |
| 36 | batalla → todos | `{texto}` aviso (tomó la bandera, capturó, tomó un altar…) |

## Oro, mercado y chat

El oro (`oro` del personaje) lo da el servidor al validar cada derrota de monstruo (reglas en
`juego/datos/mercado.json`, `herramientas/mercado.py`). Mercado entre jugadores, uno solo para todos, en la partida del
mundo: publicaciones guardadas en la colección `mercado` (del sistema); al vendedor le llega el precio menos la
comisión (al tiro si está en el mundo; si no, queda en `mercado_pendiente` y lo cobra al entrar). Chat por canales;
party en la memoria de la partida del mundo; gremios guardados en `gremios` (del sistema) y `gremio` del personaje.

| op | sentido | datos |
|---|---|---|
| 24 | cliente → mundo | `{}` pedir la lista del mercado |
| 25 | cliente → mundo | `{de, cosa, n, precio}` publicar (de `inventario` o `bolsa`) |
| 26 / 27 | cliente → mundo | `{id}` comprar / retirar lo propio |
| 37 | mundo → uno | `{lista, oro}` |
| 38 | servidor → uno | `{oro, ganado}` |
| 39 | mundo → uno | `{texto, accion, cosa, n, oro}` aviso del mercado |
| 40 | cliente → servidor | `{canal, texto}` canal: global, local, party, gremio, comercio |
| 41 | cliente → mundo | `{que, nombre}` party_invitar/aceptar/salir, gremio_crear/invitar/aceptar/salir |
| 42 | servidor → algunos | `{canal, id, nombre, bando, texto}` (canal "sistema": avisos a uno) |
| 43 | mundo → uno | `{party: {lider, miembros}, gremio: {nombre, lider, miembros}}` |
| 44 | mundo → uno | `{tipo, de, nombre}` invitación a party o gremio |
