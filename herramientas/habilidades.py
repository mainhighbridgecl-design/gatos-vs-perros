"""Habilidades de las 14 razas (fuente única). Escribe juego/datos/habilidades.json.

Cada raza: una pasiva propia + 3 ramas. Cada rama: 3 activas (nv 1, 10 y 30, la última es la definitiva) y 1 pasiva (nv 20).
El jugador pone 4 activas en los slots alrededor del botón de ataque y 2 pasivas en los slots hexagonales,
mezclando ramas como quiera (build). 1 punto de talento por nivel: desbloquea o mejora (hasta rango 5). Nivel máximo 50.
Daño en % del ataque. Iconos = arte/hud/habilidad_<icono>.png y pasiva_<icono>.png.
Todo para todo público: sin sangre, los derrotados quedan KO con estrellitas.

python3 herramientas/habilidades.py
"""
import json, os

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def A(nombre, icono, mana, enf, texto):
    return {"tipo": "activa", "nombre": nombre, "icono": icono, "mana": mana, "enfriamiento": enf, "texto": texto}


def P(nombre, icono, texto):
    return {"tipo": "pasiva", "nombre": nombre, "icono": icono, "texto": texto}


def rama(nombre, icono, a1, a2, pas, defin):
    a1["nivel"], a2["nivel"], pas["nivel"], defin["nivel"] = 1, 10, 20, 30
    defin["definitiva"] = True
    return {"nombre": nombre, "icono": icono, "habilidades": [a1, a2, pas, defin]}


