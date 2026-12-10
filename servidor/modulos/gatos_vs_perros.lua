--[[
Gatos vs Perros — lógica del servidor (Nakama, runtime Lua). Fase 2: online.

- Personaje guardado en el servidor (colección "personajes", clave "actual", solo el servidor escribe):
  { bando, raza, nivel, x, y, z, progreso }   (x/y/z = última posición; nil hasta que entra al mundo)
  progreso = {nivel, exp, puntos_stat, puntos_habilidad, stats{}, rangos{}, activas[4], pasivas[2]}
  (mismo formato que Progresion.a_diccionario() del cliente; reglas en juego3d/progresion/progresion.gd).
- RPC "personaje_obtener"  -> el personaje guardado o {} si no tiene.
- RPC "personaje_crear"    {bando, raza} -> lo valida (la raza debe ser de su bando) y lo guarda (nivel 1).
- RPC "mundo_unirse"       -> id de la partida del mundo (una sola, autoritativa; se crea si no existe).
- Partida del mundo (este mismo módulo es su manejador, etiqueta "mundo", 10 ticks/s):
    cliente -> servidor  OP_MOVER   {x, y, z, a, m, g, gd, gx, gz}  posición, ángulo, si camina, ataques hechos,
                                    lo que dura su animación y adonde fue el último (los demás ven el proyectil)
                         OP_ATACAR  {objetivo}           id del jugador golpeado
                         OP_PROGRESO {progreso}          al subir de nivel, al gastar puntos y al salir
                         OP_HABILIDAD {id, x, z, dx, dz, px, pz}   lanzó una activa (los demás la ven)
                         OP_HABILIDAD_GOLPE {id, objetivo}        esa activa le pegó a un jugador del otro bando
                         OP_HABILIDAD_APOYO {id, objetivo}        esa activa curó, protegió o revivió a un aliado
    servidor -> todos    OP_ESTADO  [{id, nombre, bando, raza, x, y, z, a, m, vida, ko, eq, g, gd}]  cada tick
                         (g sube con cada ataque básico: los demás animan el golpe)
                         (eq = {slot: rareza} de lo que lleva puesto, para que los demás vean su equipo)
                         OP_GOLPE   {atacante, objetivo, danio, vida}
                         OP_KO      {atacante, objetivo}
                         OP_REAPARECER {objetivo, x, y, z} en la base de su bando (gatos: Bosque de los Bigotes,
                                                          perros: Prados del Hueso; "aparicion" de indice.json)
    servidor -> uno      OP_PROGRESO_SERVIDOR {progreso, motivo}  si rechazó lo que mandó: vuelve a lo válido
                         OP_EXP     {cantidad, nivel, exp}  experiencia ganada por un KO en PvP
    servidor -> otros    OP_HABILIDAD_VISTA {lanzador, id, x, z, dx, dz, px, pz}  para dibujar el efecto
    servidor -> todos    OP_REVIVIR {objetivo}            un aliado lo levantó del KO (sin volver a la base)
  Habilidades en PvP: el servidor revisa que esté desbloqueada y equipada, su enfriamiento, el alcance y cuántos
  golpes puede dar; calcula el daño (% x poder x rango, crítico como el ataque) y aplica curas, escudos y revivir.
  PvP solo entre bandos distintos, con alcance y enfriamiento revisados en el servidor.
  Progreso: el servidor manda en nivel y experiencia (la del PvP la da él: 40 x nivel del derrotado). Del cliente
  solo acepta la experiencia del muñeco de práctica (hasta nivel 3) y el gasto de puntos, que valida: nivel 1..15,
  puntos que cuadren con el nivel, habilidades de su raza con su nivel y la anterior de la rama, slots válidos.
  Experiencia de monstruos (los monstruos aún son del cliente): OP_EXP_MONSTRUO {monstruo} por cada derrota; el
  servidor usa la exp de monstruos.json, revisa que el monstruo sea de la zona donde está el jugador y que no pase
  de MAX_DERROTAS_MINUTO por minuto, y la suma él mismo.
  Equipo e inventario van dentro del progreso: objetos que existan, de su raza y nivel (equipo), máx 40 (inventario).
  Bolsa (materiales, usables y cartas de forja.json, apilados {id: cantidad}): que existan y de 1 a pila_max.
  Piezas con cartas ("id|carta_a|carta_b"): cartas que existan, que vayan en ese slot, que quepan en las ranuras.
  Los datos salen de juego/datos/ (habilidades, equipo, monstruos, mundo/indice): docker-compose monta la carpeta
  junto a este módulo como datos/.
  Al KO, a los 3 s reaparece con la vida llena. Las posiciones se guardan al salir y cada 10 s.

- Battleground (como en Ragnarok Online; reglas en juego/datos/battleground.json, herramientas/battleground.py):
  gatos contra perros en 4 modos (bandera, puntos, muerte, cristal), mínimo 3 por equipo, solo jugadores reales.
    cliente -> mundo  OP_BG_COLA {modo}   entra a la cola de ese modo ("" = sale)
                      OP_BG_COMPRAR {id}  compra en la tienda con monedas de batalla (equipo de batalla o consumible)
    cliente -> ambas  OP_USAR {id}        usa una poción de la bolsa: también cura la vida del PvP
    mundo -> uno      OP_BG_COLA_ESTADO {modo, gatos, perros, min}   cada 1 s mientras está en cola
                      OP_BG_LISTO {match_id, modo}   hay equipos: el cliente sale del mundo y entra a esa partida
                      OP_BG_MONEDAS {monedas}
  La partida de Battleground es este mismo manejador con params {bg = modo, gatos = {ids}, perros = {ids}}
  (etiqueta "bg_<modo>"): solo entran los de la lista, aparecen en la base de su bando en la arena, 10 s sin daño,
  luego el modo; a los 10 min gana quien va arriba. Al terminar, monedas de batalla a los que están (gana / empate /
  pierde) y la partida se cierra a los 15 s. La posición del mundo no se toca (se guarda la de antes de entrar).
    servidor -> uno   OP_BG_INICIO {modo, bando, x, y, z}
    servidor -> todos OP_BG_ESTADO {modo, prep, queda, puntos, banderas, altares, cristales, vida_cristal}  2 veces/s
                      OP_BG_AVISO {texto}   (tomó la bandera, capturó, tomó un altar...)
                      OP_BG_FIN {ganador, puntos, monedas = {id: total}, ganadas = {id: n}}
    cliente -> bg     OP_BG_CRISTAL {bando}  su ataque básico le pegó al cristal de ese bando
  Equipo de batalla: bonos normales y "pvp" {danio, reduccion} que solo cuentan entre jugadores (en danar()).

- Oro y mercado (juego/datos/mercado.json, herramientas/mercado.py). El oro (oro del personaje) lo da el servidor al
  validar cada derrota de monstruo (OP_EXP_MONSTRUO). Mercado entre jugadores, uno solo para todos, en la partida
  del mundo; las publicaciones se guardan (colección "mercado", del sistema) y se cargan al crear la partida.
    cliente -> mundo  OP_MERCADO_VER {}                       pide la lista
                      OP_MERCADO_PUBLICAR {de, cosa, n, precio}  de "inventario" (pieza, con sus cartas) o "bolsa"
                      OP_MERCADO_COMPRAR {id} / OP_MERCADO_RETIRAR {id}
    mundo -> uno      OP_MERCADO_LISTA {lista, oro}   OP_ORO {oro, ganado}   OP_MERCADO_AVISO {texto}
  Al vendedor le llega el precio menos la comisión: si está en el mundo, al tiro; si no, queda pendiente
  (colección "mercado_pendiente") y lo cobra al volver a entrar.

- Chat y grupos. OP_CHAT {canal, texto} -> OP_CHAT_MSG {canal, id, nombre, bando, texto} a quien corresponda:
    global y comercio: todos los de la partida · local: a menos de CHAT_LOCAL bloques · party: su party (en el
    Battleground: su equipo) · gremio: los de su gremio en la partida · sistema: avisos (solo a uno).
  Máx CHAT_LARGO letras y un mensaje por CHAT_ESPERA ticks por jugador.
  OP_SOCIAL_ACCION {que, nombre} (en el mundo): party_invitar / party_aceptar / party_salir (máx PARTY_MAX, mismo
  bando, en memoria de la partida del mundo) y gremio_crear / gremio_invitar / gremio_aceptar / gremio_salir (mismo
  bando, se guardan: colección "gremios" del sistema y "gremio" del personaje).
  servidor -> uno: OP_SOCIAL {party = {lider, miembros}, gremio = {nombre, lider, miembros}}
                   OP_INVITACION {tipo = "party"|"gremio", de, nombre}

- Panel de administrador (servidor/panel/, página web en el puerto 8080 del VPS). Sus RPC admin_* solo responden
  llamadas con la clave http del servidor (?http_key=CLAVE_HTTP de servidor/.env): un jugador nunca la tiene (sus
  llamadas siempre traen user_id). Si el jugador está conectado, los cambios se le aplican en vivo por
  match_signal (la partida del mundo o la de su batalla) y le llegan con OP_PROGRESO_SERVIDOR motivo "admin".
    admin_yo · admin_cuentas {texto, pagina} · admin_cuenta {id} · admin_guardar {id, personaje}
    admin_banear {id, si} · admin_echar {id} · admin_borrar_personaje {id} · admin_catalogo
    admin_mercado · admin_mercado_quitar {id}   (lo publicado vuelve al vendedor)

- borrar_mi_cuenta {confirmar = "BORRAR"} (lo pide Google Play): el jugador borra su cuenta desde el juego. Sale
  del gremio, sus publicaciones del mercado se quitan, se le echa de las partidas y se borra la cuenta (con todo).
]]

local nk = require("nakama")

local COLECCION = "personajes"
local CLAVE = "actual"

local RAZAS = {
  gatos = { gato_maine_coon = true, gato_esfinge = true, gato_mau_egipcio = true, gato_angora = true,
            gato_gato_negro = true, gato_siames = true, gato_gato_rubio = true },
  perros = { perro_mastin_tibetano = true, perro_golden_retriever = true, perro_labrador = true, perro_beagle = true,
             perro_rottweiler = true, perro_pastor_aleman = true, perro_husky_siberiano = true },
}

local OP_MOVER, OP_ATACAR, OP_PROGRESO = 1, 2, 3
local OP_ESTADO, OP_GOLPE, OP_KO, OP_REAPARECER = 10, 11, 12, 13
local OP_PROGRESO_SERVIDOR, OP_EXP = 14, 15
local OP_HABILIDAD, OP_HABILIDAD_GOLPE, OP_HABILIDAD_APOYO = 4, 5, 6
local OP_HABILIDAD_VISTA, OP_REVIVIR = 16, 17
local OP_EXP_MONSTRUO = 7
local OP_BG_COLA, OP_BG_COMPRAR, OP_USAR, OP_BG_CRISTAL = 20, 21, 22, 23
local OP_MERCADO_VER, OP_MERCADO_PUBLICAR, OP_MERCADO_COMPRAR, OP_MERCADO_RETIRAR = 24, 25, 26, 27
local OP_MERCADO_LISTA, OP_ORO, OP_MERCADO_AVISO = 37, 38, 39
local OP_CHAT, OP_SOCIAL_ACCION, OP_CHAT_MSG, OP_SOCIAL, OP_INVITACION = 40, 41, 42, 43, 44
local CHAT_LARGO, CHAT_ESPERA, CHAT_LOCAL = 140, 8, 30          -- letras, ticks (0,8 s), bloques
local PARTY_MAX, GREMIO_MAX = 6, 50
local OP_BG_COLA_ESTADO, OP_BG_LISTO, OP_BG_INICIO, OP_BG_ESTADO, OP_BG_FIN, OP_BG_MONEDAS, OP_BG_AVISO =
  30, 31, 32, 33, 34, 35, 36
local MAX_DERROTAS_MINUTO = 25

local TICKS = 10
local VIDA_MAX = 2000
local DANIO_MIN, DANIO_MAX = 60, 80          -- igual que el ataque contra el muñeco
local ALCANCE = 2.2                          -- cuerpo a cuerpo: 1.6 del cliente + margen por la latencia
-- alcance del ataque básico según el arma de la raza (juego3d/combate/ataque_basico.gd) + margen:
-- a distancia el daño llega cuando llega el proyectil, así que el margen es mayor
local ALCANCE_RAZA = {
  mau_egipcio = 16.5,                           -- arco 9 + Ojo de cazador 2 + Ojo del halcón 4
  beagle = 10.5,                                -- ballesta: 9
  esfinge = 9.5, angora = 9.5,                  -- bastón: 8
  golden_retriever = 8.5, labrador = 8.5,       -- tótem, báculo (brujo): 7
  pastor_aleman = 3.2,                          -- lanza: 2.6
}
-- dos armas (dagas, puños, hachas): 2 golpes por ataque al mismo ritmo, cada uno con el 60% del daño
local DOS_ARMAS = { gato_negro = true, siames = true, rottweiler = true }
-- ritmo del ataque básico: enfriamiento_golpe() según la agilidad
local TICKS_KO = 3 * TICKS
local TICKS_GUARDAR = 10 * TICKS

