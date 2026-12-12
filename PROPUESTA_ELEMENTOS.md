# Propuesta: debilidades por elemento (12 dic 2026)

Decisión del dueño: por ahora los elementos son **Agua, Fuego y Eléctrico**, y aparte **Luz y Oscuridad**.
Los golpes normales y las habilidades sin elemento son **Físico** (siempre neutro).
Falta que el dueño confirme la tabla de abajo; recién ahí se aplica en el juego y en el servidor.

## Tabla
Agua, Fuego y Eléctrico forman un triángulo (cada uno le gana a uno y pierde contra otro).
Luz y Oscuridad van aparte: cada una le gana a la otra.

| Elemento | Le gana a (+25% de daño) | Pierde contra (−20% de daño) |
|---|---|---|
| Agua | Fuego (lo apaga) | Eléctrico (el agua conduce) |
| Fuego | Eléctrico (quema los cables) | Agua |
| Eléctrico | Agua | Fuego |
| Luz | Oscuridad | Oscuridad |
| Oscuridad | Luz | Luz |

Con todo lo demás (y Físico contra cualquiera): neutro.

## Monstruos por bioma
- **Agua:** pantano, costa y nieve
- **Fuego:** volcán y desierto
- **Eléctrico:** tormenta
- **Luz:** ruinas
- **Oscuridad:** sombra
- **Sin elemento (Físico):** bosque, selva, pradera y montaña

Ejemplo: en el Corazón del Volcán conviene llevar agua; con eléctrico se pega menos.

## Lo que falta para aplicarlo
1. Darle a cada habilidad su elemento en juego/datos/habilidades.json (solo a las que son claramente de agua, fuego,
   rayo, luz o sombra; el resto queda Físico).
2. Que los monstruos tomen el elemento del bioma de su zona.
3. En pantalla: número de daño amarillo y más grande si es eficaz, gris si el monstruo resiste.
4. Solo contra monstruos y jefes; en PvP no cuenta.