RAZAS = [
    # ================================================================ GATOS (de noche +10%)
    ("gatos", "maine_coon", "Maine Coon", "Guerrero",
     P("Melena de león", "escudo", "+8% vida máxima."),
     [rama("Mandoble", "garras",
           A("Tajo giratorio", "garras", 10, 6, "Gira con el mandoble y golpea a todos alrededor (140%)."),
           A("Embestida", "viento", 12, 10, "Corre hasta 5 bloques y golpea al primero (120%); lo derriba 0,5 s."),
           P("Filo del león", "garras", "+12% daño crítico con el mandoble."),
           A("Corte del rey", "garras", 30, 25, "Golpe gigante en cono hacia adelante (350%).")),
      rama("Defensa", "escudo",
           A("Grito de guerra", "escudo", 10, 12, "Los enemigos cercanos te atacan a ti 4 s; tú ganas +20% defensa."),
           A("Muro de acero", "escudo", 14, 16, "Bloquea el 60% del daño que recibes por 3 s."),
           P("Piel dura", "escudo", "+10% defensa; +5% más si tienes menos de la mitad de vida."),
           A("Fortaleza", "escudo", 30, 40, "6 s sin ser derribado y recuperas 3% de vida por segundo.")),
      rama("Furia", "fuego",
           A("Rugido", "fuego", 8, 14, "+25% velocidad de ataque por 6 s."),
           A("Salto aplastante", "tierra", 14, 12, "Salta 2 bloques y cae golpeando el área (160%)."),
           P("Sangre fría", "fuego", "Cada golpe crítico reduce 1 s el enfriamiento de tus habilidades."),
           A("Furia del bosque", "fuego", 30, 35, "10 s con +40% daño y golpes que alcanzan a 2 enemigos."))]),

    ("gatos", "esfinge", "Esfinge", "Mago",
     P("Mente antigua", "luz", "+10% maná máximo y +1 maná por segundo."),
     [rama("Fuego", "fuego",
           A("Bola de fuego", "fuego", 10, 3, "Lanza una bola que explota al chocar (150% en área chica)."),
           A("Muro de llamas", "fuego", 16, 14, "Muro de 5 bloques que quema a quien lo cruza (40% por segundo, 5 s)."),
           P("Brasas", "fuego", "Tus hechizos de fuego dejan al enemigo quemándose (30% en 3 s)."),
           A("Meteoro", "fuego", 35, 30, "Cae un meteoro del cielo tras 1 s (400% en área grande).")),
      rama("Hielo", "hielo",
           A("Lanza de hielo", "hielo", 10, 4, "Atraviesa la fila de enemigos (120%) y los frena 30% por 2 s."),
           A("Nova helada", "hielo", 18, 15, "Congela a los enemigos alrededor por 2 s."),
           P("Escarcha", "hielo", "+15% daño a enemigos frenados o congelados."),
           A("Ventisca", "hielo", 35, 30, "Tormenta de nieve 6 s en un área (60% por segundo y frena 50%).")),
      rama("Electricidad", "electricidad",
           A("Chispa", "electricidad", 8, 2, "Rayo rápido que salta a 2 enemigos más (90%)."),
           A("Teletransporte", "electricidad", 12, 10, "Aparece hasta 6 bloques adelante, sin ser golpeado."),
           P("Sobrecarga", "electricidad", "Cada 5 hechizos, el siguiente no gasta maná."),
           A("Tormenta eléctrica", "electricidad", 35, 30, "8 rayos caen sobre los enemigos cercanos (120% cada uno)."))]),

    ("gatos", "mau_egipcio", "Mau egipcio", "Arquero",
     P("Ojo de cazador", "flecha", "+2 bloques de alcance con el arco."),
     [rama("Puntería", "flecha",
           A("Disparo cargado", "flecha", 10, 6, "Carga 1 s y dispara una flecha fuerte (220%)."),
           A("Flecha perforante", "flecha", 12, 8, "Atraviesa a todos los enemigos en línea (140%)."),
           P("Mano firme", "flecha", "+15% probabilidad de crítico si no te mueves 2 s."),
           A("Ojo del halcón", "flecha", 30, 30, "8 s: cada flecha es crítica y llega 4 bloques más lejos.")),
      rama("Lluvia", "viento",
           A("Flecha múltiple", "flecha", 10, 6, "Dispara 5 flechas en abanico (70% cada una)."),
           A("Salto atrás", "viento", 8, 9, "Salta 4 bloques hacia atrás y suelta una flecha (100%)."),
           P("Carcaj ligero", "viento", "+10% velocidad de ataque y de movimiento."),
           A("Lluvia de flechas", "flecha", 32, 28, "Cae una lluvia de flechas 5 s en un área (80% por segundo).")),
      rama("Naturaleza", "naturaleza",
           A("Flecha de enredadera", "naturaleza", 10, 10, "La flecha amarra al enemigo al suelo 2 s (100%)."),
           A("Trampa de espinas", "naturaleza", 12, 12, "Deja una trampa: el primero que la pisa queda enredado 3 s (150%)."),
           P("Hijo del Nilo", "naturaleza", "Recuperas 2% de vida cada vez que derrotas a un enemigo."),
           A("Halcón compañero", "naturaleza", 30, 45, "Llama a un halcón que ataca a tu objetivo 15 s (60% por golpe)."))]),

    ("gatos", "angora", "Angora", "Clérigo",
     P("Pelaje sagrado", "luz", "Tus curaciones son 10% más fuertes."),
     [rama("Sanación", "luz",
           A("Luz curativa", "luz", 12, 3, "Cura a un aliado o a ti (25% de la vida máxima)."),
           A("Círculo de luz", "luz", 20, 14, "Área que cura 5% de vida por segundo a los aliados, 6 s."),
           P("Gracia", "luz", "Al curar a alguien con poca vida, la curación es 20% más fuerte."),
           A("Renacer", "luz", 40, 90, "Levanta a un aliado KO con 50% de vida.")),
      rama("Protección", "escudo",
           A("Escudo de luz", "escudo", 12, 10, "Escudo que absorbe daño (20% de tu vida máxima) por 6 s."),
           A("Purificar", "agua", 10, 12, "Quita frenos, congelados y veneno a ti y a un aliado."),
           P("Aura serena", "escudo", "Aliados cercanos: +8% defensa."),
           A("Santuario", "escudo", 40, 60, "Burbuja 5 s: nadie adentro puede quedar KO.")),
      rama("Castigo", "luz",
           A("Rayo sagrado", "luz", 10, 3, "Rayo de luz al enemigo (130%); +30% contra jefes."),
           A("Martillo de luz", "luz", 14, 10, "El bastón golpea el suelo: daño en área (120%) y aturde 1 s."),
           P("Luz que pega", "luz", "Cada vez que haces daño, curas 15% de ese daño a ti."),
           A("Juicio", "luz", 35, 30, "Columna de luz del cielo (380%) que también cura a los aliados cerca."))]),

    ("gatos", "gato_negro", "Gato negro", "Ladrón",
     P("Siete vidas", "sombra", "Una vez cada 3 min, un golpe que te dejaría KO te deja con 1 de vida."),
     [rama("Dagas", "garras",
           A("Doble puñalada", "garras", 8, 4, "Dos golpes rápidos (2 × 90%)."),
           A("Abanico de dagas", "garras", 12, 8, "Lanza 6 dagas alrededor (60% cada una)."),
           P("Puntos débiles", "garras", "+20% daño atacando por la espalda."),
           A("Danza de cuchillas", "garras", 30, 28, "3 s girando entre enemigos: 10 golpes de 50%.")),
      rama("Sombras", "sombra",
           A("Paso sombrío", "sombra", 10, 8, "Aparece detrás del enemigo y lo golpea (130%)."),
           A("Invisible", "sombra", 16, 20, "Te vuelves invisible 5 s; el primer golpe hace +100%."),
           P("Gato de la noche", "sombra", "De noche: +10% velocidad y +10% crítico (además del bonus de los gatos)."),
           A("Mil sombras", "sombra", 32, 40, "3 copias de sombra pelean contigo 8 s (40% de tu daño).")),
      rama("Trucos", "veneno",
           A("Dagas envenenadas", "veneno", 10, 12, "8 s: tus golpes dejan veneno (40% en 4 s)."),
           A("Bomba de humo", "sombra", 12, 16, "Nube 4 s: los enemigos adentro fallan la mitad de sus golpes."),
           P("Manos rápidas", "veneno", "+15% de monedas y de botín al derrotar enemigos."),
           A("Golpe de suerte", "veneno", 30, 35, "Un golpe que siempre es crítico (300%) y roba 10% de vida."))]),

    ("gatos", "siames", "Siamés", "Monje",
     P("Equilibrio", "viento", "+8% esquivar golpes."),
     [rama("Puños", "garras",
           A("Ráfaga de puños", "garras", 8, 4, "5 golpes muy rápidos (5 × 40%)."),
           A("Patada voladora", "viento", 12, 9, "Salta 4 bloques con una patada (140%) que empuja."),
           P("Combo", "garras", "Cada golpe seguido suma +3% daño (hasta +30%)."),
           A("Puño del dragón", "fuego", 32, 30, "Golpe que lanza una onda en línea (400%).")),
      rama("Viento", "viento",
           A("Torbellino", "viento", 12, 10, "Gira como torbellino 2 s y atrae a los enemigos (50% por golpe)."),
           A("Paso del viento", "viento", 8, 7, "Corre 6 bloques muy rápido, esquivando todo."),
           P("Pies ligeros", "viento", "+12% velocidad de movimiento."),
           A("Tornado", "viento", 32, 30, "Tornado que avanza y lanza al aire a los enemigos (250%).")),
      rama("Chi", "agua",
           A("Meditación", "agua", 0, 20, "Quieto 2 s: recuperas 30% de vida y 30% de maná."),
           A("Palma interior", "agua", 12, 10, "Golpe que ignora la defensa del enemigo (150%)."),
           P("Cuerpo templado", "agua", "+10% vida y +10% defensa."),
           A("Mil palmas", "agua", 35, 35, "Lluvia de palmas de energía en área (6 × 80%)."))]),

    ("gatos", "gato_rubio", "Gato rubio", "Callejero",
     P("Pillo del barrio", "garras", "+10% de monedas y +5% de experiencia."),
     [rama("Garrote", "tierra",
           A("Garrotazo", "tierra", 8, 5, "Golpe fuerte (170%) que aturde 0,5 s."),
           A("Golpe de pandilla", "tierra", 12, 10, "3 golpes seguidos, el último derriba (3 × 80%)."),
           P("Brazos fuertes", "tierra", "+10% daño con el garrote."),
           A("Remolino callejero", "tierra", 30, 28, "Gira con el garrote 4 s golpeando todo alrededor (60% cada 0,5 s).")),
      rama("Pelea sucia", "veneno",
           A("Arena a los ojos", "tierra", 8, 12, "El enemigo falla sus golpes 3 s."),
           A("Lata de sardinas", "veneno", 10, 8, "Lanza una lata que rebota entre 3 enemigos (90%)."),
           P("Sin reglas", "veneno", "+15% daño contra enemigos aturdidos o derribados."),
           A("Pandilla", "garras", 30, 45, "Llama a 2 gatos callejeros que pelean contigo 12 s.")),
      rama("Supervivencia", "naturaleza",
           A("Esquive", "viento", 6, 6, "Rueda 3 bloques y esquiva el próximo golpe."),
           A("Bocadillo", "naturaleza", 10, 18, "Come algo rico: recuperas 30% de vida en 3 s."),
           P("Siete oficios", "naturaleza", "-10% enfriamiento de todas tus habilidades."),
           A("Gato con suerte", "naturaleza", 30, 60, "10 s: +30% velocidad, +30% esquivar y el botín es mejor."))]),

    # ================================================================ PERROS (de día +10%)
    ("perros", "mastin_tibetano", "Mastín tibetano", "Tanque",
     P("Muralla viva", "escudo", "+15% vida máxima."),
     [rama("Escudo", "escudo",
           A("Golpe de escudo", "escudo", 8, 6, "Golpe con el escudo (120%) que aturde 1 s."),
           A("Provocar", "escudo", 10, 12, "Los enemigos cercanos te atacan a ti 5 s."),
           P("Bloqueo", "escudo", "20% de probabilidad de bloquear la mitad de un golpe."),
           A("Bastión", "escudo", 35, 45, "8 s: recibes 50% menos daño y proteges a los aliados detrás de ti.")),
      rama("Maza", "tierra",
           A("Mazazo", "tierra", 10, 5, "Golpe pesado (180%)."),
           A("Temblor", "tierra", 14, 12, "Golpea el suelo: área (110%) y frena 40% por 3 s."),
           P("Peso pesado", "tierra", "Tus golpes no pueden ser esquivados."),
           A("Avalancha", "tierra", 32, 30, "Carga 6 bloques arrastrando a los enemigos (300%).")),
      rama("Montaña", "hielo",
           A("Pelaje de nieve", "hielo", 10, 18, "Escudo que absorbe 25% de tu vida máxima por 6 s."),
           A("Aullido helado", "hielo", 12, 14, "Los enemigos cercanos pegan 20% menos por 5 s."),
           P("Inamovible", "hielo", "No te pueden empujar ni derribar."),
           A("Guardián del Himalaya", "hielo", 35, 60, "Durante 6 s no puedes quedar KO."))]),

    ("perros", "golden_retriever", "Golden retriever", "Chamán sanador",
     P("Buen amigo", "naturaleza", "Los aliados cerca de ti recuperan 1% de vida por segundo."),
     [rama("Tótem", "naturaleza",
           A("Tótem de vida", "naturaleza", 16, 14, "Pone un tótem que cura 4% por segundo a los aliados cerca, 8 s."),
           A("Toque sanador", "naturaleza", 12, 3, "Cura a un aliado o a ti (25% de la vida máxima)."),
           P("Raíces", "naturaleza", "Tus tótems duran 3 s más."),
           A("Gran espíritu", "naturaleza", 40, 90, "Levanta a todos los aliados KO cercanos con 30% de vida.")),
      rama("Espíritus", "agua",
           A("Espíritu del río", "agua", 10, 3, "Ola de agua al enemigo (130%) que lo empuja."),
           A("Lluvia sanadora", "agua", 20, 16, "Lluvia 5 s: cura a aliados y moja a los enemigos (frena 20%)."),
           P("Corriente", "agua", "Al curar, el aliado gana +10% velocidad 3 s."),
           A("Tormenta del espíritu", "agua", 35, 30, "Gran ola en área (350%) que cura a los aliados que toca.")),
      rama("Naturaleza", "tierra",
           A("Raíces atrapantes", "naturaleza", 12, 12, "Enreda a los enemigos de un área 2 s (80%)."),
           A("Piel de roble", "tierra", 12, 16, "Tú o un aliado: +30% defensa por 6 s."),
           P("Hermano del bosque", "tierra", "+10% daño de tus hechizos de naturaleza."),
           A("Bosque vivo", "naturaleza", 35, 40, "Crecen árboles que golpean a los enemigos 6 s (100% por segundo)."))]),

    ("perros", "labrador", "Labrador", "Brujo",
     P("Cazador de almas", "alma", "+10% daño a enemigos con control de estado (petrificado, aturdido, congelado...)."),
     [rama("Sombra", "sombra",
           A("Orbe sombrío", "sombra", 10, 3, "Bola de sombra que explota al chocar (150% en área chica)."),
           A("Garras del abismo", "piedra", 16, 14, "Garras salen del suelo en línea de 5 bloques (180%) y petrifican 1 s."),
           P("Oscuridad profunda", "sombra", "+15% probabilidad de crítico con los hechizos de sombra."),
           A("Eclipse", "sombra", 35, 30, "Oscurece un área grande 6 s: 70% por segundo y los de adentro no ven el minimapa.")),
      rama("Maldiciones", "maldicion",
           A("Maldición de pulgas", "maldicion", 8, 6, "40% de daño en 6 s y el enemigo ataca 20% más lento (se rasca)."),
           A("Mirada de piedra", "piedra", 12, 12, "Petrifica 2 s a un enemigo a distancia."),
           P("Contagio", "maldicion", "Cada tic de maldición tiene 15% de petrificar 1 s; al caer un maldito, su maldición salta a otro cercano."),
           A("Maldición ancestral", "maldicion", 35, 35, "Maldice a todos en el área: 300% repartido en 8 s y −30% defensa.")),
      rama("Espíritus", "espiritu",
           A("Hueso fantasma", "espiritu", 10, 4, "Hueso espectral que rebota entre 3 enemigos (90% cada uno)."),
           A("Sello de piedra", "piedra", 14, 15, "Instantáneo: petrifica 1,5 s a todos los enemigos a 3 bloques (80%) y revela a los invisibles."),
           P("Vínculo de almas", "espiritu", "El 10% del daño de tus hechizos te cura."),
           A("Manada espectral", "espiritu", 35, 40, "4 lobos fantasma atacan 12 s; el primer golpe de cada uno aterroriza 1 s."))]),

    ("perros", "beagle", "Beagle", "Rastreador",
     P("Nariz de oro", "flecha", "Ves a los enemigos invisibles cerca de ti."),
     [rama("Ballesta", "flecha",
           A("Virote certero", "flecha", 8, 4, "Disparo rápido y fuerte (150%)."),
           A("Ráfaga", "flecha", 12, 8, "4 virotes seguidos (4 × 60%)."),
           P("Ojo de rastreador", "flecha", "+15% daño a enemigos marcados."),
           A("Disparo de cacería", "flecha", 30, 30, "Virote gigante que atraviesa todo (400%).")),
      rama("Rastreo", "naturaleza",
           A("Marcar presa", "naturaleza", 6, 10, "Marca al enemigo 8 s: lo ves siempre y recibe +10% daño."),
           A("Aullido de cacería", "viento", 10, 16, "Tú y los aliados cerca: +20% velocidad por 6 s."),
           P("Sigue el rastro", "naturaleza", "Al derrotar a un enemigo marcado, se reinicia Marcar presa."),
           A("Jauría", "naturaleza", 32, 45, "Llama a 3 sabuesos que atacan a tu objetivo 12 s.")),
      rama("Trampas", "tierra",
           A("Cepo", "tierra", 10, 12, "Pone una trampa: el que la pisa queda atrapado 3 s (120%)."),
           A("Red", "naturaleza", 12, 14, "Lanza una red que frena 60% a los enemigos de un área 3 s."),
           P("Cazador astuto", "tierra", "Puedes tener 3 trampas puestas a la vez."),
           A("Campo minado", "tierra", 32, 35, "Pone 6 trampas a tu alrededor de una vez."))]),

    ("perros", "rottweiler", "Rottweiler", "Berserker",
     P("Mandíbula de hierro", "garras", "+10% daño cuerpo a cuerpo."),
     [rama("Hachas", "garras",
           A("Doble hachazo", "garras", 8, 4, "Dos hachazos rápidos (2 × 100%)."),
           A("Torbellino de hachas", "garras", 14, 10, "Gira con las hachas golpeando alrededor (3 × 70%)."),
           P("Filo dentado", "garras", "Tus golpes dejan al enemigo 10% más débil 3 s."),
           A("Ejecutar", "garras", 30, 25, "Golpe enorme (300%); el doble a enemigos con menos de 30% de vida.")),
      rama("Furia", "fuego",
           A("Rabia", "fuego", 0, 15, "+30% daño por 8 s, pero recibes 10% más daño."),
           A("Salto furioso", "fuego", 12, 10, "Salta sobre el enemigo (150%) y lo derriba."),
           P("Mientras más duele", "fuego", "Mientras menos vida tengas, más daño haces (hasta +40%)."),
           A("Frenesí", "fuego", 30, 40, "10 s: +50% velocidad de ataque y cada golpe te cura 3%.")),
      rama("Aguante", "escudo",
           A("Gruñido", "escudo", 8, 14, "Los enemigos cercanos pegan 20% menos 5 s."),
           A("Segundo aire", "escudo", 10, 25, "Recuperas 25% de vida al instante."),
           P("Duro de roer", "escudo", "+12% vida máxima."),
           A("Imparable", "escudo", 32, 50, "6 s sin poder ser frenado, aturdido ni derribado; +30% defensa."))]),

    ("perros", "pastor_aleman", "Pastor alemán", "Guardián",
     P("Lealtad", "escudo", "Los aliados cerca de ti: +5% defensa y +5% daño."),
     [rama("Lanza", "flecha",
           A("Estocada", "flecha", 8, 4, "Lanzazo largo de 3 bloques (140%)."),
           A("Barrido", "viento", 12, 8, "Barre en semicírculo (120%) y empuja."),
           P("Alcance", "flecha", "Tus golpes con la lanza llegan 1 bloque más lejos."),
           A("Lanza del guardián", "luz", 30, 28, "Lanza la lanza: atraviesa todo en línea (350%) y vuelve.")),
      rama("Escudo", "escudo",
           A("Cubrir aliado", "escudo", 10, 12, "Salta junto a un aliado: recibes tú la mitad de su daño 5 s."),
           A("Muro de escudos", "escudo", 14, 16, "Bloquea todos los proyectiles de frente por 4 s."),
           P("Formación", "escudo", "Cada aliado cerca te da +3% defensa (hasta +15%)."),
           A("Bandera del bando", "escudo", 32, 60, "Planta una bandera 10 s: aliados cerca +20% defensa y daño.")),
      rama("Policía", "electricidad",
           A("Silbato", "electricidad", 8, 12, "Aturde 1,5 s al enemigo de enfrente."),
           A("Persecución", "viento", 10, 10, "Corre hacia un enemigo y lo frena 40% por 3 s (110%)."),
           P("Disciplina", "electricidad", "-15% enfriamiento de Silbato y Persecución."),
           A("Orden de arresto", "electricidad", 32, 35, "El enemigo queda inmóvil 3 s y recibe +25% daño de todos."))]),

    ("perros", "husky_siberiano", "Husky siberiano", "Explorador",
     P("Hijo de la nieve", "hielo", "+10% velocidad de movimiento; en la nieve, +20%."),
     [rama("Piolet", "hielo",
           A("Piolet", "hielo", 8, 4, "Golpe con el piolet (150%)."),
           A("Escalada", "tierra", 10, 8, "Salta 3 bloques hacia arriba o hacia adelante."),
           P("Agarre firme", "tierra", "Saltas 1 bloque más alto (como las profesiones de salto)."),
           A("Grieta de hielo", "hielo", 30, 28, "Raja el suelo en línea: daño (300%) y congela 2 s.")),
      rama("Ventisca", "hielo",
           A("Aliento helado", "hielo", 10, 6, "Sopla frío en cono (110%) y frena 30%."),
           A("Bola de nieve", "hielo", 8, 5, "Lanza una bola de nieve que crece (100% a 200%)."),
           P("Frío de la tundra", "hielo", "+15% daño a enemigos frenados."),
           A("Tormenta del norte", "hielo", 34, 32, "Ventisca alrededor tuyo 6 s (70% por segundo, frena 50%).")),
      rama("Trineo", "viento",
           A("Carrera", "viento", 8, 12, "+50% velocidad por 4 s."),
           A("Aullido de manada", "viento", 10, 18, "Tú y los aliados cerca: +15% daño por 6 s."),
           P("Mochila de explorador", "viento", "+10 espacios en el inventario y +10% de botín."),
           A("Trineo", "viento", 30, 40, "Arrastras un trineo 5 s atropellando todo (200% por golpe)."))]),
]