-- progresión (mismas reglas que juego3d/progresion/progresion.gd)
local NIVEL_MAX = 80
local RANGO_MAX = 5
local INVENTARIO_MAX = 40
local NIVEL_MAX_MUNECO = 3                   -- hasta aquí el cliente puede subir con el muñeco de práctica
local EXP_POR_NIVEL_KO = 40                  -- experiencia por KO en PvP = 40 x nivel del derrotado
local STATS = { "vida", "fuerza", "habilidad", "defensa", "resistencia", "agilidad", "critico" }   -- sin "velocidad": la da la agilidad

-- habilidades por raza: HABILIDADES["maine_coon"] = { [id] = {tipo, nivel, previa} }
local HABILIDADES = {}
do
  local ok, txt = pcall(nk.file_read, "datos/habilidades.json")
  if ok and txt then
    local datos = nk.json_decode(txt)
    for _, r in ipairs(datos.razas or {}) do
      local lista = {}
      for _, rama in ipairs(r.ramas or {}) do
        local previa = nil
        for _, h in ipairs(rama.habilidades or {}) do
          lista[h.id] = { tipo = h.tipo, nivel = h.nivel, previa = previa, mec = h.mecanica,
                          enfriamiento = h.enfriamiento or 1 }
          previa = h.id
        end
      end
      HABILIDADES[r.id] = lista
    end
  else
    nk.logger_error("no se pudo leer habilidades.json: el progreso no se podrá validar")
  end
end

local function leer_json(ruta)
  local ok, txt = pcall(nk.file_read, ruta)
  if ok and txt then
    return nk.json_decode(txt)
  end
  nk.logger_error("no se pudo leer " .. ruta)
  return {}
end

-- equipo: OBJETOS[id] = {slot, nivel, razas = {raza = true}, bonos}
local OBJETOS = {}
for _, o in ipairs(leer_json("datos/equipo.json").objetos or {}) do
  local razas = {}
  for _, r in ipairs(o.razas or {}) do razas[r] = true end
  OBJETOS[o.id] = { slot = o.slot, nivel = o.nivel or 1, razas = razas, bonos = o.bonos or {}, rareza = o.rareza or "normal" }
end
-- forja (herramientas/forja.py): piezas forjadas (equipo como el de arriba) y COSAS de la bolsa (materiales y usables)
local FORJA = leer_json("datos/forja.json")
for _, o in ipairs(FORJA.piezas or {}) do
  local razas = {}
  for _, r in ipairs(o.razas or {}) do razas[r] = true end
  OBJETOS[o.id] = { slot = o.slot, nivel = o.nivel or 1, razas = razas, bonos = o.bonos or {}, rareza = o.rareza or "normal" }
end
local COSAS = {}
for _, c in ipairs(FORJA.materiales or {}) do COSAS[c.id] = true end
for _, c in ipairs(FORJA.usables or {}) do COSAS[c.id] = true end
local PILA_MAX = FORJA.pila_max or 999
-- cartas: CARTAS[id] = {pieza, jefe, efectos}; una pieza con cartas viaja como "id|carta_a|carta_b"
local CARTAS = {}
for _, c in ipairs(FORJA.cartas or {}) do
  COSAS[c.id] = true
  CARTAS[c.id] = { pieza = c.pieza, jefe = c.jefe, efectos = c.efectos or {} }
end
local RANURAS = FORJA.ranuras or {}
-- Battleground: equipo de batalla (como el de arriba, con "pvp"), consumibles y tienda
local BG = leer_json("datos/battleground.json")
local USABLES = {}                           -- id -> {efecto, valor, espera}
for _, c in ipairs(FORJA.usables or {}) do USABLES[c.id] = c end
local TIENDA = {}                            -- id -> precio
for _, o in ipairs(BG.piezas or {}) do
  local razas = {}
  for _, r in ipairs(o.razas or {}) do razas[r] = true end
  OBJETOS[o.id] = { slot = o.slot, nivel = o.nivel or 1, razas = razas, bonos = o.bonos or {},
                    rareza = o.rareza or "normal", pvp = o.pvp }
  TIENDA[o.id] = o.precio
end
for _, c in ipairs(BG.usables or {}) do
  COSAS[c.id] = true
  USABLES[c.id] = c
  TIENDA[c.id] = c.precio
end
for _, v in ipairs(BG.vende or {}) do TIENDA[v.id] = v.precio end
local BG_MIN, BG_MAX = BG.min_equipo or 3, BG.max_equipo or 10
-- mercado: qué es cada cosa de la bolsa (para filtrar) y las reglas
local TIPO_COSA = {}
for _, c in ipairs(FORJA.materiales or {}) do TIPO_COSA[c.id] = "material" end
for _, c in ipairs(FORJA.usables or {}) do TIPO_COSA[c.id] = "usable" end
for _, c in ipairs(BG.usables or {}) do TIPO_COSA[c.id] = "usable" end
for _, c in ipairs(FORJA.cartas or {}) do TIPO_COSA[c.id] = "carta" end
local MERCADO = leer_json("datos/mercado.json")
local SISTEMA = "00000000-0000-0000-0000-000000000000"

-- "id|carta_a|carta_b" -> "id", {"carta_a", "carta_b"}
local function partir_pieza(pieza)
  local base, cartas = nil, {}
  for parte in string.gmatch(pieza, "[^|]+") do
    if base == nil then base = parte else table.insert(cartas, parte) end
  end
  return base or "", cartas
end

-- La pieza existe y sus cartas son válidas: devuelve el objeto, o nil.
local function pieza_valida(pieza)
  if type(pieza) ~= "string" then return nil end
  local base, cartas = partir_pieza(pieza)
  local o = OBJETOS[base]
  if not o or #cartas > (RANURAS[o.rareza] or 1) then return nil end
  local vistas = {}
  for _, id in ipairs(cartas) do
    local c = CARTAS[id]
    if not c or (c.pieza ~= "cualquiera" and c.pieza ~= o.slot) or (c.jefe and vistas[id]) then return nil end
    vistas[id] = true
  end
  return o, cartas
end

-- Cartas puestas en el equipo (las de jefe una sola vez): lista de efectos.
local function efectos_puestos(pr)
  local r, jefes = {}, {}
  for _, pieza in pairs(pr.equipo or {}) do
    local _, cartas = partir_pieza(pieza)
    for _, id in ipairs(cartas) do
      local c = CARTAS[id]
      if c and not (c.jefe and jefes[id]) then
        jefes[id] = true
        table.insert(r, c.efectos)
      end
    end
  end
  return r
end

-- monstruos y zonas: MONSTRUOS[id] = {zonas = {zona = true}, exp}; ZONAS = {{id, x0, z0, x1, z1}}; EXP_MAX_ZONA[zona]
-- (un monstruo puede vivir en varias zonas: los de la isla de los gatos también en la equivalente de los perros)
local MONSTRUOS, EXP_MAX_ZONA, ZONAS = {}, {}, {}
for _, m in ipairs(leer_json("datos/monstruos.json").monstruos or {}) do
  local zonas = {}
  for _, z in ipairs(m.zonas or { m.zona }) do
    zonas[z] = true
    EXP_MAX_ZONA[z] = math.max(EXP_MAX_ZONA[z] or 0, m.exp or 0)
  end
  MONSTRUOS[m.id] = { zonas = zonas, exp = m.exp or 0, nivel = m.nivel or 1, rango = m.rango or "normal" }
end
-- bases de cada bando (gatos: Bosque de los Bigotes; perros: Prados del Hueso, en su isla)
local INDICE = leer_json("datos/mundo/indice.json")
local BASES = {}
for bando, p in pairs(INDICE.aparicion or {}) do
  BASES[bando] = { x = p.x + 0.5, y = p.y or 0, z = p.z + 0.5 }
end
for _, z in ipairs(INDICE.zonas or {}) do
  local o = z.origen or { x = 0, z = 0 }
  table.insert(ZONAS, { id = z.id, bando = z.bando, x0 = o.x, z0 = o.z, x1 = o.x + (z.ancho or 0), z1 = o.z + (z.largo or 0) })
end

local function zona_en(x, z)
  for _, zn in ipairs(ZONAS) do
    if x >= zn.x0 and x < zn.x1 and z >= zn.z0 and z < zn.z1 then
      return zn
    end
  end
  return nil
end

local function zona_de(x, z)
  local zn = zona_en(x, z)
  return zn and zn.id or nil
end

-- Un perro guardado en la isla de los gatos (la base perruna vieja estaba en su Fortaleza) entra en su base nueva.
-- Lo mismo hace el cliente (juego3d/red/bases.gd fuera_de_casa).
local function fuera_de_casa(bando, x, z)
  if bando ~= "perros" or not x or not z then
    return false
  end
  local zn = zona_en(x, z)
  return zn ~= nil and zn.bando == "gatos"
end

local function raza_corta(raza)
  return (string.gsub(string.gsub(raza or "", "^gato_", ""), "^perro_", ""))
end

local function exp_para_nivel(n)
  if n >= NIVEL_MAX then
    return 0
  end
  return math.floor(100 * n ^ 1.6 / 10 + 0.5) * 10
end

local function progreso_nuevo()
  local st = {}
  for _, s in ipairs(STATS) do
    st[s] = 0
  end
  return { nivel = 1, exp = 0, puntos_stat = 0, puntos_habilidad = 1, stats = st, rangos = {},
           activas = { "", "", "", "" }, pasivas = { "", "" }, equipo = {}, inventario = {}, bolsa = {} }
end

local function entero(v, minimo, maximo)
  return type(v) == "number" and v == math.floor(v) and v >= minimo and v <= maximo
end

-- Devuelve el progreso limpio, o nil y el motivo. `base` es lo que el servidor sabe (manda en nivel y exp).
local function validar_progreso(pr, raza, base)
  if type(pr) ~= "table" then
    return nil, "progreso inválido"
  end
  local lista = HABILIDADES[raza_corta(raza)]
  if not lista then
    return nil, "raza sin habilidades"
  end
  local nivel, exp = base.nivel, base.exp
  local extra = 0                            -- niveles que el cliente aún no había contado (llegó un KO en camino)
  if entero(pr.nivel, 1, NIVEL_MAX) then
    if pr.nivel > base.nivel and pr.nivel <= NIVEL_MAX_MUNECO then
      nivel = pr.nivel                       -- subió con el muñeco de práctica
      exp = pr.exp
    elseif pr.nivel == base.nivel and nivel < NIVEL_MAX_MUNECO and entero(pr.exp, 0, 1e9) and pr.exp > exp then
      exp = pr.exp
    elseif pr.nivel < base.nivel then
      extra = base.nivel - pr.nivel
    elseif pr.nivel > base.nivel then
      return nil, "nivel no válido"
    end
  else
    return nil, "nivel fuera de 1..15"
  end
  if not entero(exp, 0, 1e9) then
    exp = 0
  end
  if nivel >= NIVEL_MAX then
    exp = 0
  elseif exp >= exp_para_nivel(nivel) then
    return nil, "experiencia no válida"
  end
  -- stats
  if not entero(pr.puntos_stat, 0, NIVEL_MAX) or type(pr.stats) ~= "table" then
    return nil, "stats inválidas"
  end
  local st, suma = {}, 0
  if type(pr.stats.velocidad) == "number" then   -- progreso viejo: la stat velocidad se quitó, sus puntos van a agilidad
    pr.stats.agilidad = (pr.stats.agilidad or 0) + pr.stats.velocidad
    pr.stats.velocidad = nil
  end
  for _, s in ipairs(STATS) do
    local v = pr.stats[s] or 0
    if not entero(v, 0, NIVEL_MAX) then
      return nil, "stat inválida: " .. s
    end
    st[s] = v
    suma = suma + v
  end
  local puntos_stat = pr.puntos_stat + extra
  if suma + puntos_stat ~= nivel - 1 then
    return nil, "los puntos de stat no cuadran con el nivel"
  end
  -- árbol
  if not entero(pr.puntos_habilidad, 0, NIVEL_MAX) then
    return nil, "puntos de habilidad inválidos"
  end
  local rangos, suma_h = {}, 0
  for id, r in pairs(type(pr.rangos) == "table" and pr.rangos or {}) do
    local h = lista[id]
    if not h then
      return nil, "habilidad que no es de la raza: " .. tostring(id)
    end
    if not entero(r, 1, RANGO_MAX) then
      return nil, "rango inválido: " .. id
    end
    if nivel < h.nivel then
      return nil, "habilidad de nivel " .. h.nivel .. ": " .. id
    end
    rangos[id] = r
    suma_h = suma_h + r
  end
  for id, _ in pairs(rangos) do
    local previa = lista[id].previa
    if previa and not rangos[previa] then
      return nil, "falta la anterior de la rama: " .. id
    end
  end
  local puntos_habilidad = pr.puntos_habilidad + extra
  if suma_h + puntos_habilidad ~= nivel then
    return nil, "los puntos de habilidad no cuadran con el nivel"
  end
  -- slots
  local function slots(t, n, tipo)
    local r, vistos = {}, {}
    for i = 1, n do
      local id = type(t) == "table" and t[i] or ""
      if type(id) ~= "string" then
        return nil
      end
      if id ~= "" then
        if not rangos[id] or lista[id].tipo ~= tipo or vistos[id] then
          return nil
        end
        vistos[id] = true
      end
      r[i] = id
    end
    return r
  end
  local activas = slots(pr.activas, 4, "activa")
  local pasivas = slots(pr.pasivas, 2, "pasiva")
  if not activas or not pasivas then
    return nil, "slots inválidos"
  end
  -- equipo {slot: id}: que exista, en su slot, de la raza y con nivel suficiente; inventario: que exista, máx 40
  local equipo, inventario = {}, {}
  local rc = raza_corta(raza)
  for slot, id in pairs(type(pr.equipo) == "table" and pr.equipo or {}) do
    local o = pieza_valida(id)
    if not o or o.slot ~= slot or not o.razas[rc] or o.nivel > nivel then
      return nil, "equipo no válido: " .. tostring(id)
    end
    equipo[slot] = id
  end
  for i, id in ipairs(type(pr.inventario) == "table" and pr.inventario or {}) do
    if not pieza_valida(id) then
      return nil, "objeto que no existe: " .. tostring(id)
    end
    if i > INVENTARIO_MAX then
      return nil, "inventario lleno"
    end
    table.insert(inventario, id)
  end
  -- bolsa {id: cantidad}: materiales y usables que existan, de 1 a PILA_MAX
  local bolsa = {}
  for id, n in pairs(type(pr.bolsa) == "table" and pr.bolsa or {}) do
    if not COSAS[id] or not entero(n, 0, PILA_MAX) then
      return nil, "bolsa no válida: " .. tostring(id)
    end
    if n > 0 then bolsa[id] = n end
  end
  return { nivel = nivel, exp = exp, puntos_stat = puntos_stat, puntos_habilidad = puntos_habilidad,
           stats = st, rangos = rangos, activas = activas, pasivas = pasivas, equipo = equipo, inventario = inventario,
           bolsa = bolsa }
