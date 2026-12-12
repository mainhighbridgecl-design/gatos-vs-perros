# Elementos (12 dic 2026) — APLICADO en las habilidades; los monstruos todavía sin elemento


Decisión del dueño: **Agua, Fuego, Eléctrico, Hielo y Tierra** (la naturaleza cuenta como tierra), y aparte **Luz y
Oscuridad**. Los golpes normales y las habilidades sin elemento son **Físico** (siempre neutro).
Tabla en juego3d/combate/elementos.gd. **Los monstruos NO tienen elemento por ahora** (vendrán el pato de fuego, el mono
de hielo...); cuando uno traiga "elemento" en monstruos.json, ya cuenta. **Un enemigo petrificado cuenta como Tierra.**

## Tabla
Cada uno de los 5 le gana a 2 y pierde contra 2. Eficaz +25% de daño, resistido −20%.

| Elemento | Le gana a | Pierde contra |
|---|---|---|
| Agua | Fuego (lo apaga), Tierra (la vuelve barro) | Eléctrico, Hielo |
| Fuego | Eléctrico (quema), Hielo (lo derrite) | Agua, Tierra |
| Eléctrico | Agua (conduce), Hielo (lo quiebra) | Fuego, Tierra |
| Hielo | Agua (la congela), Tierra (escarcha las plantas) | Fuego, Eléctrico |
| Tierra | Fuego (lo ahoga), Eléctrico (lo descarga) | Agua, Hielo |
| Luz | Oscuridad | Oscuridad |
| Oscuridad | Luz | Luz |

## Qué quedó hecho
- Habilidades con elemento (el resto es Físico):
  - Fuego: Bola de fuego, Muro de llamas, Meteoro (Esfinge)
  - Eléctrico: Chispa, Tormenta eléctrica (Esfinge)
  - Agua: Espíritu del río, Lluvia sanadora, Tormenta del espíritu (Golden)
  - Luz: Rayo sagrado, Martillo de luz, Juicio (Angora)
  - Oscuridad: Orbe sombrío, Eclipse, Maldición ancestral (Labrador)
  - Hielo: Lanza de hielo, Nova helada, Ventisca (Esfinge); Piolet, Grieta de hielo, Aliento helado, Bola de nieve,
    Tormenta del norte (Husky)
  - Tierra: Temblor, Avalancha (Mastín); Garras del abismo, Mirada de piedra, Sello de piedra (Labrador);
    Raíces atrapantes, Bosque vivo (Golden); Flecha de enredadera (Mau)
- La ventana de habilidades muestra el elemento ("Activa · … · Fuego").
- Al pegar: "¡Eficaz!" del color del elemento o "Resiste" en gris sobre el monstruo.
- Solo contra monstruos y jefes; en PvP no cuenta.
- Para darle elemento a un monstruo: "elemento": "fuego" (o agua, electrico, luz, oscuridad) en juego/datos/monstruos.json.