def main():
    salida = []
    import re, unicodedata
    def slug(t):
        t = unicodedata.normalize("NFKD", t).encode("ascii", "ignore").decode().lower()
        return re.sub(r"[^a-z0-9]+", "_", t).strip("_")
    for (bando, rid, nombre, clase, pas, ramas) in RAZAS:
        assert len(ramas) == 3
        pas["id"] = rid + "__" + slug(pas["nombre"])
        for r in ramas:
            for h in r["habilidades"]:
                h["id"] = rid + "__" + slug(h["nombre"])
        salida.append({"bando": bando, "id": rid, "nombre": nombre, "clase": clase, "pasiva_raza": pas, "ramas": ramas})
    reglas = {
        "slots_activas": 4, "slots_pasivas": 2,
        "nivel_max": 50, "puntos_por_nivel": 1, "rango_max": 5,
        "mejora_por_rango": "+15% del efecto por rango (daño, curación, duración o escudo)",
        "orden_rama": "activa nv 1 -> activa nv 10 -> pasiva nv 20 -> definitiva nv 30; cada una pide la anterior de su rama",
        "niveles_rama": {"activa_1": 1, "activa_2": 10, "pasiva": 20, "definitiva": 30},
        "efectos_pasivas": PASIVAS_EFECTO,
    }
    ruta = os.path.join(RAIZ, "juego", "datos", "habilidades.json")
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump({"reglas": reglas, "razas": salida}, f, ensure_ascii=False, indent=1)
    n = sum(len(r["habilidades"]) for x in salida for r in x["ramas"]) + len(salida)
    print("razas", len(salida), "habilidades", n, "->", ruta)