end

-- Suma experiencia en el servidor (sube niveles y da los puntos). Devuelve los niveles subidos.
local function sumar_exp(pr, cantidad)
  if pr.nivel >= NIVEL_MAX or cantidad <= 0 then
    return 0
  end
  pr.exp = pr.exp + cantidad
  local subidos = 0
  while pr.nivel < NIVEL_MAX and pr.exp >= exp_para_nivel(pr.nivel) do
    pr.exp = pr.exp - exp_para_nivel(pr.nivel)
    pr.nivel = pr.nivel + 1
    pr.puntos_stat = pr.puntos_stat + 1
    pr.puntos_habilidad = pr.puntos_habilidad + 1
    subidos = subidos + 1
  end
  if pr.nivel >= NIVEL_MAX then
    pr.exp = 0
  end
  return subidos
end

-- El progreso guardado; si falta o no pasa la validación (personaje de antes), uno nuevo.
local function progreso_guardado(p)
  if type(p.progreso) == "table" and entero(p.progreso.nivel, 1, NIVEL_MAX) then
    local base = { nivel = p.progreso.nivel, exp = tonumber(p.progreso.exp) or 0 }
    local limpio = validar_progreso(p.progreso, p.raza, base)
    if limpio then
      return limpio
    end
  end
  return progreso_nuevo()
end

-- ------------------------------------------------------------------ personaje guardado

local function leer_personaje(user_id)
  local r = nk.storage_read({ { collection = COLECCION, key = CLAVE, user_id = user_id } })
  if r and r[1] then
    return r[1].value
  end
  return nil
end

local function guardar_personajes(lista)
  local escrituras = {}
  for _, p in ipairs(lista) do
    table.insert(escrituras, { collection = COLECCION, key = CLAVE, user_id = p.user_id, value = p.value,
                               permission_read = 1, permission_write = 0 })
  end
  if #escrituras > 0 then
    nk.storage_write(escrituras)
  end
end

local function rpc_personaje_obtener(context, _)
  local p = leer_personaje(context.user_id)
  if p then
    p.progreso = progreso_guardado(p)
    p.nivel = p.progreso.nivel
  end
  return nk.json_encode(p or {})
end

local function rpc_personaje_crear(context, payload)
  local datos = nk.json_decode(payload or "{}")
  local bando, raza = datos.bando, datos.raza
  if not RAZAS[bando] then
    error("bando inválido")
  end
  if not RAZAS[bando][raza] then
    error("la raza no es de ese bando")
  end
  if leer_personaje(context.user_id) then
    error("ya tiene personaje")
  end
  local p = { bando = bando, raza = raza, nivel = 1, progreso = progreso_nuevo() }
  guardar_personajes({ { user_id = context.user_id, value = p } })
  return nk.json_encode(p)
end

local function rpc_mundo_unirse(_, _)
  -- una sola partida del mundo: se recuerda en la caché local (el listado de partidas tarda en actualizarse)
  local id = nk.localcache_get("mundo_partida")
  if id and nk.match_get(id) then
    return nk.json_encode({ match_id = id })
  end
  local partidas = nk.match_list(1, true, "mundo", 0, 10000, "")
  if partidas and #partidas > 0 then
    id = partidas[1].match_id
  else
    id = nk.match_create("gatos_vs_perros", {})
  end
  nk.localcache_put("mundo_partida", id, 0)
  return nk.json_encode({ match_id = id })
end

nk.register_rpc(rpc_personaje_obtener, "personaje_obtener")
nk.register_rpc(rpc_personaje_crear, "personaje_crear")
nk.register_rpc(rpc_mundo_unirse, "mundo_unirse")

-- ------------------------------------------------------------------ habilidades en PvP

local valor_guardable                        -- se define con la partida (más abajo)

-- Valores del personaje (mismas fórmulas que Progresion.valores() del cliente): puntos + bonos del equipo.
local function stat(pr, s)
  local v = pr.stats[s] or 0
  for _, id in pairs(pr.equipo or {}) do
    local o = OBJETOS[(partir_pieza(id))]
    if o then v = v + (o.bonos[s] or 0) end
  end
  for _, e in ipairs(efectos_puestos(pr)) do         -- cartas con puntos de stat
    if type(e.stats) == "table" then v = v + (e.stats[s] or 0) end
  end
  return v
end

-- Suma de un % de las cartas puestas (poder, vel_ataque...).
local function pct_cartas(pr, clave)
  local v = 0
  for _, e in ipairs(efectos_puestos(pr)) do v = v + (tonumber(e[clave]) or 0) end
  return v
end

local function poder_de(pr)
  return math.floor((40 + 6 * stat(pr, "habilidad") + 2 * (pr.nivel - 1)) * (1 + pct_cartas(pr, "poder") / 100) + 0.5)
end

local function ataque_medio(pr)
  return 47.5 + 5 * stat(pr, "fuerza") + 2 * (pr.nivel - 1)
end

-- Ritmo mínimo del ataque básico: el cliente pega cada 1 s / velocidad_ataque (agilidad: +2% por punto, tope ×1,8);
-- se acepta hasta un 40% antes por latencia y por las habilidades que aceleran el ataque.
local function enfriamiento_golpe(pr)
  local va = math.min(1.8, (1 + 0.02 * stat(pr, "agilidad")) * (1 + pct_cartas(pr, "vel_ataque") / 100))
  return math.max(3, math.floor(TICKS / va * 0.6))
end

local function prob_critico(pr)
  return math.min(0.6, 0.05 + 0.02 * stat(pr, "critico"))
end

-- Experiencia por derrotar un monstruo (del cliente): de su zona y a un ritmo razonable.
-- Oro de una derrota (mercado.json): a veces muy poco (normales), siempre un poco más (minijefes y jefes).
local function oro_de(m)
  local r = (MERCADO.oro or {})[m.rango] or (MERCADO.oro or {}).normal
  if not r or math.random() >= (r.prob or 0) then return 0 end
  local n = math.floor((r.base or 1) + m.nivel * (r.por_nivel or 0))
  return math.random(math.max(1, math.ceil(n / 2)), math.max(1, n))
end

local function exp_monstruo(state, yo, datos, dispatcher)
  local m = MONSTRUOS[datos.monstruo]
  if not m or not yo.x then
    return
  end
  local zona = zona_de(yo.x, yo.z)
  if zona and not m.zonas[zona] then
    nk.logger_info("exp rechazada: " .. tostring(datos.monstruo) .. " no es de la zona " .. zona)
    return
  end
  yo.derrotas = yo.derrotas or {}
  local recientes = {}
  for _, t in ipairs(yo.derrotas) do
    if t > state.tick - 60 * TICKS then table.insert(recientes, t) end
  end
  if #recientes >= MAX_DERROTAS_MINUTO then
    yo.derrotas = recientes
    nk.logger_info("exp rechazada: demasiadas derrotas por minuto")
    return
  end
  table.insert(recientes, state.tick)
  yo.derrotas = recientes
  local extra = 0                                   -- cartas de experiencia (Ardilla bellotera)
  for _, e in ipairs(efectos_puestos(yo.progreso)) do extra = extra + (tonumber(e.exp) or 0) end
  sumar_exp(yo.progreso, math.floor(m.exp * (1 + extra / 100) + 0.5))
  local oro = oro_de(m)
  if oro > 0 and dispatcher then
    yo.oro = (yo.oro or 0) + oro
    dispatcher.broadcast_message(OP_ORO, nk.json_encode({ oro = yo.oro, ganado = oro }), { yo.presencia })
  end
end

local function mejora_rango(pr, id)
  return 1 + 0.15 * math.max(0, (pr.rangos[id] or 1) - 1)
end

-- Cuántos golpes puede dar un lanzamiento como máximo (contra jugadores) y por cuánto tiempo (ticks).
local function limites(mec)
  local golpes = mec.golpes or 1
  if mec.duracion and mec.cada and not mec.golpes then
    golpes = math.floor(mec.duracion / mec.cada + 0.5)
  end
  if mec.rebotes then
    golpes = mec.rebotes + 1
  end
  if mec.invoca then
    golpes = math.floor((mec.duracion or 10) / (mec.invoca.cada or 1)) * (mec.invoca.n or 1)
  end
  local objetivos = (mec.forma == "circulo" or mec.forma == "area" or mec.forma == "cono" or mec.forma == "muro"
                     or mec.perfora) and 8 or 1
  local dur = (mec.retraso or 0) + (mec.duracion or 0) + 3
  return golpes * objetivos, math.floor(dur * TICKS)
end

-- Alcance máximo de un golpe de habilidad desde el que la lanzó (con margen por la latencia).
local function alcance_de(mec)
  local a = (mec.alcance or 0) + (mec.radio or 0) + 2.5
  if mec.mov then
    a = a + (mec.mov.dist or 0)
  end
  if mec.forma == "invocar" or mec.forma == "trampa" then
    a = a + 6
  end
  return a
end

-- Daño a otro jugador (ataque o habilidad): escudo, KO, experiencia. Lo usan OP_ATACAR y OP_HABILIDAD_GOLPE.
local bg_ko                                  -- se define con el Battleground (más abajo)

-- Equipo de batalla: % de daño contra jugadores y % de daño recibido de jugadores que se ahorra.
local function pvp_de(pr)
  local d, r = 0, 0
  for _, id in pairs(pr.equipo or {}) do
    local o = OBJETOS[(partir_pieza(id))]
    if o and type(o.pvp) == "table" then
      d = d + (tonumber(o.pvp.danio) or 0)
      r = r + (tonumber(o.pvp.reduccion) or 0)
    end
  end
  return d, math.min(60, r)
end

local function danar(dispatcher, state, id_atacante, yo, id_otro, otro, danio, habilidad)
  if state.bg and (state.bg.fin or state.tick < state.bg.prep_hasta) then
    return                                    -- Battleground: sin daño en la preparación ni al terminar
  end
  local mas, menos = pvp_de(yo.progreso), select(2, pvp_de(otro.progreso))
  danio = math.max(1, math.floor(danio * (1 + mas / 100) * (1 - menos / 100) + 0.5))
  if otro.escudo and otro.escudo > 0 then
    local usa = math.min(otro.escudo, danio)
    otro.escudo = otro.escudo - usa
    danio = danio - usa
  end
  if otro.sin_ko_hasta and otro.sin_ko_hasta > state.tick and danio >= otro.vida then
    danio = math.max(0, otro.vida - 1)
  end
  otro.vida = math.max(0, otro.vida - danio)
  dispatcher.broadcast_message(OP_GOLPE, nk.json_encode({
    atacante = id_atacante, objetivo = id_otro, danio = danio, vida = otro.vida, habilidad = habilidad }))
  if otro.vida <= 0 then
    otro.ko = state.bg and (BG.reaparece or 5) * TICKS or TICKS_KO
    otro.m = false
    dispatcher.broadcast_message(OP_KO, nk.json_encode({ atacante = id_atacante, objetivo = id_otro }))
    if state.bg then
      bg_ko(dispatcher, state, yo, id_otro, otro)
      return                                  -- en el Battleground los KO dan puntos, no experiencia
    end
    local cantidad = EXP_POR_NIVEL_KO * otro.progreso.nivel
    if yo.progreso.nivel < NIVEL_MAX then
      sumar_exp(yo.progreso, cantidad)
      dispatcher.broadcast_message(OP_EXP, nk.json_encode({ cantidad = cantidad, nivel = yo.progreso.nivel,
        exp = yo.progreso.exp }), { yo.presencia })
      guardar_personajes({ { user_id = id_atacante, value = valor_guardable(yo) } })
    end
  end
