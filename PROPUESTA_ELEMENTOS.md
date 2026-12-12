# Elementos (12 dic 2026) — APLICADO en las habilidades; los monstruos todavía sin elemento

Decisión del dueño: por ahora los elementos son **Agua, Fuego y Eléctrico**, y aparte **Luz y Oscuridad**.
Los golpes normales y las habilidades sin elemento son **Físico** (siempre neutro).
Aplicado: tabla en juego3d/combate/elementos.gd, campo "elemento" en 14 habilidades de juego/datos/habilidades.json.
**Los monstruos NO tienen elemento por ahora** (decisión del dueño: vendrán monstruos nuevos como el pato de fuego o el
mono de hielo). Mientras tanto el daño no cambia; cuando un monstruo traiga "elemento" en monstruos.json, ya cuenta.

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

## Qué quedó hecho
- Habilidades con elemento (el resto es Físico):
  - Fuego: Bola de fuego, Muro de llamas, Meteoro (Esfinge)
  - Eléctrico: Chispa, Tormenta eléctrica (Esfinge)
  - Agua: Espíritu del río, Lluvia sanadora, Tormenta del espíritu (Golden)
  - Luz: Rayo sagrado, Martillo de luz, Juicio (Angora)
  - Oscuridad: Orbe sombrío, Eclipse, Maldición ancestral (Labrador)
- La ventana de habilidades muestra el elemento ("Activa · … · Fuego").
- Al pegar: "¡Eficaz!" del color del elemento o "Resiste" en gris sobre el monstruo.
- Solo contra monstruos y jefes; en PvP no cuenta.
- Para darle elemento a un monstruo: "elemento": "fuego" (o agua, electrico, luz, oscuridad) en juego/datos/monstruos.json.