# ----------------------------------------------------------------------------- efectos visuales (uno propio por activa)
# Todo en el estilo del juego: cubitos y partículas cuadradas, colores del elemento, sin sangre.
EFECTOS = {
    # Maine Coon
    "Tajo giratorio": "Media luna plateada que da una vuelta completa alrededor del gato, con chispitas blancas.",
    "Embestida": "Estela de cubitos de polvo detrás y un destello dorado al chocar.",
    "Corte del rey": "La espada brilla dorada, deja un abanico de luz gigante y una corona de cubitos dorados sobre la cabeza.",
    "Grito de guerra": "Onda roja que sale del pecho en anillo y un signo de exclamación rojo sobre cada enemigo.",
    "Muro de acero": "Escudo cuadrado de placas grises translúcidas frente al gato; chispas al recibir golpes.",
    "Fortaleza": "Cúpula de bloques de piedra transparentes y cubitos verdes que suben mientras cura.",
    "Rugido": "Cabeza de león hecha de cubitos naranjas que ruge y se desarma; aura naranja que titila.",
    "Salto aplastante": "Sombra que crece en el suelo y al caer un anillo de bloques de tierra que saltan y se hunden.",
    "Furia del bosque": "Melena en llamas naranjas, hojas verdes girando alrededor y el arma con borde de fuego.",
    # Esfinge
    "Bola de fuego": "Esfera de cubitos naranjas y amarillos con cola de humo; al chocar, estallido de cubos rojos.",
    "Muro de llamas": "Fila de 5 columnas de fuego de vóxeles que suben y bajan como olas.",
    "Meteoro": "Círculo rojo de aviso en el suelo; cae una roca de lava con estela y deja un cráter brillante que se apaga.",
    "Lanza de hielo": "Carámbano celeste largo que atraviesa en línea dejando escarcha blanca en el suelo.",
    "Nova helada": "Anillo de cristales de hielo que se expande; los enemigos quedan dentro de un cubo de hielo.",
    "Ventisca": "Nube gris sobre el área, copos cuadrados que caen en diagonal y el suelo se pinta blanco.",
    "Chispa": "Rayo amarillo en zigzag que salta de enemigo en enemigo con un chasquido azul.",
    "Teletransporte": "El gato se deshace en cubitos violetas y se rearma en el destino con un destello.",
    "Tormenta eléctrica": "Nubes negras chicas sobre cada enemigo y rayos verticales amarillos con destello blanco.",
    # Mau egipcio
    "Disparo cargado": "Flecha que brilla cada vez más mientras carga; sale con estela verde y anillo de viento.",
    "Flecha perforante": "Flecha con punta de luz que deja un túnel de anillos blancos en su camino.",
    "Ojo del halcón": "Ojo dorado gigante sobre el gato por un instante; flechas con estela dorada todo el rato.",
    "Flecha múltiple": "Abanico de 5 flechas con estelas verdes claras.",
    "Salto atrás": "Remolino de hojas en el lugar donde estaba y flecha que sale en el aire.",
    "Lluvia de flechas": "Flechas que suben al cielo y caen como lluvia en un círculo marcado en verde.",
    "Flecha de enredadera": "Flecha con hojas; al pegar brotan enredaderas de cubitos verdes que amarran al enemigo.",
    "Trampa de espinas": "Flor de espinas escondida en el pasto que se abre de golpe con espinas marrones.",
    "Halcón compañero": "Halcón de vóxeles que baja en picada del cielo y vuela en círculos sobre el objetivo.",
    # Angora
    "Luz curativa": "Columna de luz dorada suave sobre el aliado y cruces doradas chicas que suben.",
    "Círculo de luz": "Círculo dorado en el suelo con runas cuadradas que giran y chispitas que suben.",
    "Renacer": "Alas de luz blancas que envuelven al aliado KO; las estrellitas de KO se vuelven doradas y se elevan.",
    "Escudo de luz": "Burbuja dorada transparente con borde de cubitos brillantes que se agrieta al gastarse.",
    "Purificar": "Gotas de agua celeste que caen y lavan; los efectos malos salen como humito gris.",
    "Santuario": "Gran cúpula blanca con un pilar de luz al centro; plumas blancas cayendo.",
    "Rayo sagrado": "Rayo blanco y dorado recto desde el bastón, con destello en forma de estrella al pegar.",
    "Martillo de luz": "Martillo dorado de luz que baja del cielo y golpea el suelo con onda dorada.",
    "Juicio": "Columna gigante de luz blanca desde el cielo y anillo dorado que sana a los aliados.",
    # Gato negro
    "Doble puñalada": "Dos cortes cruzados en X de color violeta oscuro.",
    "Abanico de dagas": "Seis dagas plateadas que salen en estrella girando.",
    "Danza de cuchillas": "El gato se vuelve una silueta negra que salta entre enemigos dejando cortes violetas.",
    "Paso sombrío": "Charco negro bajo el gato, desaparece y sale del charco que aparece detrás del enemigo.",
    "Invisible": "El gato se vuelve casi transparente con borde violeta; solo se ven sus ojos amarillos.",
    "Mil sombras": "Tres copias negras con ojos amarillos que se despegan de su sombra.",
    "Dagas envenenadas": "Las dagas gotean cubitos verdes y dejan burbujas verdes en el enemigo.",
    "Bomba de humo": "Nube gris de cubos que se infla; adentro los enemigos tienen signos de pregunta.",
    "Golpe de suerte": "Trébol de cuatro hojas dorado que aparece y estalla en monedas.",
    # Siamés
    "Ráfaga de puños": "Muchos puños fantasma naranjas al frente, uno tras otro.",
    "Patada voladora": "Estela naranja en arco y círculo de impacto con cubitos blancos.",
    "Puño del dragón": "Dragón chino de cubitos naranjas que sale del puño y avanza en línea.",
    "Torbellino": "Remolino de viento blanco con hojas que gira alrededor del monje.",
    "Paso del viento": "El monje deja copias transparentes celestes detrás al correr.",
    "Tornado": "Tornado alto de cubitos grises y blancos que avanza levantando a los enemigos.",
    "Meditación": "El monje flota en posición de loto con aura celeste y círculos de agua bajo él.",
    "Palma interior": "Huella de una palma azul que atraviesa al enemigo y sale por detrás.",
    "Mil palmas": "Lluvia de palmas azules que caen desde arriba sobre el área.",
    # Gato rubio
    "Garrotazo": "Estrellitas amarillas girando sobre la cabeza del enemigo aturdido.",
    "Golpe de pandilla": "Tres golpes con nubecitas de polvo y un \"¡POW!\" de cubitos en el último.",
    "Remolino callejero": "El garrote deja un círculo de polvo café y hojas de diario volando.",
    "Arena a los ojos": "Puñado de arena de cubitos beige que se esparce en la cara del enemigo.",
    "Lata de sardinas": "Lata plateada que rebota haciendo chispas y suelta sardinitas al final.",
    "Pandilla": "Dos gatos callejeros de vóxeles que saltan desde un tarro de basura.",
    "Esquive": "Rodada con nubecita de polvo y un brillo blanco en el último momento.",
    "Bocadillo": "Pescado de vóxeles que se come en tres mordiscos; corazones verdes suben.",
    "Gato con suerte": "Gato de la suerte dorado que saluda sobre la cabeza y monedas girando alrededor.",
    # Mastín tibetano
    "Golpe de escudo": "Destello cuadrado blanco al frente del escudo y estrellitas sobre el enemigo.",
    "Provocar": "Ondas rojas del mastín y una flecha roja apuntándolo sobre cada enemigo.",
    "Bastión": "Muralla de bloques de piedra translúcidos detrás del mastín y bandera del bando arriba.",
    "Mazazo": "La maza baja con estela gris y deja una grieta en el suelo.",
    "Temblor": "Anillo de bloques de tierra que se levantan y caen en ola.",
    "Avalancha": "Rocas de vóxeles ruedan con el mastín levantando una nube de nieve y polvo.",
    "Pelaje de nieve": "El pelaje se cubre de escarcha blanca y copos que caen alrededor.",
    "Aullido helado": "Onda celeste con copos que sale de la boca en cono.",
    "Guardián del Himalaya": "Montaña de vóxeles fantasma detrás del mastín y aura blanca muy brillante.",
    # Golden retriever
    "Tótem de vida": "Tótem de madera tallada que brota del suelo; sus ojos brillan verdes y sueltan hojas.",
    "Toque sanador": "Patita verde brillante que toca al aliado y deja hojas que giran.",
    "Gran espíritu": "Espíritu de perro gigante verde y translúcido que aúlla al cielo.",
    "Espíritu del río": "Ola de cubitos azules con forma de pez que choca al enemigo.",
    "Lluvia sanadora": "Nube azul pequeña con gotas cuadradas; las gotas son verdes sobre los aliados.",
    "Tormenta del espíritu": "Remolino de agua en el área que se levanta como ola y cae.",
    "Raíces atrapantes": "Raíces cafés de vóxeles que salen del suelo y amarran.",
    "Piel de roble": "Corteza café cubre el cuerpo en placas y salen hojitas.",
    "Bosque vivo": "Brotan 3 arbolitos de vóxeles que mueven las ramas golpeando.",
    # Labrador (Brujo)
    "Orbe sombrío": "Esfera de cubitos morados con chispas verdes y estela de humo negro; al chocar, estallido morado.",
    "Garras del abismo": "Garras negras con borde morado salen del suelo en fila y se hunden; los tocados quedan de piedra gris.",
    "Eclipse": "Disco de sombra en el suelo, el cielo del área se oscurece y una luna negra con aro verde flota encima.",
    "Maldición de pulgas": "Nubecita de pulguitas verdes que salta sobre el enemigo y lo hace rascarse.",
    "Mirada de piedra": "Los ojos del brujo brillan verde y un rayo gris va al enemigo, que queda de piedra.",
    "Maldición ancestral": "Runas moradas giran en el suelo del área y suben calaveritas verdes de cada enemigo.",
    "Hueso fantasma": "Hueso translúcido celeste que salta de enemigo en enemigo dejando estela de espíritus.",
    "Sello de piedra": "Golpe del báculo al suelo: anillo de runas grises que estalla alrededor y deja a todos de piedra.",
    "Manada espectral": "Cuatro lobos de cubitos celestes translúcidos salen de un remolino verde y aúllan.",
    # Beagle
    "Virote certero": "Virote con estela café y anillo de viento al salir.",
    "Ráfaga": "Cuatro virotes en fila rápida con chasquidos de la ballesta.",
    "Disparo de cacería": "Virote gigante que brilla naranja y deja surco en el suelo.",
    "Marcar presa": "Mira roja de cubitos girando sobre la cabeza del enemigo.",
    "Aullido de cacería": "Ondas naranjas del aullido y huellas de patas que aparecen en el suelo.",
    "Jauría": "Tres sabuesos de vóxeles salen corriendo desde detrás de unos arbustos.",
    "Cepo": "Trampa metálica escondida que se cierra con un \"¡CLAC!\" y chispas.",
    "Red": "Red de cuerda cuadriculada que cae desde arriba.",
    "Campo minado": "Seis cepos aparecen alrededor con una nubecita de tierra cada uno.",
    # Rottweiler
    "Doble hachazo": "Dos cortes rojos oscuros en V.",
    "Torbellino de hachas": "Remolino de hachas con chispas naranjas.",
    "Ejecutar": "Las hachas se ponen rojas brillantes y bajan juntas con destello rojo.",
    "Rabia": "Ojos rojos brillantes, vapor rojo saliendo de las orejas y aura roja.",
    "Salto furioso": "Salto con estela roja y cráter de cubitos al caer.",
    "Frenesí": "Aura roja que late como corazón y huellas rojas al caminar.",
    "Gruñido": "Ondas oscuras desde la boca y los enemigos se encogen un poco.",
    "Segundo aire": "Gran respiro: aire blanco que entra y destello verde.",
    "Imparable": "Armadura de cubos de hierro aparece sobre el cuerpo y pisadas que hacen temblar.",
    # Pastor alemán
    "Estocada": "Estela recta azul de la lanza con destello en la punta.",
    "Barrido": "Media luna azul en el suelo con polvo.",
    "Lanza del guardián": "La lanza brilla blanca, vuela en línea y vuelve girando a la mano.",
    "Cubrir aliado": "Escudo azul translúcido une al pastor con el aliado con una línea de luz.",
    "Muro de escudos": "Pared de escudos azules translúcidos al frente; las flechas rebotan.",
    "Bandera del bando": "Bandera roja con huella de perro que se clava con un destello y ondea.",
    "Silbato": "Silbato con notas musicales azules y estrellitas sobre el enemigo.",
    "Persecución": "Luces azul y roja intermitentes y líneas de velocidad.",
    "Orden de arresto": "Esposas de luz azul alrededor del enemigo y un círculo azul en el suelo.",
    # Husky siberiano
    "Piolet": "Golpe con chispas de hielo y trocitos de escarcha que saltan.",
    "Escalada": "Arco de salto con estela blanca y nieve que cae al aterrizar.",
    "Grieta de hielo": "Grieta celeste que avanza en el suelo y suelta pinchos de hielo.",
    "Aliento helado": "Cono de vapor celeste con copos cuadrados.",
    "Bola de nieve": "Bola blanca que crece al rodar y estalla en nieve.",
    "Tormenta del norte": "Copos que giran en círculo alrededor del husky y el suelo se vuelve blanco.",
    "Carrera": "Líneas de velocidad y huellas en la nieve detrás.",
    "Aullido de manada": "Luna fantasma celeste sobre la cabeza y ondas al aullar.",
    "Trineo": "Trineo de madera de vóxeles que aparece detrás y deja dos surcos en el suelo.",
}