end

-- {slot: rareza} de lo que lleva puesto (los demás arman su modelo con eso).
local function rarezas_puestas(pr)
  local r = {}                              -- vacío puede llegar como [] (el cliente lo toma como {})
  for slot, id in pairs(pr.equipo or {}) do
    local o = OBJETOS[(partir_pieza(id))]
    if o then r[slot] = o.rareza end
  end
  return r
end

local function distancia2(a, b)
  local dx, dz = a.x - b.x, a.z - b.z
  return dx * dx + dz * dz
end

-- Lanzamiento: valida, aplica lo propio (cura, escudo, sin KO) y avisa a los demás para que vean el efecto.
local function lanzar_habilidad(dispatcher, state, id_yo, yo, datos)
  local lista = HABILIDADES[raza_corta(yo.raza)]
  local h = lista and lista[datos.id]
  if not h or h.tipo ~= "activa" or not h.mec or not yo.progreso.rangos[datos.id] then
    return
  end
  local equipada = false
  for _, a in ipairs(yo.progreso.activas) do
    if a == datos.id then equipada = true end
  end
  if not equipada then
    return
  end
  yo.cd = yo.cd or {}
  if (yo.cd[datos.id] or 0) > state.tick then
    return
  end
  yo.cd[datos.id] = state.tick + math.floor(h.enfriamiento * TICKS * 0.8)     -- margen por la latencia
  local mec = h.mec
  local golpes, ventana = limites(mec)
  yo.lanzamientos = yo.lanzamientos or {}
  yo.lanzamientos[datos.id] = { hasta = state.tick + ventana, golpes = golpes, mec = mec }
  local m = mejora_rango(yo.progreso, datos.id)
  if mec.forma == "propio" or mec.forma == "circulo" then
    if mec.cura and mec.forma == "propio" then
      yo.vida = math.min(VIDA_MAX, yo.vida + math.floor(mec.cura / 100 * VIDA_MAX * m))
    end
    if mec.cura_s then
      yo.regen = { por_tick = mec.cura_s / 100 * VIDA_MAX * m / TICKS, hasta = state.tick + (mec.duracion or 1) * TICKS }
    end
    if mec.escudo then
      yo.escudo = mec.escudo / 100 * VIDA_MAX * m
      yo.escudo_hasta = state.tick + (mec.duracion or 1) * TICKS
    end
    if mec.mejora and mec.mejora.sin_ko then
      yo.sin_ko_hasta = state.tick + (mec.duracion or 1) * TICKS
    end
  end
  local vista = { lanzador = id_yo, id = datos.id }
  for _, k in ipairs({ "x", "z", "dx", "dz", "px", "pz" }) do
    vista[k] = tonumber(datos[k]) or 0
  end
  local otros = {}
  for id, j in pairs(state.jugadores) do
    if id ~= id_yo then table.insert(otros, j.presencia) end
  end
  if #otros > 0 then
    dispatcher.broadcast_message(OP_HABILIDAD_VISTA, nk.json_encode(vista), otros)
  end
end

-- Golpe de habilidad a otro jugador: dentro de la ventana del lanzamiento, del otro bando y al alcance.
-- ¿`otro` está delante de `yo` según hacia dónde mira su personaje (yo.a, el ángulo del modelo)? El cliente solo
-- pega en un cono frontal de 120°; acá se acepta la mitad de adelante (margen por la latencia). Pegados, siempre.
local function delante(yo, otro)
  local dx, dz = otro.x - yo.x, otro.z - yo.z
  local d = math.sqrt(dx * dx + dz * dz)
  if d < 0.6 then return true end
  local a = yo.a or 0
  return (dx * math.sin(a) + dz * math.cos(a)) / d >= 0.0
end

local function golpe_habilidad(dispatcher, state, id_yo, yo, datos)
  local l = yo.lanzamientos and yo.lanzamientos[datos.id]
  local otro = state.jugadores[datos.objetivo]
  if not l or l.hasta < state.tick or l.golpes <= 0 or not otro or otro.ko > 0 or otro.bando == yo.bando
      or not otro.x or not yo.x then
    return
  end
  local a = alcance_de(l.mec)
  if distancia2(yo, otro) > a * a then
    return
  end
  if (l.mec.forma == "objetivo" or l.mec.forma == "cono") and not delante(yo, otro) then
    return                                     -- nada de daño hacia atrás
  end
  l.golpes = l.golpes - 1
  local base
  if l.mec.invoca then
    base = ataque_medio(yo.progreso) * (l.mec.invoca.pct or 40) / 100
  else
    base = poder_de(yo.progreso) * (l.mec.pct or 0) / 100
  end
  if base <= 0 then
    return
  end
  local danio = base * mejora_rango(yo.progreso, datos.id)
  if l.mec.critico or math.random() < prob_critico(yo.progreso) then
    danio = danio * 1.5
  end
  danar(dispatcher, state, id_yo, yo, datos.objetivo, otro, math.max(1, math.floor(danio + 0.5)), datos.id)
  if l.mec.robo then
    yo.vida = math.min(VIDA_MAX, yo.vida + math.floor(danio * l.mec.robo / 100))
  end
end

-- Apoyo a un aliado: cura, escudo o revivir; mismo bando y al alcance.
local function apoyo_habilidad(dispatcher, state, id_yo, yo, datos)
  local l = yo.lanzamientos and yo.lanzamientos[datos.id]
  local otro = state.jugadores[datos.objetivo]
  if not l or l.hasta < state.tick or not otro or otro.bando ~= yo.bando or not otro.x or not yo.x then
    return
  end
  local a = alcance_de(l.mec)
  if distancia2(yo, otro) > a * a then
    return
  end
  local m = mejora_rango(yo.progreso, datos.id)
  if l.mec.revive and otro.ko > 0 then
    otro.ko = 0
    otro.vida = math.floor(VIDA_MAX * l.mec.revive / 100)
    dispatcher.broadcast_message(OP_REVIVIR, nk.json_encode({ objetivo = datos.objetivo }))
  elseif otro.ko == 0 then
    if l.mec.cura then
      otro.vida = math.min(VIDA_MAX, otro.vida + math.floor(l.mec.cura / 100 * VIDA_MAX * m))
    end
    if l.mec.cura_s then
      otro.regen = { por_tick = l.mec.cura_s / 100 * VIDA_MAX * m / TICKS, hasta = state.tick + (l.mec.duracion or 1) * TICKS }
    end
    if l.mec.escudo then
      otro.escudo = l.mec.escudo / 100 * VIDA_MAX * m
      otro.escudo_hasta = state.tick + (l.mec.duracion or 1) * TICKS
    end
    if l.mec.mejora and l.mec.mejora.sin_ko then
      otro.sin_ko_hasta = state.tick + (l.mec.duracion or 1) * TICKS
    end
  end
  l.hasta = math.min(l.hasta, state.tick + TICKS)            -- un apoyo por lanzamiento y aliado cercano
end


-- ------------------------------------------------------------------ Battleground

local function otro_bando(b)
  return b == "gatos" and "perros" or "gatos"
end

local function d2(x1, z1, x2, z2)
  local dx, dz = x1 - x2, z1 - z2
  return dx * dx + dz * dz
end

local function bg_aviso(dispatcher, texto)
  dispatcher.broadcast_message(OP_BG_AVISO, nk.json_encode({ texto = texto }))
end

local NOMBRE_BANDO = { gatos = "los gatos", perros = "los perros" }

-- Termina la partida: monedas de batalla a los que están, se guarda y se avisa a todos.
local function bg_fin(dispatcher, state, ganador)
  local bg = state.bg
  if bg.fin then return end
  bg.fin = { ganador = ganador, tick = state.tick }
  local rec = BG.recompensa or { gana = 10, empate = 6, pierde = 4 }
  local monedas, ganadas, g = {}, {}, {}
  for id, j in pairs(state.jugadores) do
    local n = (ganador == nil and rec.empate) or (j.bando == ganador and rec.gana) or rec.pierde
    j.monedas_bg = (j.monedas_bg or 0) + n
    monedas[id], ganadas[id] = j.monedas_bg, n
    table.insert(g, { user_id = id, value = valor_guardable(j) })
  end
  guardar_personajes(g)
  dispatcher.broadcast_message(OP_BG_FIN, nk.json_encode({ ganador = ganador or "", puntos = bg.puntos,
    monedas = monedas, ganadas = ganadas }))
end

local function bg_sumar(dispatcher, state, bando, n)
  local bg = state.bg
  bg.puntos[bando] = bg.puntos[bando] + n
  local meta = BG.modos[bg.modo].meta or BG.modos[bg.modo].capturas
  if meta and bg.puntos[bando] >= meta then
    bg_fin(dispatcher, state, bando)
  end
end

-- La bandera que llevaba (si llevaba) cae al suelo donde está.
local function bg_soltar(dispatcher, state, id, j)
  for bando, f in pairs(state.bg.banderas or {}) do
    if f.estado == "llevada" and f.portador == id then
      f.estado, f.portador, f.x, f.z, f.desde = "suelo", nil, j.x, j.z, state.tick
      bg_aviso(dispatcher, j.nombre .. " soltó la bandera de " .. NOMBRE_BANDO[bando])
    end
  end
end

bg_ko = function(dispatcher, state, yo, id_otro, otro)
  local bg = state.bg
  if bg.modo == "muerte" then
    bg_sumar(dispatcher, state, yo.bando, 1)
  elseif bg.modo == "bandera" then
    bg_soltar(dispatcher, state, id_otro, otro)
  end
end

local function bg_nuevo(params)
  local modo = params.bg
  local m = BG.modos[modo]
  local bg = { modo = modo, lista = {}, puntos = { gatos = 0, perros = 0 }, vacio = {} }
  for _, b in ipairs({ "gatos", "perros" }) do
    for _, id in ipairs(params[b] or {}) do bg.lista[id] = b end
  end
  if modo == "bandera" then
    bg.banderas = {}
    for b, p in pairs(m.banderas) do bg.banderas[b] = { estado = "base", x = p.x, z = p.z } end
  elseif modo == "puntos" then
    bg.altares = {}
    for i, p in ipairs(m.puntos) do bg.altares[i] = { id = p.id, x = p.x, z = p.z, prog = 0 } end
  elseif modo == "cristal" then
    bg.cristales = { gatos = m.vida, perros = m.vida }
  end
  return bg
end

-- Reglas del modo, cada tick (después de la preparación).
local function bg_paso(dispatcher, state, tick)
  local bg = state.bg
  local m = BG.modos[bg.modo]
  if bg.modo == "bandera" then
    local r2 = m.radio * m.radio
    for id, j in pairs(state.jugadores) do
      if j.ko == 0 and j.x then
        local suya, ajena = bg.banderas[j.bando], bg.banderas[otro_bando(j.bando)]
        if ajena.estado ~= "llevada" and d2(j.x, j.z, ajena.x, ajena.z) <= r2 then
          ajena.estado, ajena.portador = "llevada", id
          bg_aviso(dispatcher, j.nombre .. " tomó la bandera de " .. NOMBRE_BANDO[otro_bando(j.bando)])
        end
        if suya.estado == "suelo" and d2(j.x, j.z, suya.x, suya.z) <= r2 then
          local b = m.banderas[j.bando]
          suya.estado, suya.x, suya.z = "base", b.x, b.z
          bg_aviso(dispatcher, j.nombre .. " devolvió su bandera")
        end
        local casa = m.banderas[j.bando]
        if ajena.portador == id and suya.estado == "base" and d2(j.x, j.z, casa.x, casa.z) <= r2 then
          local b = m.banderas[otro_bando(j.bando)]
          ajena.estado, ajena.portador, ajena.x, ajena.z = "base", nil, b.x, b.z
          bg_aviso(dispatcher, "¡" .. j.nombre .. " capturó la bandera!")
          bg_sumar(dispatcher, state, j.bando, 1)
        end
      end
    end
    for b, f in pairs(bg.banderas) do
      if f.estado == "llevada" then
        local j = state.jugadores[f.portador]
        if not j then
          f.estado, f.portador, f.desde = "suelo", nil, tick
        else
          f.x, f.z = j.x, j.z
        end
      elseif f.estado == "suelo" and tick - (f.desde or tick) >= (m.vuelve_sola or 30) * TICKS then
        local p = m.banderas[b]
        f.estado, f.x, f.z = "base", p.x, p.z
        bg_aviso(dispatcher, "La bandera de " .. NOMBRE_BANDO[b] .. " volvió a su base")
      end
    end
  elseif bg.modo == "puntos" then
    local r2 = m.radio * m.radio
    local paso = 1 / ((m.captura or 5) * TICKS)
    for i, a in ipairs(bg.altares) do
      local g, p = 0, 0
      for _, j in pairs(state.jugadores) do
        if j.ko == 0 and j.x and d2(j.x, j.z, a.x, a.z) <= r2 then
          if j.bando == "gatos" then g = g + 1 else p = p + 1 end
        end
      end
      if g > 0 and p == 0 then a.prog = math.min(1, a.prog + paso)
      elseif p > 0 and g == 0 then a.prog = math.max(-1, a.prog - paso) end
      local antes = a.dueno
      if a.prog >= 1 then a.dueno = "gatos"
      elseif a.prog <= -1 then a.dueno = "perros"
      elseif (a.dueno == "gatos" and a.prog <= 0) or (a.dueno == "perros" and a.prog >= 0) then a.dueno = nil end
      if a.dueno ~= antes then
        local nombre = m.puntos[i].nombre
        bg_aviso(dispatcher, a.dueno and (NOMBRE_BANDO[a.dueno]:gsub("^%l", string.upper) .. " tomaron el " .. nombre)
          or (nombre .. " quedó libre"))
      end
    end
    if tick % ((m.cada or 2) * TICKS) == 0 then
      for _, a in ipairs(bg.altares) do
        if a.dueno and not bg.fin then bg_sumar(dispatcher, state, a.dueno, 1) end
      end
    end
  end
