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
  MONSTRUOS[m.id] = { zonas = zonas, exp = m.exp or 0 }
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
local function exp_monstruo(state, yo, datos)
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
local function danar(dispatcher, state, id_atacante, yo, id_otro, otro, danio, habilidad)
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
    otro.ko = TICKS_KO
    otro.m = false
    dispatcher.broadcast_message(OP_KO, nk.json_encode({ atacante = id_atacante, objetivo = id_otro }))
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

-- ------------------------------------------------------------------ partida del mundo

local M = {}

function M.match_init(_, _)
  return { jugadores = {}, tick = 0 }, TICKS, "mundo"
end

function M.match_join_attempt(_, _, _, state, presence, _)
  if not leer_personaje(presence.user_id) then
    return state, false, "primero crea tu personaje"
  end
  return state, true
end

function M.match_join(_, _, _, state, presences)
  for _, pr in ipairs(presences) do
    local p = leer_personaje(pr.user_id)
    if p then
      local progreso = progreso_guardado(p)
      local x, y, z = p.x, p.y, p.z
      if fuera_de_casa(p.bando, x, z) and BASES[p.bando] then
        x, y, z = BASES[p.bando].x, BASES[p.bando].y, BASES[p.bando].z
      end
      state.jugadores[pr.user_id] = {
        presencia = pr, nombre = pr.username, bando = p.bando, raza = p.raza, progreso = progreso,
        x = x, y = y, z = z, a = 0, m = false,
        vida = VIDA_MAX, ko = 0, enfriamiento = 0,
      }
    end
  end
  return state
end

valor_guardable = function(j)
  return { bando = j.bando, raza = j.raza, nivel = j.progreso.nivel, x = j.x, y = j.y, z = j.z, progreso = j.progreso }
end

function M.match_leave(_, _, _, state, presences)
  local lista = {}
  for _, pr in ipairs(presences) do
    local j = state.jugadores[pr.user_id]
    if j then
      table.insert(lista, { user_id = pr.user_id, value = valor_guardable(j) })
      state.jugadores[pr.user_id] = nil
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
      elseif msg.op_code == OP_EXP_MONSTRUO and type(datos.monstruo) == "string" then
        exp_monstruo(state, yo, datos)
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

function M.match_signal(_, _, _, state, data)
  return state, data
end

return M
