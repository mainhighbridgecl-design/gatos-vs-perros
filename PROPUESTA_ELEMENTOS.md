# Propuesta: debilidades por elemento (para aprobar, 12 dic 2026)

Nada de esto está aplicado todavía. Cuando el dueño lo apruebe (o lo cambie), se aplica en el cliente y en el servidor.

## Elementos
Fuego, Agua, Naturaleza, Tierra, Viento, Hielo, Electricidad, Luz, Oscuridad y **Físico** (los golpes normales y las
habilidades sin elemento: siempre neutro).

## Tabla
Cada elemento es **fuerte contra 2** y **débil contra 2**; con el resto, neutro.

| Elemento | Fuerte contra (+25% de daño) | Débil contra (recibe +25%) |
|---|---|---|
| Fuego | Naturaleza, Hielo | Agua, Tierra |
| Agua | Fuego, Tierra | Naturaleza, Hielo |
| Naturaleza | Agua, Tierra | Fuego, Viento |
| Tierra | Electricidad, Fuego | Agua, Naturaleza |
| Viento | Naturaleza, Electricidad | Hielo, Electricidad |
| Hielo | Agua, Viento | Fuego, Electricidad |
| Electricidad | Viento, Hielo | Tierra, Viento |
| Luz | Oscuridad | Oscuridad |
| Oscuridad | Luz | Luz |

(Viento y Electricidad se ganan uno al otro, igual que Luz y Oscuridad: el que pega primero gana la ventaja.)

Golpe a un monstruo **resistente** (su elemento es fuerte contra el de la habilidad): −20% de daño.

## Monstruos por bioma (BIOMA["elem"] de herramientas/mapa_archipielago_concepto.py)
- Bosque y Selva: Naturaleza · Pradera: Viento · Pantano y Costa: Agua · Montaña y Desierto: Tierra
- Nieve: Hielo · Volcán: Fuego · Ruinas: Luz · Sombra: Oscuridad · Tormenta: Electricidad

Ejemplo: en el Corazón del Volcán (fuego) conviene llevar agua o tierra; la naturaleza recibe castigo.

## Lo que falta para aplicarlo
1. Las habilidades **todavía no tienen elemento** en juego/datos/habilidades.json (solo colores en los efectos).
   Se agregaría un campo `"elemento"` a cada una, sacado de su efecto (bola de fuego → Fuego, rayo → Electricidad, etc.).
2. Los monstruos toman el elemento del bioma de su zona.
3. En pantalla: número de daño **amarillo y más grande** si es fuerte, **gris** si resiste, y el texto "¡Eficaz!" / "Resiste".
4. Solo contra monstruos y jefes; **en PvP no cuenta** (para no desequilibrar las razas).