end

-- Ataque básico al cristal del otro bando (mismo ritmo y daño que el ataque a jugadores).
local function bg_cristal(dispatcher, state, yo, datos)
  local bg = state.bg
  if bg.modo ~= "cristal" or bg.fin or state.tick < bg.prep_hasta or yo.ko > 0 or not yo.x then return end
  local bando = datos.bando
  if bando == yo.bando or not bg.cristales[bando] or yo.enfriamiento > 0 then return end
  local c = BG.modos.cristal.cristales[bando]
  local alcance = math.max(BG.modos.cristal.alcance or 3.5, (ALCANCE_RAZA[raza_corta(yo.raza)] or 0))
  if d2(yo.x, yo.z, c.x, c.z) > alcance * alcance then return end
  yo.enfriamiento = enfriamiento_golpe(yo.progreso)
  bg.cristales[bando] = math.max(0, bg.cristales[bando] - math.random(DANIO_MIN, DANIO_MAX))
  if bg.cristales[bando] <= 0 then
    bg_aviso(dispatcher, "¡Se rompió el cristal de " .. NOMBRE_BANDO[bando] .. "!")
    bg_fin(dispatcher, state, yo.bando)
  end
end

local function bg_enviar_estado(dispatcher, state, tick)
  local bg = state.bg
  local m = BG.modos[bg.modo]
  local fin_juego = bg.prep_hasta + (BG.duracion or 600) * TICKS
  local e = { modo = bg.modo, puntos = bg.puntos, prep = math.max(0, math.ceil((bg.prep_hasta - tick) / TICKS)),
              queda = math.max(0, math.ceil((fin_juego - math.max(tick, bg.prep_hasta)) / TICKS)),
              fin = bg.fin and true or false }
  if bg.banderas then
    e.banderas = {}
    for b, f in pairs(bg.banderas) do
      e.banderas[b] = { estado = f.estado, x = f.x, z = f.z, portador = f.portador or "" }
    end
  end
  if bg.altares then
    e.altares = {}
    for i, a in ipairs(bg.altares) do e.altares[i] = { id = a.id, dueno = a.dueno or "", prog = a.prog } end
  end
  if bg.cristales then
    e.cristales = bg.cristales
    e.vida_cristal = m.vida
  end
  dispatcher.broadcast_message(OP_BG_ESTADO, nk.json_encode(e))
end

-- Un tick del Battleground: tiempo, equipos vacíos, reglas, estado. Devuelve false cuando hay que cerrar la partida.
local function bg_tick(dispatcher, state, tick)
  local bg = state.bg
  if bg.fin then
    return tick < bg.fin.tick + 15 * TICKS
  end
  if tick >= bg.prep_hasta then
    -- un equipo sin nadie por 20 s: gana el otro (si no queda nadie, se cierra)
    local hay = { gatos = 0, perros = 0 }
    for _, j in pairs(state.jugadores) do hay[j.bando] = hay[j.bando] + 1 end
    if hay.gatos + hay.perros == 0 and tick > bg.prep_hasta + 20 * TICKS then
      return false
    end
    for _, b in ipairs({ "gatos", "perros" }) do
      if hay[b] == 0 then
        bg.vacio[b] = bg.vacio[b] or tick
        if tick - bg.vacio[b] >= 20 * TICKS then
          bg_aviso(dispatcher, "No quedan " .. b .. ": gana el otro equipo")
          bg_fin(dispatcher, state, otro_bando(b))
          return true
        end
      else
        bg.vacio[b] = nil
      end
    end
    bg_paso(dispatcher, state, tick)
    if not bg.fin and tick >= bg.prep_hasta + (BG.duracion or 600) * TICKS then
      local a, b = bg.puntos.gatos, bg.puntos.perros
      if bg.modo == "cristal" then a, b = bg.cristales.gatos, bg.cristales.perros end
      bg_fin(dispatcher, state, a > b and "gatos" or (b > a and "perros" or nil))
    end
  end
  if tick % 5 == 0 then
    bg_enviar_estado(dispatcher, state, tick)
  end
  return true
end

-- Cola del mundo: entrar (o salir con modo "").
local function cola_salir(state, id)
  for _, c in pairs(state.colas) do
    for _, b in ipairs({ "gatos", "perros" }) do
      for i = #c[b], 1, -1 do
        if c[b][i] == id then table.remove(c[b], i) end
      end
    end
  end
end

local function cola_modo(state, id)
  for modo, c in pairs(state.colas) do
    for _, b in ipairs({ "gatos", "perros" }) do
      for _, x in ipairs(c[b]) do
        if x == id then return modo end
      end
    end
  end
  return ""
end

