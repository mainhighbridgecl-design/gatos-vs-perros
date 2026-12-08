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
    cliente -> servidor  OP_MOVER   {x, y, z, a, m}     posición, ángulo y si camina
                         OP_ATACAR  {objetivo}           id del jugador golpeado
                         OP_PROGRESO {progreso}          al subir de nivel, al gastar puntos y al salir
    servidor -> todos    OP_ESTADO  [{id, nombre, bando, raza, x, y, z, a, m, vida, ko}]  cada tick
                         OP_GOLPE   {atacante, objetivo, danio, vida}
                         OP_KO      {atacante, objetivo}
                         OP_REAPARECER {objetivo}         el cliente lo pone en la base de su bando
    servidor -> uno      OP_PROGRESO_SERVIDOR {progreso, motivo}  si rechazó lo que mandó: vuelve a lo válido
                         OP_EXP     {cantidad, nivel, exp}  experiencia ganada por un KO en PvP
  PvP solo entre bandos distintos, con alcance y enfriamiento revisados en el servidor.
  Progreso: el servidor manda en nivel y experiencia (la del PvP la da él: 40 x nivel del derrotado). Del cliente
  solo acepta la experiencia del muñeco de práctica (hasta nivel 3) y el gasto de puntos, que valida: nivel 1..15,
  puntos que cuadren con el nivel, habilidades de su raza con su nivel y la anterior de la rama, slots válidos.
  Los ids de habilidades salen de juego/datos/habilidades.json (docker-compose lo monta junto a este módulo).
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

local TICKS = 10
local VIDA_MAX = 2000
local DANIO_MIN, DANIO_MAX = 60, 80          -- igual que el ataque contra el muñeco
local ALCANCE = 2.2                          -- 1.6 del cliente + margen por la latencia
local ENFRIAMIENTO = 4                       -- ticks (0.4 s)
local TICKS_KO = 3 * TICKS
local TICKS_GUARDAR = 10 * TICKS

-- progresión (mismas reglas que juego3d/progresion/progresion.gd)
local NIVEL_MAX = 15
local RANGO_MAX = 3
local NIVEL_MAX_MUNECO = 3                   -- hasta aquí el cliente puede subir con el muñeco de práctica
local EXP_POR_NIVEL_KO = 40                  -- experiencia por KO en PvP = 40 x nivel del derrotado
local STATS = { "vida", "fuerza", "habilidad", "defensa", "resistencia", "velocidad", "critico" }

-- habilidades por raza: HABILIDADES["maine_coon"] = { [id] = {tipo, nivel, previa} }
local HABILIDADES = {}
do
  local ok, txt = pcall(nk.file_read, "habilidades.json")
  if ok and txt then
    local datos = nk.json_decode(txt)
    for _, r in ipairs(datos.razas or {}) do
      local lista = {}
      for _, rama in ipairs(r.ramas or {}) do
        local previa = nil
        for _, h in ipairs(rama.habilidades or {}) do
          lista[h.id] = { tipo = h.tipo, nivel = h.nivel, previa = previa }
          previa = h.id
        end
      end
      HABILIDADES[r.id] = lista
    end
  else
    nk.logger_error("no se pudo leer habilidades.json: el progreso no se podrá validar")
  end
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
           activas = { "", "", "", "" }, pasivas = { "", "" } }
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
  return { nivel = nivel, exp = exp, puntos_stat = puntos_stat, puntos_habilidad = puntos_habilidad,
           stats = st, rangos = rangos, activas = activas, pasivas = pasivas }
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
      state.jugadores[pr.user_id] = {
        presencia = pr, nombre = pr.username, bando = p.bando, raza = p.raza, progreso = progreso,
        x = p.x, y = p.y, z = p.z, a = 0, m = false,
        vida = VIDA_MAX, ko = 0, enfriamiento = 0,
      }
    end
  end
  return state
end

local function valor_guardable(j)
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
      elseif msg.op_code == OP_ATACAR and yo.ko == 0 and yo.enfriamiento <= 0 and yo.x then
        local otro = state.jugadores[datos.objetivo]
        if otro and otro.ko == 0 and otro.bando ~= yo.bando and otro.x then
          local dx, dz = otro.x - yo.x, otro.z - yo.z
          if dx * dx + dz * dz <= ALCANCE * ALCANCE then
            yo.enfriamiento = ENFRIAMIENTO
            local danio = math.random(DANIO_MIN, DANIO_MAX)
            otro.vida = math.max(0, otro.vida - danio)
            dispatcher.broadcast_message(OP_GOLPE, nk.json_encode({
              atacante = msg.sender.user_id, objetivo = datos.objetivo, danio = danio, vida = otro.vida }))
            if otro.vida <= 0 then
              otro.ko = TICKS_KO
              otro.m = false
              dispatcher.broadcast_message(OP_KO, nk.json_encode({ atacante = msg.sender.user_id, objetivo = datos.objetivo }))
              local cantidad = EXP_POR_NIVEL_KO * otro.progreso.nivel
              if yo.progreso.nivel < NIVEL_MAX then
                sumar_exp(yo.progreso, cantidad)
                dispatcher.broadcast_message(OP_EXP, nk.json_encode({ cantidad = cantidad, nivel = yo.progreso.nivel,
                  exp = yo.progreso.exp }), { yo.presencia })
                guardar_personajes({ { user_id = msg.sender.user_id, value = valor_guardable(yo) } })
              end
            end
          end
        end
      end
    end
  end
  -- enfriamientos y KO
  for id, j in pairs(state.jugadores) do
    if j.enfriamiento > 0 then
      j.enfriamiento = j.enfriamiento - 1
    end
    if j.ko > 0 then
      j.ko = j.ko - 1
      if j.ko == 0 then
        j.vida = VIDA_MAX
        dispatcher.broadcast_message(OP_REAPARECER, nk.json_encode({ objetivo = id }))
      end
    end
  end
  -- estado de todos
  local lista = {}
  for id, j in pairs(state.jugadores) do
    if j.x then
      table.insert(lista, { id = id, nombre = j.nombre, bando = j.bando, raza = j.raza,
                            x = j.x, y = j.y, z = j.z, a = j.a, m = j.m, vida = j.vida, ko = j.ko > 0 })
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
