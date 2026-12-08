# Tareas y reparto

Ramas: `cuenta-a` (coordinación y arte), `cuenta-b` (Rober: código), `main` (se junta lo aprobado).
Rober hace la mayor parte del trabajo. Antes de agregar algo que el dueño no pidió, preguntar.

## Fase 1 — primera parte jugable (Rober, rama `cuenta-b`)
- [ ] Proyecto Godot 4 en `juego/` (GDScript), orientación horizontal, exportable a Android.
- [ ] Mapa isométrico de bloques "Pantano Pulga" (~40×40) con relieve, rampas, río y puente, meseta con torre, árboles y objetos, usando `arte/terreno` y `arte/objetos`. Debe verse como `referencias/mapa_acercamiento.png`.
- [ ] Orden de dibujo por profundidad correcto (bloques y objetos altos tapan lo de atrás).
- [ ] Maine Coon jugable con joystick: 4 direcciones diagonales, alterna camina1/camina2 al moverse, quieto al parar; sube y baja rampas; no atraviesa agua profunda, árboles ni rocas.
- [ ] HUD con piezas de `arte/hud`: vida, maná, EXP, energía 30/30, moneda, icono día/noche, marco de minimapa; botón de ataque grande + 4 slots "+" en arco, sin texto.
- [ ] Muñeco de entrenamiento: ataque cuerpo a cuerpo, número de daño flotante, barra de vida que se recarga.
- [ ] Cámara que sigue al jugador, zoom con pellizco (rueda en PC).

## Fases siguientes (no empezar hasta aprobación)
2. Online con Nakama: cuentas, facciones, ver a otros jugadores, PvP.
3. Party.
4. Bosses (dragones y animales fuertes).
5. Equipo: inventario, rarezas, crafteo, forja, refinamiento y mejora.
6. Resto: stats, builds por ramas, energía, día/noche, torres y guerra semanal, monetización.