-- Cada segundo: arma partidas con las colas que llegan al mínimo y avisa a los que esperan.
local function colas_tick(dispatcher, state)
  for modo, c in pairs(state.colas) do
    if #c.gatos >= BG_MIN and #c.perros >= BG_MIN then
      local n = math.min(#c.gatos, #c.perros, BG_MAX)
      local params = { bg = modo, gatos = {}, perros = {} }
      for _, b in ipairs({ "gatos", "perros" }) do
        for i = 1, n do table.insert(params[b], table.remove(c[b], 1)) end
      end
      local id = nk.match_create("gatos_vs_perros", params)
      local avisar = {}
      for _, b in ipairs({ "gatos", "perros" }) do
        for _, uid in ipairs(params[b]) do
          if state.jugadores[uid] then table.insert(avisar, state.jugadores[uid].presencia) end
        end
      end
      if #avisar > 0 then
        dispatcher.broadcast_message(OP_BG_LISTO, nk.json_encode({ match_id = id, modo = modo }), avisar)
      end
    end
  end
  for id, j in pairs(state.jugadores) do
    local modo = cola_modo(state, id)
    if modo ~= "" or j.avisar_cola then
      j.avisar_cola = modo ~= ""
      local c = state.colas[modo]
      dispatcher.broadcast_message(OP_BG_COLA_ESTADO, nk.json_encode({ modo = modo, gatos = c and #c.gatos or 0,
        perros = c and #c.perros or 0, min = BG_MIN }), { j.presencia })
    end
  end
end

-- Tienda (en el mundo): equipo de batalla al inventario, consumibles a la bolsa.
local function comprar(dispatcher, state, id_yo, yo, id)
  local precio = TIENDA[id]
  if not precio or (yo.monedas_bg or 0) < precio then return end
  local o = OBJETOS[id]
  local pr = yo.progreso
  if o then
    if not o.razas[raza_corta(yo.raza)] or #pr.inventario >= INVENTARIO_MAX then return end
    table.insert(pr.inventario, id)
  elseif COSAS[id] then
    pr.bolsa = type(pr.bolsa) == "table" and pr.bolsa or {}
    if (pr.bolsa[id] or 0) >= PILA_MAX then return end
    pr.bolsa[id] = (pr.bolsa[id] or 0) + 1
  else
    return
  end
  yo.monedas_bg = yo.monedas_bg - precio
  guardar_personajes({ { user_id = id_yo, value = valor_guardable(yo) } })
  dispatcher.broadcast_message(OP_PROGRESO_SERVIDOR, nk.json_encode({ progreso = pr, motivo = "compra" }),
    { yo.presencia })
  dispatcher.broadcast_message(OP_BG_MONEDAS, nk.json_encode({ monedas = yo.monedas_bg }), { yo.presencia })
end

-- Poción de la bolsa: cura la vida del PvP (la del cliente contra monstruos la cura el cliente).
local function usar(state, yo, id)
  local c = USABLES[id]
  local pr = yo.progreso
  if not c or c.efecto ~= "curar" or yo.ko > 0 or type(pr.bolsa) ~= "table" or (pr.bolsa[id] or 0) <= 0 then return end
  if (yo.pocion_lista or 0) > state.tick then return end
  yo.pocion_lista = state.tick + math.floor((c.espera or 10) * TICKS)
  pr.bolsa[id] = pr.bolsa[id] - 1
  if pr.bolsa[id] <= 0 then pr.bolsa[id] = nil end
  yo.vida = math.min(VIDA_MAX, yo.vida + VIDA_MAX * (c.valor or 0.3))
end


-- ------------------------------------------------------------------ mercado (en la partida del mundo)

local function mercado_cargar()
  local lista, n, cursor = {}, 0, nil
  repeat
    local objs, sig = nk.storage_list(SISTEMA, "mercado", 100, cursor)
    for _, o in ipairs(objs or {}) do
      lista[o.key] = o.value
      n = math.max(n, tonumber(string.match(o.key, "%d+$") or "0") or 0)
    end
    cursor = sig
  until not cursor or cursor == ""
  return { lista = lista, n = n }
end

local function mercado_enviar(dispatcher, state, yo)
  local l = {}
  for _, p in pairs(state.mercado.lista) do table.insert(l, p) end
  table.sort(l, function(a, b) return (a.fecha or 0) > (b.fecha or 0) end)
  dispatcher.broadcast_message(OP_MERCADO_LISTA, nk.json_encode({ lista = l, oro = yo.oro or 0 }), { yo.presencia })
end

-- Aviso al jugador: texto, o qué pasó con qué cosa (el cliente arma el texto con el nombre de la cosa).
local function mercado_aviso(dispatcher, j, texto, accion, p, oro)
  local d = { texto = texto, accion = accion or "", oro = oro or 0 }
  if p then d.cosa, d.n = p.cosa, p.n end
  dispatcher.broadcast_message(OP_MERCADO_AVISO, nk.json_encode(d), { j.presencia })
end

local function progreso_al_cliente(dispatcher, j)
  dispatcher.broadcast_message(OP_PROGRESO_SERVIDOR, nk.json_encode({ progreso = j.progreso, motivo = "mercado" }),
    { j.presencia })
  dispatcher.broadcast_message(OP_ORO, nk.json_encode({ oro = j.oro or 0, ganado = 0 }), { j.presencia })
end

-- ¿Cabe esta cosa en el progreso? (pieza -> inventario; si no -> bolsa)
local function cabe(pr, p)
  if p.de == "inventario" then return #pr.inventario < INVENTARIO_MAX end
  pr.bolsa = type(pr.bolsa) == "table" and pr.bolsa or {}
  return (pr.bolsa[p.cosa] or 0) + p.n <= PILA_MAX
end

local function entregar(pr, p)
  if p.de == "inventario" then
    table.insert(pr.inventario, p.cosa)
  else
    pr.bolsa[p.cosa] = (pr.bolsa[p.cosa] or 0) + p.n
  end
end

local function mercado_publicar(dispatcher, state, id_yo, yo, d)
  local pr = yo.progreso
  local precio, n = tonumber(d.precio), tonumber(d.n) or 1
  if not precio or precio ~= math.floor(precio) or precio < 1 or precio > (MERCADO.precio_max or 9999999) then return end
  if type(d.cosa) ~= "string" or (d.de ~= "inventario" and d.de ~= "bolsa") then return end
  local mias = 0
  for _, p in pairs(state.mercado.lista) do
    if p.vendedor == id_yo then mias = mias + 1 end
  end
  if mias >= (MERCADO.max_publicaciones or 10) then
    mercado_aviso(dispatcher, yo, "Ya tienes el máximo de publicaciones")
    return
  end
  local tipo
  if d.de == "inventario" then
    n = 1
    local i = nil
    for k, x in ipairs(pr.inventario) do if x == d.cosa then i = k; break end end
    if not i or not pieza_valida(d.cosa) then return end
    table.remove(pr.inventario, i)
    tipo = "equipo"
  else
    if n ~= math.floor(n) or n < 1 or type(pr.bolsa) ~= "table" or (pr.bolsa[d.cosa] or 0) < n or not TIPO_COSA[d.cosa] then
      return
    end
    pr.bolsa[d.cosa] = pr.bolsa[d.cosa] - n
    if pr.bolsa[d.cosa] <= 0 then pr.bolsa[d.cosa] = nil end
    tipo = TIPO_COSA[d.cosa]
  end
  state.mercado.n = state.mercado.n + 1
  local id = string.format("p%09d", state.mercado.n)
  local p = { id = id, vendedor = id_yo, nombre = yo.nombre, de = d.de, cosa = d.cosa, n = n, precio = precio,
              tipo = tipo, fecha = nk.time and nk.time() or state.tick }
  state.mercado.lista[id] = p
  nk.storage_write({ { collection = "mercado", key = id, user_id = SISTEMA, value = p, permission_read = 2,
                       permission_write = 0 } })
  guardar_personajes({ { user_id = id_yo, value = valor_guardable(yo) } })
  progreso_al_cliente(dispatcher, yo)
  mercado_enviar(dispatcher, state, yo)
end

local function mercado_quitar(id)
  nk.storage_delete({ { collection = "mercado", key = id, user_id = SISTEMA } })
end

local function mercado_comprar(dispatcher, state, id_yo, yo, id)
  local p = state.mercado.lista[id]
  if not p or p.vendedor == id_yo then return end
  if (yo.oro or 0) < p.precio then
    mercado_aviso(dispatcher, yo, "No te alcanza el oro")
    return
  end
  if not cabe(yo.progreso, p) then
    mercado_aviso(dispatcher, yo, "No tienes espacio")
    return
  end
  state.mercado.lista[id] = nil
  mercado_quitar(id)
  yo.oro = yo.oro - p.precio
  entregar(yo.progreso, p)
  local escrituras = { { user_id = id_yo, value = valor_guardable(yo) } }
  -- al vendedor: el precio menos la comisión (si no está en el mundo, queda pendiente)
  local ganancia = math.floor(p.precio * (1 - (MERCADO.comision or 0.05)))
  local v = state.jugadores[p.vendedor]
  if v then
    v.oro = (v.oro or 0) + ganancia
    table.insert(escrituras, { user_id = p.vendedor, value = valor_guardable(v) })
    dispatcher.broadcast_message(OP_ORO, nk.json_encode({ oro = v.oro, ganado = ganancia }), { v.presencia })
    mercado_aviso(dispatcher, v, "Vendiste algo por " .. ganancia .. " de oro", "vendiste", p, ganancia)
  else
    local r = nk.storage_read({ { collection = "mercado_pendiente", key = "oro", user_id = p.vendedor } })
    local antes = (r and r[1] and r[1].value) or { oro = 0, ventas = 0 }
    nk.storage_write({ { collection = "mercado_pendiente", key = "oro", user_id = p.vendedor,
                         value = { oro = (antes.oro or 0) + ganancia, ventas = (antes.ventas or 0) + 1 },
                         permission_read = 1, permission_write = 0 } })
  end
  guardar_personajes(escrituras)
  progreso_al_cliente(dispatcher, yo)
  mercado_aviso(dispatcher, yo, "Compraste algo", "compraste", p, p.precio)
  mercado_enviar(dispatcher, state, yo)
end

local function mercado_retirar(dispatcher, state, id_yo, yo, id)
  local p = state.mercado.lista[id]
  if not p or p.vendedor ~= id_yo then return end
  if not cabe(yo.progreso, p) then
    mercado_aviso(dispatcher, yo, "No tienes espacio para recibirlo")
    return
  end
  state.mercado.lista[id] = nil
  mercado_quitar(id)
  entregar(yo.progreso, p)
  guardar_personajes({ { user_id = id_yo, value = valor_guardable(yo) } })
  progreso_al_cliente(dispatcher, yo)
  mercado_enviar(dispatcher, state, yo)
end

-- Al entrar al mundo: cobra lo vendido mientras no estaba.
local function cobrar_pendiente(dispatcher, j, user_id)
  local r = nk.storage_read({ { collection = "mercado_pendiente", key = "oro", user_id = user_id } })
  local v = r and r[1] and r[1].value
  if v and (v.oro or 0) > 0 then
    nk.storage_delete({ { collection = "mercado_pendiente", key = "oro", user_id = user_id } })
    j.oro = (j.oro or 0) + v.oro
    guardar_personajes({ { user_id = user_id, value = valor_guardable(j) } })
    mercado_aviso(dispatcher, j, "Mientras no estabas vendiste " .. (v.ventas or 1) .. " cosa(s): +" .. v.oro .. " de oro")
  end
end


-- ------------------------------------------------------------------ chat, party y gremio

local function por_nombre(state, nombre)
  if type(nombre) ~= "string" then return nil end
  local n = string.lower(nombre)
  for id, j in pairs(state.jugadores) do
    if string.lower(j.nombre or "") == n then return id, j end
  end
  return nil
end

local function sistema(dispatcher, j, texto)
  dispatcher.broadcast_message(OP_CHAT_MSG, nk.json_encode({ canal = "sistema", id = "", nombre = "", bando = "",
    texto = texto }), { j.presencia })
end

local function gremio_leer(nombre)
  if not nombre then return nil end
  local r = nk.storage_read({ { collection = "gremios", key = string.lower(nombre), user_id = SISTEMA } })
  return r and r[1] and r[1].value or nil
end

local function gremio_guardar(g)
  nk.storage_write({ { collection = "gremios", key = string.lower(g.nombre), user_id = SISTEMA, value = g,
                       permission_read = 2, permission_write = 0 } })
end

-- Lo que el jugador ve de su party y su gremio.
local function social_enviar(dispatcher, state, id)
  local j = state.jugadores[id]
  if not j then return end
  local d = {}
  local p = state.parties and j.party and state.parties[j.party]
  if p then
    local m = {}
    for _, uid in ipairs(p.miembros) do
      table.insert(m, { id = uid, nombre = p.nombres[uid], aqui = state.jugadores[uid] ~= nil })
    end
    d.party = { lider = p.lider, miembros = m }
  end
  local g = j.gremio and gremio_leer(j.gremio)
  if g then
    local m = {}
    for uid, nombre in pairs(g.miembros) do table.insert(m, { id = uid, nombre = nombre, aqui = state.jugadores[uid] ~= nil }) end
    d.gremio = { nombre = g.nombre, lider = g.lider, miembros = m }
  else
    j.gremio = nil
  end
  dispatcher.broadcast_message(OP_SOCIAL, nk.json_encode(d), { j.presencia })
end

local function party_avisar(dispatcher, state, p)
  for _, uid in ipairs(p.miembros) do social_enviar(dispatcher, state, uid) end
end

local function party_salir(dispatcher, state, id)
  local j = state.jugadores[id]
  local pid = j and j.party
  local p = pid and state.parties[pid]
  if not p then return end
  for i = #p.miembros, 1, -1 do
    if p.miembros[i] == id then table.remove(p.miembros, i) end
  end
  j.party = nil
  if #p.miembros <= 1 then                  -- una party de uno se deshace
    for _, uid in ipairs(p.miembros) do
      if state.jugadores[uid] then state.jugadores[uid].party = nil end
    end
    state.parties[pid] = nil
    for _, uid in ipairs(p.miembros) do social_enviar(dispatcher, state, uid) end
  else
    if p.lider == id then p.lider = p.miembros[1] end
    party_avisar(dispatcher, state, p)
  end
  social_enviar(dispatcher, state, id)
end

local function social_accion(dispatcher, state, id, yo, d)
  local que = d.que
  if que == "party_invitar" then
    local oid, otro = por_nombre(state, d.nombre)
    if not otro or oid == id then return sistema(dispatcher, yo, "No está en el mundo: " .. tostring(d.nombre)) end
    if otro.bando ~= yo.bando then return sistema(dispatcher, yo, "Solo puedes invitar a los de tu bando") end
    if otro.party then return sistema(dispatcher, yo, otro.nombre .. " ya está en una party") end
    local p = yo.party and state.parties[yo.party]
    if p and #p.miembros >= PARTY_MAX then return sistema(dispatcher, yo, "La party está llena") end
    otro.invitacion_party = id
    dispatcher.broadcast_message(OP_INVITACION, nk.json_encode({ tipo = "party", de = yo.nombre, nombre = "" }),
      { otro.presencia })
    sistema(dispatcher, yo, "Invitaste a " .. otro.nombre .. " a tu party")
  elseif que == "party_aceptar" then
    local lid = yo.invitacion_party
    local lider = lid and state.jugadores[lid]
    yo.invitacion_party = nil
    if not lider or yo.party then return end
    if not lider.party then
      state.n_party = (state.n_party or 0) + 1
      local pid = "party" .. state.n_party
      state.parties[pid] = { lider = lid, miembros = { lid }, nombres = { [lid] = lider.nombre } }
      lider.party = pid
    end
    local p = state.parties[lider.party]
    if #p.miembros >= PARTY_MAX then return sistema(dispatcher, yo, "La party está llena") end
    table.insert(p.miembros, id)
    p.nombres[id] = yo.nombre
    yo.party = lider.party
    party_avisar(dispatcher, state, p)
  elseif que == "party_salir" then
    party_salir(dispatcher, state, id)
  elseif que == "gremio_crear" then
    local nombre = type(d.nombre) == "string" and d.nombre:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if yo.gremio then return sistema(dispatcher, yo, "Ya estás en un gremio") end
    if #nombre < 3 or #nombre > 20 or nombre:find("[^%w áéíóúñÁÉÍÓÚÑ]") then
      return sistema(dispatcher, yo, "El nombre del gremio: de 3 a 20 letras o números")
    end
    if gremio_leer(nombre) then return sistema(dispatcher, yo, "Ya existe un gremio con ese nombre") end
    gremio_guardar({ nombre = nombre, bando = yo.bando, lider = id, miembros = { [id] = yo.nombre } })
    yo.gremio = nombre
    guardar_personajes({ { user_id = id, value = valor_guardable(yo) } })
    social_enviar(dispatcher, state, id)
    sistema(dispatcher, yo, "Creaste el gremio " .. nombre)
  elseif que == "gremio_invitar" then
    local g = gremio_leer(yo.gremio)
    if not g then return end
    local oid, otro = por_nombre(state, d.nombre)
    if not otro or oid == id then return sistema(dispatcher, yo, "No está en el mundo: " .. tostring(d.nombre)) end
    if otro.bando ~= g.bando then return sistema(dispatcher, yo, "Solo puedes invitar a los de tu bando") end
    if otro.gremio then return sistema(dispatcher, yo, otro.nombre .. " ya está en un gremio") end
    otro.invitacion_gremio = g.nombre
    dispatcher.broadcast_message(OP_INVITACION, nk.json_encode({ tipo = "gremio", de = yo.nombre, nombre = g.nombre }),
      { otro.presencia })
    sistema(dispatcher, yo, "Invitaste a " .. otro.nombre .. " al gremio")
  elseif que == "gremio_aceptar" then
    local g = gremio_leer(yo.invitacion_gremio)
    yo.invitacion_gremio = nil
    if not g or yo.gremio then return end
    local n = 0
    for _ in pairs(g.miembros) do n = n + 1 end
    if n >= GREMIO_MAX then return sistema(dispatcher, yo, "El gremio está lleno") end
    g.miembros[id] = yo.nombre
    gremio_guardar(g)
    yo.gremio = g.nombre
    guardar_personajes({ { user_id = id, value = valor_guardable(yo) } })
    for uid, _ in pairs(g.miembros) do social_enviar(dispatcher, state, uid) end
  elseif que == "gremio_salir" then
    local g = gremio_leer(yo.gremio)
    yo.gremio = nil
    guardar_personajes({ { user_id = id, value = valor_guardable(yo) } })
    if g then
      g.miembros[id] = nil
      local otro = next(g.miembros)
      if not otro then
        nk.storage_delete({ { collection = "gremios", key = string.lower(g.nombre), user_id = SISTEMA } })
      else
        if g.lider == id then g.lider = otro end
        gremio_guardar(g)
        for uid, _ in pairs(g.miembros) do social_enviar(dispatcher, state, uid) end
      end
    end
    social_enviar(dispatcher, state, id)
  end
end

local CANALES = { global = true, ["local"] = true, party = true, gremio = true, comercio = true }

local function chat(dispatcher, state, id, yo, d)
  if not CANALES[d.canal] or type(d.texto) ~= "string" then return end
  if (yo.chat_listo or 0) > state.tick then return end
  yo.chat_listo = state.tick + CHAT_ESPERA
  local texto = d.texto:gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if texto == "" then return end
  if #texto > CHAT_LARGO then texto = texto:sub(1, CHAT_LARGO) end
  local a = {}
  for uid, j in pairs(state.jugadores) do
    local va = false
    if d.canal == "global" or d.canal == "comercio" then va = true
    elseif d.canal == "local" then va = j.x and yo.x and d2(j.x, j.z, yo.x, yo.z) <= CHAT_LOCAL * CHAT_LOCAL
    elseif d.canal == "party" then
      if state.bg then va = j.bando == yo.bando else va = yo.party ~= nil and j.party == yo.party end
    elseif d.canal == "gremio" then va = yo.gremio ~= nil and j.gremio == yo.gremio end
    if va then table.insert(a, j.presencia) end
  end
  if #a == 0 then return end
  dispatcher.broadcast_message(OP_CHAT_MSG, nk.json_encode({ canal = d.canal, id = id, nombre = yo.nombre,
    bando = yo.bando, texto = texto }), a)
end

-- ------------------------------------------------------------------ partida del mundo (y del Battleground)


-- ------------------------------------------------------------------ panel de administrador

-- Solo con la clave http del servidor (llamada sin usuario): ningún jugador puede.
local function solo_admin(context)
  if context.user_id and context.user_id ~= "" then
    error("no autorizado")
  end
end

-- Manda una señal a todas las partidas (mundo y batallas); devuelve las respuestas que no vienen vacías.
local function a_partidas(datos)
  local r = {}
  local ok, lista = pcall(nk.match_list, 200, true, nil, nil, nil, nil)
  for _, m in ipairs(ok and lista or {}) do
    local bien, res = pcall(nk.match_signal, m.match_id, nk.json_encode(datos))
    if bien and res and res ~= "" then
      table.insert(r, { partida = m.match_id, etiqueta = m.label, res = res })
    end
  end
  return r
end

local function rpc_admin_yo(context, _)
  solo_admin(context)
  return nk.json_encode({ admin = true })
end

local function jsonb(v)
  if type(v) == "string" then
    local ok, d = pcall(nk.json_decode, v)
    return ok and d or nil
  end
  return v
end

local function rpc_admin_cuentas(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload ~= "" and payload or "{}")
  local texto = type(d.texto) == "string" and d.texto or ""
  local pagina = math.max(0, math.floor(tonumber(d.pagina) or 0))
  local filas = nk.sql_query([[
    SELECT u.id, u.username, u.email, u.google_id, u.create_time, u.disable_time, s.value
    FROM users u
    LEFT JOIN storage s ON s.user_id = u.id AND s.collection = $1 AND s.key = $2
    WHERE u.id <> '00000000-0000-0000-0000-000000000000'
      AND ($3 = '' OR u.username ILIKE '%' || $3 || '%' OR u.email ILIKE '%' || $3 || '%' OR u.id::text = $3)
    ORDER BY u.create_time DESC LIMIT 50 OFFSET ]] .. string.format("%d", pagina * 50), { COLECCION, CLAVE, texto })
  local r = {}
  for _, f in ipairs(filas or {}) do
    local p = jsonb(f.value) or {}
    local pr = type(p.progreso) == "table" and p.progreso or {}
    table.insert(r, { id = f.id, usuario = f.username, correo = f.email or "", google = (f.google_id or "") ~= "",
      creado = tostring(f.create_time or ""), baneado = f.disable_time ~= nil and tostring(f.disable_time) ~= ""
        and not tostring(f.disable_time):find("^1970"),
      bando = p.bando or "", raza = p.raza or "", nivel = pr.nivel or p.nivel or 0, oro = p.oro or 0 })
  end
  return nk.json_encode({ cuentas = r, pagina = pagina })
end

local function rpc_admin_cuenta(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload)
  local id = d.id
  local cuenta = nk.account_get_id(id)
  local u = cuenta.user or {}
  local p = leer_personaje(id)
  if p then
    p.progreso = progreso_guardado(p)
    p.nivel = p.progreso.nivel
  end
  local vivo = a_partidas({ que = "leer", id = id })
  local donde = ""
  if vivo[1] then                              -- conectado: lo de la partida es lo más nuevo
    local v = nk.json_decode(vivo[1].res)
    p = v.personaje
    donde = v.en
  end
  local pend = nk.storage_read({ { collection = "mercado_pendiente", key = "oro", user_id = id } })
  return nk.json_encode({
    cuenta = { id = id, usuario = u.username, correo = cuenta.email or "", google = (u.google_id or "") ~= "",
               creado = tostring(u.create_time or ""), baneado = cuenta.disable_time ~= nil
                 and tostring(cuenta.disable_time) ~= "" and not tostring(cuenta.disable_time):find("^1970") },
    personaje = p or {}, conectado = donde,
    pendiente = pend and pend[1] and pend[1].value or {} })
end

-- Guarda lo que el panel editó (el personaje completo). Revisa que el juego lo pueda cargar.
local function rpc_admin_guardar(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload)
  local id, p = d.id, d.personaje
  if type(p) ~= "table" then error("falta el personaje") end
  if not RAZAS[p.bando] or not RAZAS[p.bando][p.raza] then error("bando o raza no válidos") end
  local pr = type(p.progreso) == "table" and p.progreso or progreso_nuevo()
  local limpio, err = validar_progreso(pr, p.raza, { nivel = tonumber(pr.nivel) or 1, exp = tonumber(pr.exp) or 0 })
  if not limpio then error("el progreso no cuadra: " .. tostring(err)) end
  local nuevo = { bando = p.bando, raza = p.raza, nivel = limpio.nivel, progreso = limpio,
                  x = tonumber(p.x), y = tonumber(p.y), z = tonumber(p.z),
                  oro = math.max(0, math.floor(tonumber(p.oro) or 0)),
                  monedas_bg = math.max(0, math.floor(tonumber(p.monedas_bg) or 0)),
                  gremio = (type(p.gremio) == "string" and p.gremio ~= "") and p.gremio or nil }
  guardar_personajes({ { user_id = id, value = nuevo } })
  local vivo = a_partidas({ que = "poner", id = id, personaje = nuevo })
  return nk.json_encode({ ok = true, en_vivo = #vivo > 0, personaje = nuevo })
end

local function rpc_admin_banear(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload)
  if d.si then
    nk.users_ban_id({ d.id })
    a_partidas({ que = "echar", id = d.id })
  else
    nk.users_unban_id({ d.id })
  end
  return nk.json_encode({ ok = true })
end

local function rpc_admin_echar(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload)
  return nk.json_encode({ ok = true, echado = #a_partidas({ que = "echar", id = d.id }) > 0 })
end

local function rpc_admin_borrar_personaje(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload)
  a_partidas({ que = "echar", id = d.id, borrar = true })   -- borrar: al salir no se vuelve a guardar
  nk.storage_delete({ { collection = COLECCION, key = CLAVE, user_id = d.id } })
  return nk.json_encode({ ok = true })
end

-- Todo lo que se puede dar: equipo (con nombre, slot, rareza, nivel y razas) y cosas de la bolsa.
local function rpc_admin_catalogo(context, _)
  solo_admin(context)
  local objetos, cosas = {}, {}
  local function pieza(o, origen)
    table.insert(objetos, { id = o.id, nombre = o.nombre, slot = o.slot, rareza = o.rareza, nivel = o.nivel or 1,
                            razas = o.razas or {}, origen = origen })
  end
  for _, o in ipairs((leer_json("datos/equipo.json").objetos) or {}) do pieza(o, "viejo") end
  for _, o in ipairs(FORJA.piezas or {}) do pieza(o, "forja") end
  for _, o in ipairs(BG.piezas or {}) do pieza(o, "batalla") end
  for _, c in ipairs(FORJA.materiales or {}) do table.insert(cosas, { id = c.id, nombre = c.nombre, tipo = "material" }) end
  for _, c in ipairs(FORJA.usables or {}) do table.insert(cosas, { id = c.id, nombre = c.nombre, tipo = "usable" }) end
  for _, c in ipairs(BG.usables or {}) do table.insert(cosas, { id = c.id, nombre = c.nombre, tipo = "usable" }) end
  for _, c in ipairs(FORJA.cartas or {}) do
    table.insert(cosas, { id = c.id, nombre = c.nombre, tipo = "carta", pieza = c.pieza })
  end
  local razas = {}
  for b, lista in pairs(RAZAS) do
    razas[b] = {}
    for r, _ in pairs(lista) do table.insert(razas[b], r) end
    table.sort(razas[b])
  end
  return nk.json_encode({ objetos = objetos, cosas = cosas, razas = razas, nivel_max = NIVEL_MAX,
                          pila_max = PILA_MAX, inventario_max = INVENTARIO_MAX, ranuras = RANURAS, stats = STATS })
end

local function rpc_admin_mercado(context, _)
  solo_admin(context)
  local r = a_partidas({ que = "mercado" })
  return r[1] and r[1].res or nk.json_encode({ lista = {} })
end

local function rpc_admin_mercado_quitar(context, payload)
  solo_admin(context)
  local d = nk.json_decode(payload)
  return nk.json_encode({ ok = #a_partidas({ que = "mercado_quitar", id = d.id }) > 0 })
end

-- El jugador borra su cuenta (lo pide Google Play): sale del gremio, sus publicaciones salen del mercado, se le
-- echa de las partidas y se borra la cuenta con todo lo guardado. Hay que mandar { confirmar = "BORRAR" }.
local function rpc_borrar_mi_cuenta(context, payload)
  local id = context.user_id
  if not id or id == "" then error("sin cuenta") end
  local ok, d = pcall(nk.json_decode, payload or "")
  if not ok or type(d) ~= "table" or d.confirmar ~= "BORRAR" then error("falta confirmar") end
  local per = leer_personaje(id)
  if per and per.gremio then
    local g = gremio_leer(per.gremio)
    if g and g.miembros then
      g.miembros[id] = nil
      local otro = next(g.miembros)
      if not otro then
        nk.storage_delete({ { collection = "gremios", key = string.lower(g.nombre), user_id = SISTEMA } })
      else
        if g.lider == id then g.lider = otro end
        gremio_guardar(g)
      end
    end
  end
  a_partidas({ que = "echar", id = id, borrar = true })
  nk.storage_delete({ { collection = COLECCION, key = CLAVE, user_id = id },
                      { collection = "mercado_pendiente", key = "oro", user_id = id } })
  nk.account_delete_id(id, false)
  nk.logger_info("cuenta borrada por su dueño: " .. id)
  return nk.json_encode({ ok = true })
end

nk.register_rpc(rpc_borrar_mi_cuenta, "borrar_mi_cuenta")
nk.register_rpc(rpc_admin_yo, "admin_yo")
nk.register_rpc(rpc_admin_cuentas, "admin_cuentas")
nk.register_rpc(rpc_admin_cuenta, "admin_cuenta")
nk.register_rpc(rpc_admin_guardar, "admin_guardar")
nk.register_rpc(rpc_admin_banear, "admin_banear")
nk.register_rpc(rpc_admin_echar, "admin_echar")
nk.register_rpc(rpc_admin_borrar_personaje, "admin_borrar_personaje")
nk.register_rpc(rpc_admin_catalogo, "admin_catalogo")
nk.register_rpc(rpc_admin_mercado, "admin_mercado")
nk.register_rpc(rpc_admin_mercado_quitar, "admin_mercado_quitar")

-- Señales del panel a una partida (mundo o batalla).
local function senal(dispatcher, state, datos)
  local j = datos.id and state.jugadores[datos.id]
  if datos.que == "leer" then
    if not j then return "" end
    return nk.json_encode({ en = state.bg and ("batalla " .. state.bg.modo) or "mundo", personaje = valor_guardable(j) })
  elseif datos.que == "poner" then
    if not j then return "" end
    local p = datos.personaje
    j.bando, j.raza, j.progreso = p.bando, p.raza, p.progreso
    j.oro, j.monedas_bg, j.gremio = p.oro, p.monedas_bg, p.gremio
    if not state.bg and p.x and p.z then           -- la posición: se le guarda; se nota al volver a entrar
      if j.casa then j.casa = { x = p.x, y = p.y, z = p.z } end
    end
    dispatcher.broadcast_message(OP_PROGRESO_SERVIDOR, nk.json_encode({ progreso = j.progreso, motivo = "admin" }),
      { j.presencia })
    dispatcher.broadcast_message(OP_ORO, nk.json_encode({ oro = j.oro or 0, ganado = 0 }), { j.presencia })
    dispatcher.broadcast_message(OP_BG_MONEDAS, nk.json_encode({ monedas = j.monedas_bg or 0 }), { j.presencia })
    return "ok"
  elseif datos.que == "echar" then
    if datos.borrar and state.mercado then       -- borrar la cuenta: sus publicaciones salen del mercado
      for pid, pb in pairs(state.mercado.lista) do
        if pb.vendedor == datos.id then
          state.mercado.lista[pid] = nil
          mercado_quitar(pid)
        end
      end
    end
    if not j then return "" end
    table.insert(state.echar, j.presencia)
    if datos.borrar then                         -- fuera de la partida ya: match_leave no lo vuelve a guardar
      state.jugadores[datos.id] = nil
      if state.colas then cola_salir(state, datos.id) end
    end
    return "ok"
  elseif datos.que == "mercado" and state.mercado then
    local l = {}
    for _, pb in pairs(state.mercado.lista) do table.insert(l, pb) end
    table.sort(l, function(a, b) return (a.fecha or 0) > (b.fecha or 0) end)
    return nk.json_encode({ lista = l })
  elseif datos.que == "mercado_quitar" and state.mercado then
    local pb = state.mercado.lista[datos.id]
    if not pb then return "" end
    state.mercado.lista[datos.id] = nil
    mercado_quitar(datos.id)
    local v = state.jugadores[pb.vendedor]
    if v then                                    -- vuelve al vendedor (aunque no tenga espacio)
      v.progreso.bolsa = type(v.progreso.bolsa) == "table" and v.progreso.bolsa or {}
      entregar(v.progreso, pb)
      guardar_personajes({ { user_id = pb.vendedor, value = valor_guardable(v) } })
      progreso_al_cliente(dispatcher, v)
    else
      local per = leer_personaje(pb.vendedor)
      if per then
        per.progreso = progreso_guardado(per)
        per.progreso.bolsa = type(per.progreso.bolsa) == "table" and per.progreso.bolsa or {}
        entregar(per.progreso, pb)
        guardar_personajes({ { user_id = pb.vendedor, value = per } })
      end
    end
    return "ok"
  end
  return ""
end

local M = {}

function M.match_init(_, params)
  if type(params) == "table" and type(params.bg) == "string" and BG.modos and BG.modos[params.bg] then
    local st = { jugadores = {}, tick = 0, bg = bg_nuevo(params) }
    st.bg.prep_hasta = ((BG.preparacion or 10) + 5) * TICKS       -- +5 s para que alcancen a entrar
    return st, TICKS, "bg_" .. params.bg
  end
  local colas = {}
  for modo, _ in pairs(BG.modos or {}) do colas[modo] = { gatos = {}, perros = {} } end
  return { jugadores = {}, tick = 0, colas = colas, mercado = mercado_cargar(), parties = {} }, TICKS, "mundo"
end

function M.match_join_attempt(_, _, _, state, presence, _)
  if not leer_personaje(presence.user_id) then
    return state, false, "primero crea tu personaje"
  end
  if state.bg and (not state.bg.lista[presence.user_id] or state.bg.fin) then
    return state, false, "no estás en esta batalla"
  end
  return state, true
end

function M.match_join(_, dispatcher, _, state, presences)
  for _, pr in ipairs(presences) do
    local p = leer_personaje(pr.user_id)
    if p then
      local progreso = progreso_guardado(p)
      local x, y, z = p.x, p.y, p.z
      local casa = nil
      if state.bg then                       -- a la base de su bando en la arena; la del mundo se guarda aparte
        casa = { x = x, y = y, z = z }
        local b = BG.modos[state.bg.modo].bases[p.bando]
        x, y, z = b.x, b.y, b.z
      elseif fuera_de_casa(p.bando, x, z) and BASES[p.bando] then
        x, y, z = BASES[p.bando].x, BASES[p.bando].y, BASES[p.bando].z
      end
      state.jugadores[pr.user_id] = {
        presencia = pr, nombre = pr.username, bando = p.bando, raza = p.raza, progreso = progreso,
        x = x, y = y, z = z, a = 0, m = false,
        vida = VIDA_MAX, ko = 0, enfriamiento = 0, casa = casa, monedas_bg = tonumber(p.monedas_bg) or 0,
        oro = tonumber(p.oro) or 0, gremio = p.gremio,
      }
      dispatcher.broadcast_message(OP_ORO, nk.json_encode({ oro = tonumber(p.oro) or 0, ganado = 0 }), { pr })
      if state.mercado then cobrar_pendiente(dispatcher, state.jugadores[pr.user_id], pr.user_id) end
      -- la party vive en la partida del mundo: si ya era de una (volvió de una batalla), sigue en ella
      if state.parties then
        for pid, pt in pairs(state.parties) do
          for _, uid in ipairs(pt.miembros) do
            if uid == pr.user_id then state.jugadores[pr.user_id].party = pid end
          end
        end
      end
      social_enviar(dispatcher, state, pr.user_id)
      if state.bg then
        dispatcher.broadcast_message(OP_BG_INICIO, nk.json_encode({ modo = state.bg.modo, bando = p.bando,
          x = x, y = y, z = z }), { pr })
      end
      dispatcher.broadcast_message(OP_BG_MONEDAS, nk.json_encode({ monedas = tonumber(p.monedas_bg) or 0 }), { pr })
    end
  end
  return state
end

valor_guardable = function(j)
  local c = j.casa or j                       -- en el Battleground se guarda la posición del mundo, no la de la arena
  return { bando = j.bando, raza = j.raza, nivel = j.progreso.nivel, x = c.x, y = c.y, z = c.z, progreso = j.progreso,
           monedas_bg = j.monedas_bg or 0, oro = j.oro or 0, gremio = j.gremio }
end

function M.match_leave(_, _, _, state, presences)
  local lista = {}
  for _, pr in ipairs(presences) do
    local j = state.jugadores[pr.user_id]
    if j then
      table.insert(lista, { user_id = pr.user_id, value = valor_guardable(j) })
      state.jugadores[pr.user_id] = nil
      if state.colas then cola_salir(state, pr.user_id) end
      if state.bg and state.bg.banderas then
        for _, f in pairs(state.bg.banderas) do
          if f.portador == pr.user_id then f.estado, f.portador, f.desde = "suelo", nil, state.tick end
        end
      end
    end
  end
  guardar_personajes(lista)
  return state
end

function M.match_loop(_, dispatcher, tick, state, messages)
  state.tick = tick
  for _, msg in ipairs(messages) do
    local yo = state.jugadores[msg.sender.user_id]
    local ok, datos = pcall(nk.json_decode, msg.data)
    if yo and ok and type(datos) == "table" then
      if msg.op_code == OP_MOVER and yo.ko == 0 then
        if type(datos.x) == "number" and type(datos.y) == "number" and type(datos.z) == "number" then
          yo.x, yo.y, yo.z = datos.x, datos.y, datos.z
          yo.a = tonumber(datos.a) or 0
          if type(datos.g) == "number" then yo.g = math.floor(datos.g) end
          if type(datos.gd) == "number" then yo.gd = math.min(1.2, math.max(0.2, datos.gd)) end
          if type(datos.gx) == "number" and type(datos.gz) == "number" then yo.gx, yo.gz = datos.gx, datos.gz end
          yo.m = datos.m and true or false
        end
      elseif msg.op_code == OP_PROGRESO then
        local limpio, motivo = validar_progreso(datos, yo.raza, { nivel = yo.progreso.nivel, exp = yo.progreso.exp })
        if limpio then
          yo.progreso = limpio
        else
          nk.logger_info("progreso rechazado (" .. msg.sender.user_id .. "): " .. tostring(motivo))
          dispatcher.broadcast_message(OP_PROGRESO_SERVIDOR, nk.json_encode({ progreso = yo.progreso, motivo = motivo }),
            { yo.presencia })
        end
      elseif msg.op_code == OP_EXP_MONSTRUO and type(datos.monstruo) == "string" and not state.bg then
        exp_monstruo(state, yo, datos, dispatcher)
      elseif msg.op_code == OP_USAR and type(datos.id) == "string" then
        usar(state, yo, datos.id)
      elseif msg.op_code == OP_BG_COLA and state.colas and type(datos.modo) == "string" then
        cola_salir(state, msg.sender.user_id)
        local c = state.colas[datos.modo]
        if c then table.insert(c[yo.bando], msg.sender.user_id) end
        yo.avisar_cola = true
      elseif msg.op_code == OP_CHAT then
        chat(dispatcher, state, msg.sender.user_id, yo, datos)
      elseif msg.op_code == OP_SOCIAL_ACCION and state.parties and type(datos.que) == "string" then
        social_accion(dispatcher, state, msg.sender.user_id, yo, datos)
      elseif msg.op_code == OP_MERCADO_VER and state.mercado then
        mercado_enviar(dispatcher, state, yo)
      elseif msg.op_code == OP_MERCADO_PUBLICAR and state.mercado then
        mercado_publicar(dispatcher, state, msg.sender.user_id, yo, datos)
      elseif msg.op_code == OP_MERCADO_COMPRAR and state.mercado and type(datos.id) == "string" then
        mercado_comprar(dispatcher, state, msg.sender.user_id, yo, datos.id)
      elseif msg.op_code == OP_MERCADO_RETIRAR and state.mercado and type(datos.id) == "string" then
        mercado_retirar(dispatcher, state, msg.sender.user_id, yo, datos.id)
      elseif msg.op_code == OP_BG_COMPRAR and state.colas and type(datos.id) == "string" then
        comprar(dispatcher, state, msg.sender.user_id, yo, datos.id)
      elseif msg.op_code == OP_BG_CRISTAL and state.bg and type(datos.bando) == "string" then
        bg_cristal(dispatcher, state, yo, datos)
      elseif msg.op_code == OP_HABILIDAD and yo.ko == 0 and type(datos.id) == "string" then
        lanzar_habilidad(dispatcher, state, msg.sender.user_id, yo, datos)
      elseif msg.op_code == OP_HABILIDAD_GOLPE and type(datos.id) == "string" then
        golpe_habilidad(dispatcher, state, msg.sender.user_id, yo, datos)
      elseif msg.op_code == OP_HABILIDAD_APOYO and yo.ko == 0 and type(datos.id) == "string" then
        apoyo_habilidad(dispatcher, state, msg.sender.user_id, yo, datos)
      elseif msg.op_code == OP_ATACAR and yo.ko == 0 and yo.x
          and (yo.enfriamiento <= 0 or (yo.segundo_golpe or 0) > 0) then
        local otro = state.jugadores[datos.objetivo]
        if otro and otro.ko == 0 and otro.bando ~= yo.bando and otro.x then
          local dx, dz = otro.x - yo.x, otro.z - yo.z
          local rc = raza_corta(yo.raza)
          local alcance = ALCANCE_RAZA[rc] or ALCANCE
          if dx * dx + dz * dz <= alcance * alcance and delante(yo, otro) then
            -- dos armas: el 2º golpe (mano izquierda) entra dentro del mismo enfriamiento
            if yo.enfriamiento <= 0 then
              yo.enfriamiento = enfriamiento_golpe(yo.progreso)
              yo.segundo_golpe = DOS_ARMAS[rc] and 1 or 0
            else
              yo.segundo_golpe = 0
            end
            local danio = math.random(DANIO_MIN, DANIO_MAX)
            if DOS_ARMAS[rc] then danio = math.floor(danio * 0.6 + 0.5) end
            danar(dispatcher, state, msg.sender.user_id, yo, datos.objetivo, otro, danio, nil)
          end
        end
      end
    end
  end
  -- enfriamientos, curas en el tiempo, escudos y KO
  for id, j in pairs(state.jugadores) do
    if j.regen and j.ko == 0 then
      if j.regen.hasta < tick then
        j.regen = nil
      else
        j.vida = math.min(VIDA_MAX, j.vida + j.regen.por_tick)
      end
    end
    if j.escudo_hasta and j.escudo_hasta < tick then
      j.escudo, j.escudo_hasta = 0, nil
    end
    if j.enfriamiento > 0 then
      j.enfriamiento = j.enfriamiento - 1
    end
    if j.ko > 0 then
      j.ko = j.ko - 1
      if j.ko == 0 then
        j.vida = VIDA_MAX
        local b = BASES[j.bando] or BASES.gatos
        if state.bg then b = BG.modos[state.bg.modo].bases[j.bando] end
        if b then                               -- reaparece en la base de su bando (el cliente se pone ahí)
          j.x, j.y, j.z = b.x, b.y, b.z
        end
        dispatcher.broadcast_message(OP_REAPARECER, nk.json_encode({ objetivo = id, x = j.x, y = j.y, z = j.z }))
      end
    end
  end
  -- estado de todos
  local lista = {}
  for id, j in pairs(state.jugadores) do
    if j.x then
      table.insert(lista, { id = id, nombre = j.nombre, bando = j.bando, raza = j.raza,
                            x = j.x, y = j.y, z = j.z, a = j.a, m = j.m, vida = math.floor(j.vida), ko = j.ko > 0,
                            eq = rarezas_puestas(j.progreso), g = j.g or 0, gd = j.gd or 0.8,
                            gx = j.gx or j.x, gz = j.gz or j.z })
    end
  end
  if #lista > 0 then
    dispatcher.broadcast_message(OP_ESTADO, nk.json_encode(lista))
  end
  if state.bg and not bg_tick(dispatcher, state, tick) then
    local g = {}
    for id, j in pairs(state.jugadores) do table.insert(g, { user_id = id, value = valor_guardable(j) }) end
    guardar_personajes(g)
    return nil                                  -- se cierra la partida del Battleground
  end
  if state.colas and tick % TICKS == 0 then
    colas_tick(dispatcher, state)
  end
  if state.echar and #state.echar > 0 then       -- el panel echó a alguien (o lo baneó)
    dispatcher.match_kick(state.echar)
    state.echar = {}
  end
  -- guardar posiciones de vez en cuando
  if tick % TICKS_GUARDAR == 0 then
    local g = {}
    for id, j in pairs(state.jugadores) do
      table.insert(g, { user_id = id, value = valor_guardable(j) })
    end
    guardar_personajes(g)
  end
  return state
end

function M.match_terminate(_, _, _, state, _)
  return state
end

function M.match_signal(_, dispatcher, _, state, data)
  local ok, datos = pcall(nk.json_decode, data or "")
  if not ok or type(datos) ~= "table" then
    return state, ""
  end
  state.echar = state.echar or {}
  return state, senal(dispatcher, state, datos)
end

return M
