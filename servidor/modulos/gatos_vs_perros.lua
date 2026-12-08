--[[
Gatos vs Perros — lógica del servidor (Nakama, runtime Lua). Fase 2: online.

- Personaje guardado en el servidor (colección "personajes", clave "actual", solo el servidor escribe):
  { bando, raza, nivel, x, y, z }   (x/y/z = última posición; nil hasta que entra al mundo)
- RPC "personaje_obtener"  -> el personaje guardado o {} si no tiene.
- RPC "personaje_crear"    {bando, raza} -> lo valida (la raza debe ser de su bando) y lo guarda (nivel 1).
- RPC "mundo_unirse"       -> id de la partida del mundo (una sola, autoritativa; se crea si no existe).
- Partida del mundo (este mismo módulo es su manejador, etiqueta "mundo", 10 ticks/s):
    cliente -> servidor  OP_MOVER   {x, y, z, a, m}     posición, ángulo y si camina
                         OP_ATACAR  {objetivo}           id del jugador golpeado
    servidor -> todos    OP_ESTADO  [{id, nombre, bando, raza, x, y, z, a, m, vida, ko}]  cada tick
                         OP_GOLPE   {atacante, objetivo, danio, vida}
                         OP_KO      {atacante, objetivo}
                         OP_REAPARECER {objetivo}         el cliente lo pone en la base de su bando
  PvP solo entre bandos distintos, con alcance y enfriamiento revisados en el servidor.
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

local OP_MOVER, OP_ATACAR = 1, 2
local OP_ESTADO, OP_GOLPE, OP_KO, OP_REAPARECER = 10, 11, 12, 13

local TICKS = 10
local VIDA_MAX = 2000
local DANIO_MIN, DANIO_MAX = 60, 80          -- igual que el ataque contra el muñeco
local ALCANCE = 2.2                          -- 1.6 del cliente + margen por la latencia
local ENFRIAMIENTO = 4                       -- ticks (0.4 s)
local TICKS_KO = 3 * TICKS
local TICKS_GUARDAR = 10 * TICKS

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
  return nk.json_encode(leer_personaje(context.user_id) or {})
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
  local p = { bando = bando, raza = raza, nivel = 1 }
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
      state.jugadores[pr.user_id] = {
        presencia = pr, nombre = pr.username, bando = p.bando, raza = p.raza, nivel = p.nivel or 1,
        x = p.x, y = p.y, z = p.z, a = 0, m = false,
        vida = VIDA_MAX, ko = 0, enfriamiento = 0,
      }
    end
  end
  return state
end

local function valor_guardable(j)
  return { bando = j.bando, raza = j.raza, nivel = j.nivel, x = j.x, y = j.y, z = j.z }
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