# ----------------------------------------------------------------------------- mecánica (campos estructurados)
# Lo que hace cada activa en números, para el juego (juego3d/habilidades/) y para el servidor (daño en PvP).
# Distancias en bloques, tiempos en segundos, porcentajes enteros. Todo sale del texto de la habilidad.
#   forma:     circulo (alrededor del que lanza) | cono (adelante) | linea (adelante, ancho 1) | proyectil (al primero
#              en línea; con radio explota en área) | area (zona a `alcance` adelante) | objetivo (el enemigo más cercano
#              en `alcance`) | cadena (salta entre enemigos) | carga (corre y golpea al primero) | muro (fila
#              perpendicular a `alcance` adelante) | trampa (se deja en el suelo) | propio | aliado | invocar
#   pct: daño por golpe en % de "poder"   golpes / cada: varios golpes   duracion: lo que dura el área o la mejora
#   retraso: espera antes del primer golpe   perfora / rebotes: atraviesa o salta   critico: siempre crítico
#   estado: {tipo: frenado|congelado|aturdido|derribado|enredado|quemado|veneno|cegado|empujado|atraido, s, valor}
#   cura: % de vida máxima (al instante)   cura_s: % por segundo durante `duracion`   escudo: % de vida máxima
#   mana: % de maná máximo que devuelve   mejora: {velocidad_ataque|defensa|danio|velocidad|esquivar|critico|alcance|
#   bloqueo|objetivos_extra|primer_golpe|inderribable|invulnerable|sin_ko|veneno_golpes|...: valor}
#   mov: {tipo: adelante|atras|detras|salto, dist}   invoca: {tipo, n, pct, cada}   robo: % del daño que cura
#   aliados: también afecta a aliados   jefes: % extra contra jefes   quita_estados: limpia estados malos
#   estado2: segundo estado   ejecuta: % de vida bajo el cual hace el doble   trampas: cuántas pone alrededor
#   estados nuevos: debilitado (pega valor% menos), marcado (recibe valor% más daño)
MECANICA = {
    # Maine Coon
    "Tajo giratorio": {"forma": "circulo", "radio": 2.2, "pct": 140},
    "Embestida": {"forma": "carga", "alcance": 5, "pct": 120, "estado": {"tipo": "derribado", "s": 0.5}},
    "Corte del rey": {"forma": "cono", "alcance": 4, "angulo": 100, "pct": 350},
    "Grito de guerra": {"forma": "circulo", "radio": 5, "pct": 0, "estado": {"tipo": "provocado", "s": 4},
                        "duracion": 4, "mejora": {"defensa": 20}},
    "Muro de acero": {"forma": "propio", "duracion": 3, "mejora": {"bloqueo": 60}},
    "Fortaleza": {"forma": "propio", "duracion": 6, "cura_s": 3, "mejora": {"inderribable": 1}},
    "Rugido": {"forma": "propio", "duracion": 6, "mejora": {"velocidad_ataque": 25}},
    "Salto aplastante": {"forma": "circulo", "radio": 2.5, "pct": 160, "mov": {"tipo": "salto", "dist": 2}, "retraso": 0.5},
    "Furia del bosque": {"forma": "propio", "duracion": 10, "mejora": {"danio": 40, "objetivos_extra": 1}},
    # Esfinge
    "Bola de fuego": {"forma": "proyectil", "alcance": 8, "radio": 1.5, "pct": 150},
    "Muro de llamas": {"forma": "muro", "alcance": 3, "largo": 5, "pct": 40, "cada": 1, "duracion": 5},
    "Meteoro": {"forma": "area", "alcance": 6, "radio": 3, "pct": 400, "retraso": 1},
    "Lanza de hielo": {"forma": "linea", "alcance": 8, "pct": 120, "perfora": True,
                       "estado": {"tipo": "frenado", "s": 2, "valor": 30}},
    "Nova helada": {"forma": "circulo", "radio": 3, "pct": 0, "estado": {"tipo": "congelado", "s": 2}},
    "Ventisca": {"forma": "area", "alcance": 6, "radio": 3, "pct": 60, "cada": 1, "duracion": 6,
                 "estado": {"tipo": "frenado", "s": 1.2, "valor": 50}},
    "Chispa": {"forma": "cadena", "alcance": 7, "rebotes": 2, "pct": 90},
    "Teletransporte": {"forma": "propio", "mov": {"tipo": "adelante", "dist": 6}, "duracion": 0.4, "mejora": {"invulnerable": 1}},
    "Tormenta eléctrica": {"forma": "circulo", "radio": 6, "pct": 120, "golpes": 8, "cada": 0.25, "reparte": True},
    # Mau egipcio
    "Disparo cargado": {"forma": "proyectil", "alcance": 10, "pct": 220, "retraso": 1},
    "Flecha perforante": {"forma": "linea", "alcance": 10, "pct": 140, "perfora": True},
    "Ojo del halcón": {"forma": "propio", "duracion": 8, "mejora": {"critico": 100, "alcance": 4}},
    "Flecha múltiple": {"forma": "cono", "alcance": 8, "angulo": 60, "pct": 70, "flechas": 5},
    "Salto atrás": {"forma": "proyectil", "alcance": 8, "pct": 100, "mov": {"tipo": "atras", "dist": 4}},
    "Lluvia de flechas": {"forma": "area", "alcance": 7, "radio": 3, "pct": 80, "cada": 1, "duracion": 5},
    "Flecha de enredadera": {"forma": "proyectil", "alcance": 9, "pct": 100, "estado": {"tipo": "enredado", "s": 2}},
    "Trampa de espinas": {"forma": "trampa", "alcance": 2, "radio": 1, "pct": 150, "duracion": 30,
                          "estado": {"tipo": "enredado", "s": 3}},
    "Halcón compañero": {"forma": "invocar", "alcance": 8, "duracion": 15,
                         "invoca": {"tipo": "halcon", "n": 1, "pct": 60, "cada": 1}},
    # Angora
    "Luz curativa": {"forma": "aliado", "alcance": 6, "cura": 25},
    "Círculo de luz": {"forma": "circulo", "radio": 3, "duracion": 6, "cura_s": 5, "aliados": True},
    "Renacer": {"forma": "aliado", "alcance": 5, "revive": 50},
    "Escudo de luz": {"forma": "propio", "duracion": 6, "escudo": 20},
    "Purificar": {"forma": "aliado", "alcance": 6, "quita_estados": True},
    "Santuario": {"forma": "circulo", "radio": 4, "duracion": 5, "aliados": True, "mejora": {"sin_ko": 1}},
    "Rayo sagrado": {"forma": "linea", "alcance": 8, "pct": 130, "jefes": 30},
    "Martillo de luz": {"forma": "area", "alcance": 2, "radio": 2.5, "pct": 120, "retraso": 0.4,
                        "estado": {"tipo": "aturdido", "s": 1}},
    "Juicio": {"forma": "area", "alcance": 5, "radio": 3, "pct": 380, "retraso": 0.5, "cura": 15, "aliados": True},
    # Gato negro
    "Doble puñalada": {"forma": "objetivo", "alcance": 2, "pct": 90, "golpes": 2, "cada": 0.15},
    "Abanico de dagas": {"forma": "circulo", "radio": 4, "pct": 60},
    "Danza de cuchillas": {"forma": "circulo", "radio": 5, "pct": 50, "golpes": 10, "cada": 0.3, "reparte": True},
    "Paso sombrío": {"forma": "objetivo", "alcance": 6, "pct": 130, "mov": {"tipo": "detras", "dist": 1}},
    "Invisible": {"forma": "propio", "duracion": 5, "mejora": {"invisible": 1, "primer_golpe": 100}},
    "Mil sombras": {"forma": "invocar", "alcance": 6, "duracion": 8, "invoca": {"tipo": "sombra", "n": 3, "pct": 40, "cada": 1}},
    "Dagas envenenadas": {"forma": "propio", "duracion": 8, "mejora": {"veneno_golpes": 40},
                          "estado": {"tipo": "veneno", "s": 4, "valor": 40}},
    "Bomba de humo": {"forma": "circulo", "radio": 3, "pct": 0, "duracion": 4, "cada": 1,
                      "estado": {"tipo": "cegado", "s": 1.2, "valor": 50}},
    "Golpe de suerte": {"forma": "objetivo", "alcance": 2, "pct": 300, "critico": True, "robo": 10},
    # Siamés
    "Ráfaga de puños": {"forma": "objetivo", "alcance": 2, "pct": 40, "golpes": 5, "cada": 0.1},
    "Patada voladora": {"forma": "circulo", "radio": 1.6, "pct": 140, "mov": {"tipo": "salto", "dist": 4},
                        "retraso": 0.45, "estado": {"tipo": "empujado", "s": 0.3, "valor": 2}},
    "Puño del dragón": {"forma": "linea", "alcance": 10, "pct": 400, "perfora": True},
    "Torbellino": {"forma": "circulo", "radio": 3, "pct": 50, "golpes": 4, "cada": 0.5, "duracion": 2,
                   "estado": {"tipo": "atraido", "s": 0.4, "valor": 1}},
    "Paso del viento": {"forma": "propio", "mov": {"tipo": "adelante", "dist": 6}, "duracion": 0.5, "mejora": {"invulnerable": 1}},
    "Tornado": {"forma": "linea", "alcance": 10, "pct": 250, "perfora": True, "ancho": 2,
                "estado": {"tipo": "derribado", "s": 1}},
    "Meditación": {"forma": "propio", "duracion": 2, "cura": 30, "mana": 30, "canaliza": True},
    "Palma interior": {"forma": "objetivo", "alcance": 2, "pct": 150, "ignora_defensa": True},
    "Mil palmas": {"forma": "area", "alcance": 5, "radio": 3, "pct": 80, "golpes": 6, "cada": 0.25},
    # Gato rubio
    "Garrotazo": {"forma": "objetivo", "alcance": 2, "pct": 170, "estado": {"tipo": "aturdido", "s": 0.5}},
    "Golpe de pandilla": {"forma": "objetivo", "alcance": 2, "pct": 80, "golpes": 3, "cada": 0.3,
                          "estado_ultimo": {"tipo": "derribado", "s": 1}},
    "Remolino callejero": {"forma": "circulo", "radio": 2.5, "pct": 60, "golpes": 8, "cada": 0.5, "duracion": 4},
    "Arena a los ojos": {"forma": "objetivo", "alcance": 3, "pct": 0, "estado": {"tipo": "cegado", "s": 3, "valor": 100}},
    "Lata de sardinas": {"forma": "cadena", "alcance": 7, "rebotes": 2, "pct": 90},
    "Pandilla": {"forma": "invocar", "alcance": 6, "duracion": 12, "invoca": {"tipo": "gato_callejero", "n": 2, "pct": 40, "cada": 1}},
    "Esquive": {"forma": "propio", "mov": {"tipo": "adelante", "dist": 3}, "duracion": 3, "mejora": {"esquivar_proximo": 1}},
    "Bocadillo": {"forma": "propio", "duracion": 3, "cura_s": 10},
    "Gato con suerte": {"forma": "propio", "duracion": 10, "mejora": {"velocidad": 30, "esquivar": 30, "botin": 1}},
    # Mastín tibetano
    "Golpe de escudo": {"forma": "objetivo", "alcance": 2, "pct": 120, "estado": {"tipo": "aturdido", "s": 1}},
    "Provocar": {"forma": "circulo", "radio": 5, "pct": 0, "estado": {"tipo": "provocado", "s": 5}},
    "Bastión": {"forma": "propio", "duracion": 8, "mejora": {"bloqueo": 50}},
    "Mazazo": {"forma": "objetivo", "alcance": 2, "pct": 180},
    "Temblor": {"forma": "circulo", "radio": 3, "pct": 110, "retraso": 0.25, "estado": {"tipo": "frenado", "s": 3, "valor": 40}},
    "Avalancha": {"forma": "carga", "alcance": 6, "pct": 300, "arrastra": True, "estado": {"tipo": "empujado", "s": 0.4, "valor": 2}},
    "Pelaje de nieve": {"forma": "propio", "duracion": 6, "escudo": 25},
    "Aullido helado": {"forma": "cono", "alcance": 4, "angulo": 90, "pct": 0, "estado": {"tipo": "debilitado", "s": 5, "valor": 20}},
    "Guardián del Himalaya": {"forma": "propio", "duracion": 6, "mejora": {"sin_ko": 1}},
    # Golden retriever
    "Tótem de vida": {"forma": "area", "alcance": 1.5, "radio": 4, "duracion": 8, "cura_s": 4, "aliados": True},
    "Toque sanador": {"forma": "aliado", "alcance": 6, "cura": 25},
    "Gran espíritu": {"forma": "aliado", "alcance": 6, "revive": 30, "todos": True},
    "Espíritu del río": {"forma": "proyectil", "alcance": 7, "pct": 130, "estado": {"tipo": "empujado", "s": 0.4, "valor": 2}},
    "Lluvia sanadora": {"forma": "area", "alcance": 4, "radio": 3, "duracion": 5, "cada": 1, "pct": 0, "cura_s": 3,
                        "aliados": True, "estado": {"tipo": "frenado", "s": 1.2, "valor": 20}},
    "Tormenta del espíritu": {"forma": "area", "alcance": 5, "radio": 3, "pct": 350, "retraso": 0.6, "cura": 10, "aliados": True},
    "Raíces atrapantes": {"forma": "area", "alcance": 5, "radio": 2.5, "pct": 80, "retraso": 0.3, "estado": {"tipo": "enredado", "s": 2}},
    "Piel de roble": {"forma": "propio", "duracion": 6, "mejora": {"defensa": 30}},
    "Bosque vivo": {"forma": "area", "alcance": 4, "radio": 3, "pct": 100, "cada": 1, "duracion": 6, "retraso": 0.6},
    # Labrador (Brujo)
    "Orbe sombrío": {"forma": "proyectil", "alcance": 8, "radio": 1.5, "pct": 150},
    "Garras del abismo": {"forma": "linea", "alcance": 5, "ancho": 1.2, "pct": 180, "perfora": True, "retraso": 0.35,
                          "estado": {"tipo": "petrificado", "s": 1}},
    "Eclipse": {"forma": "area", "alcance": 6, "radio": 4, "pct": 70, "cada": 1, "duracion": 6, "retraso": 0.4,
                "estado": {"tipo": "eclipsado", "s": 1.3}},
    "Maldición de pulgas": {"forma": "objetivo", "alcance": 7, "pct": 0, "estado": {"tipo": "maldito", "s": 6, "valor": 40},
                            "estado2": {"tipo": "pulgas", "s": 6, "valor": 20}},
    "Mirada de piedra": {"forma": "objetivo", "alcance": 8, "pct": 0, "retraso": 0.25, "estado": {"tipo": "petrificado", "s": 2}},
    "Maldición ancestral": {"forma": "area", "alcance": 6, "radio": 3.5, "pct": 0, "retraso": 0.5,
                            "estado": {"tipo": "maldito", "s": 8, "valor": 300}, "estado2": {"tipo": "marcado", "s": 8, "valor": 30}},
    "Hueso fantasma": {"forma": "cadena", "alcance": 6, "rebotes": 2, "pct": 90},
    "Sello de piedra": {"forma": "circulo", "radio": 3, "pct": 80, "estado": {"tipo": "petrificado", "s": 1.5}, "revela": True},
    "Manada espectral": {"forma": "invocar", "alcance": 8, "duracion": 12,
                         "invoca": {"tipo": "lobo", "n": 4, "pct": 40, "cada": 1, "aterroriza": 1}},
    # Beagle
    "Virote certero": {"forma": "proyectil", "alcance": 9, "pct": 150},
    "Ráfaga": {"forma": "objetivo", "alcance": 9, "pct": 60, "golpes": 4, "cada": 0.15, "retraso": 0.15},
    "Disparo de cacería": {"forma": "linea", "alcance": 12, "pct": 400, "perfora": True, "retraso": 0.3},
    "Marcar presa": {"forma": "objetivo", "alcance": 9, "pct": 0, "estado": {"tipo": "marcado", "s": 8, "valor": 10}},
    "Aullido de cacería": {"forma": "circulo", "radio": 5, "duracion": 6, "aliados": True, "mejora": {"velocidad": 20}},
    "Jauría": {"forma": "invocar", "alcance": 8, "duracion": 12, "invoca": {"tipo": "sabueso", "n": 3, "pct": 40, "cada": 1}},
    "Cepo": {"forma": "trampa", "alcance": 2, "radio": 1, "pct": 120, "duracion": 30, "estado": {"tipo": "enredado", "s": 3}},
    "Red": {"forma": "area", "alcance": 5, "radio": 2.5, "pct": 0, "retraso": 0.5, "estado": {"tipo": "frenado", "s": 3, "valor": 60}},
    "Campo minado": {"forma": "trampa", "alcance": 0, "radio": 1, "pct": 120, "duracion": 30, "trampas": 6,
                     "estado": {"tipo": "enredado", "s": 3}},
    # Rottweiler
    "Doble hachazo": {"forma": "objetivo", "alcance": 2, "pct": 100, "golpes": 2, "cada": 0.2},
    "Torbellino de hachas": {"forma": "circulo", "radio": 2.3, "pct": 70, "golpes": 3, "cada": 0.25},
    "Ejecutar": {"forma": "objetivo", "alcance": 2, "pct": 300, "ejecuta": 30, "retraso": 0.25},
    "Rabia": {"forma": "propio", "duracion": 8, "mejora": {"danio": 30, "defensa": -20}},
    "Salto furioso": {"forma": "objetivo", "alcance": 5, "pct": 150, "mov": {"tipo": "al_objetivo", "dist": 5}, "retraso": 0.45,
                      "estado": {"tipo": "derribado", "s": 1}},
    "Frenesí": {"forma": "propio", "duracion": 10, "mejora": {"velocidad_ataque": 50, "cura_golpe": 3}},
    "Gruñido": {"forma": "circulo", "radio": 4, "pct": 0, "estado": {"tipo": "debilitado", "s": 5, "valor": 20}},
    "Segundo aire": {"forma": "propio", "cura": 25},
    "Imparable": {"forma": "propio", "duracion": 6, "mejora": {"defensa": 30, "inderribable": 1, "inmune": 1}},
    # Pastor alemán
    "Estocada": {"forma": "linea", "alcance": 3, "pct": 140, "perfora": True},
    "Barrido": {"forma": "cono", "alcance": 2.5, "angulo": 180, "pct": 120, "estado": {"tipo": "empujado", "s": 0.3, "valor": 2}},
    "Lanza del guardián": {"forma": "linea", "alcance": 10, "pct": 350, "perfora": True, "retraso": 0.2},
    "Cubrir aliado": {"forma": "aliado", "alcance": 6, "duracion": 5, "cubre": 50, "mov": {"tipo": "al_aliado", "dist": 6}},
    "Muro de escudos": {"forma": "propio", "duracion": 4, "mejora": {"bloqueo": 50}},
    "Bandera del bando": {"forma": "area", "alcance": 1.5, "radio": 4, "duracion": 10, "aliados": True,
                          "mejora": {"defensa": 20, "danio": 20}},
    "Silbato": {"forma": "objetivo", "alcance": 3, "pct": 0, "estado": {"tipo": "aturdido", "s": 1.5}},
    "Persecución": {"forma": "carga", "alcance": 6, "pct": 110, "estado": {"tipo": "frenado", "s": 3, "valor": 40}},
    "Orden de arresto": {"forma": "objetivo", "alcance": 6, "pct": 0, "estado": {"tipo": "enredado", "s": 3},
                         "estado2": {"tipo": "marcado", "s": 3, "valor": 25}},
    # Husky siberiano
    "Piolet": {"forma": "objetivo", "alcance": 2, "pct": 150},
    "Escalada": {"forma": "propio", "mov": {"tipo": "salto", "dist": 3}, "duracion": 0.6},
    "Grieta de hielo": {"forma": "linea", "alcance": 8, "pct": 300, "perfora": True, "retraso": 0.4,
                        "estado": {"tipo": "congelado", "s": 2}},
    "Aliento helado": {"forma": "cono", "alcance": 3.5, "angulo": 70, "pct": 110, "estado": {"tipo": "frenado", "s": 2, "valor": 30}},
    "Bola de nieve": {"forma": "proyectil", "alcance": 8, "pct": 150, "radio": 1.2},
    "Tormenta del norte": {"forma": "circulo", "radio": 3.5, "pct": 70, "cada": 1, "duracion": 6,
                           "estado": {"tipo": "frenado", "s": 1.2, "valor": 50}},
    "Carrera": {"forma": "propio", "duracion": 4, "mejora": {"velocidad": 50}},
    "Aullido de manada": {"forma": "circulo", "radio": 5, "duracion": 6, "aliados": True, "mejora": {"danio": 15}},
    "Trineo": {"forma": "circulo", "radio": 1.4, "pct": 200, "golpes": 10, "cada": 0.5, "duracion": 5,
               "mejora": {"velocidad": 40}},
}

PASIVAS_EFECTO = "Las pasivas no tienen animación propia: cuando se activan, su icono hexagonal brilla un instante sobre la cabeza."


def _con_efectos():
    for (_b, _r, _n, _c, _p, ramas) in RAZAS:
        for r in ramas:
            for h in r["habilidades"]:
                if h["tipo"] == "activa":
                    assert h["nombre"] in EFECTOS, h["nombre"]
                    h["efecto"] = EFECTOS[h["nombre"]]
                    if h["nombre"] in MECANICA:
                        h["mecanica"] = MECANICA[h["nombre"]]


_con_efectos()


if __name__ == "__main__":
    main()
