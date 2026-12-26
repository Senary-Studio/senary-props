json = { encode = py_encode, decode = py_decode }
local fails, n = 0, 0
local function check(name, ok) n = n + 1 if not ok then fails = fails + 1 end print((ok and 'ok    ' or 'ECHEC ') .. name) end
local now, threads = 0, {}
local function thread(f, ...) local t = { co = coroutine.create(f), at = now } threads[#threads + 1] = t
  local ok, w = coroutine.resume(t.co, ...) if not ok then error(debug.traceback(t.co, w)) end t.at = now + (w or 0) end
local function run(ms) local stop = now + ms while now < stop do now = now + 10
  for i = 1, #threads do local t = threads[i] if coroutine.status(t.co) ~= 'dead' and t.at <= now then
    local ok, w = coroutine.resume(t.co) if not ok then error(debug.traceback(t.co, w)) end t.at = now + (w or 0) end end end end
local function v3(x, y, z) return { x = x, y = y, z = z } end

-- cadrage : on reprojette les 8 coins avec la rotation du jeu (Rz · Rx · Ry) et on regarde s'ils tiennent dans l'image
assert(load(read_source('config.lua'), '@config.lua'))() assert(load(read_source('studio.lua'), '@studio.lua'))()
local function frame(min, max, set)
  local s = Studio.Place(min, max, v3(100, 200, 5), nil, set)
  local rx, ry, rz = math.rad(s.rot[1]), math.rad(s.rot[2]), math.rad(s.rot[3])
  local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
  local X = { cz * cy - sz * sx * sy, sz * cy + cz * sx * sy, -cx * sy }
  local Y = { -sz * cx, cz * cx, sx }
  local Z = { cz * sy + sz * sx * cy, sz * sy - cz * sx * cy, cx * cy }
  local up, t, most, nearest = math.rad(s.pitch), math.tan(math.rad(s.fov) / 2), 0, 1e9
  for _, x in ipairs { min.x, max.x } do for _, y in ipairs { min.y, max.y } do for _, z in ipairs { min.z, max.z } do
    local w = {} for i = 1, 3 do w[i] = s.object[i] + X[i] * x + Y[i] * y + Z[i] * z - s.cam[i] end
    local deep = w[2] * math.cos(up) + w[3] * math.sin(up)
    nearest = math.min(nearest, deep)
    most = math.max(most, math.abs(w[1]) / deep / t, math.abs(w[3] * math.cos(up) - w[2] * math.sin(up)) / deep / t)
  end end end
  -- le dessus de l'objet doit pencher vers la caméra
  return most, nearest, s, Z[2] < 0 and Z[3] > 0
end
for _, c in ipairs({ { 'carte', v3(-.03, -.001, -.045), v3(.03, .001, .045) }, { 'burger', v3(-.06, -.06, 0), v3(.06, .06, .08) }, { 'chaise', v3(-.3, -.3, 0), v3(.3, .35, .9) },
  { 'lampadaire', v3(-.2, -2.5, 0), v3(.2, .2, 9) }, { 'barque', v3(-.8, -2.2, -.3), v3(.8, 2.2, .6) }, { 'palmier', v3(-4, -4, 0), v3(4, 4, 14) }, { 'origine loin', v3(5, 5, 5), v3(6, 6, 6) },
  { 'immeuble', v3(-20, -20, 0), v3(20, 20, 40) } }) do
  local most, near, s, top = frame(c[2], c[3])
  check(('cadrage %s : %.0f %%, %.2f m, %.0f degres'):format(c[1], most * 100, s.distance, s.fov), most < 0.87 and most > 0.85 and near > 0.15 and s.distance >= 1.19 and s.fov <= 45.01 and s.cam[3] >= 64.99 and top)
end

for _, c in ipairs({ { 'ecouteur', v3(-.005, -.005, -.01), v3(.005, .005, .01) }, { 'carte', v3(-.03, -.001, -.045), v3(.03, .001, .045) }, { 'canette', v3(-.033, -.033, 0), v3(.033, .033, .12) } }) do
  for _, set in ipairs(Config.settings) do
    local most, near, s = frame(c[2], c[3], set)
    local kept = most / (set.crop or 1)
    check(('reglage %s, %s : %.0f %%, %.2f m, %.1f degres'):format(set.id, c[1], kept * 100, s.distance, s.fov), kept < 0.87 and (kept > 0.85 or s.fov == 1.5) and near > 0.15 and math.abs(s.distance - (set.near or Config.near)) < 0.01)
  end
end

-- un aller-retour complet
local B64 = 'UklGRhIAAABXRUJQVlA4TAYAAAAvQWxvAGs='   -- un tout petit fichier RIFF/WEBP
local files, cl, sv, ace, broken = {}, nil, nil, true, nil
local function base() local e = setmetatable({}, { __index = _G }) e.h, e.logs, e.cmd = {}, {}, {}
  e.print = function(t) e.logs[#e.logs + 1] = t end e.GetCurrentResourceName = function() return 'senary_propshots' end
  e.RegisterNetEvent = function(k, f) e.h[k] = f end e.AddEventHandler = e.RegisterNetEvent e.CreateThread = thread e.Wait = coroutine.yield
  e.GetGameTimer = function() return now end e.RegisterCommand = function(k, f) e.cmd[k] = f end return e end
local function src(e, f) assert(load(read_source(f), '@' .. f, 't', e))() end
local function wire(v) return type(v) == 'table' and json.decode(json.encode(v)) or v end
local function server() local e = base() sv = e
  e.LoadResourceFile = function(_, f) return files[f] end
  e.SaveResourceFile = function(_, f, t) if broken == 'disque' then return false end files[f] = t return true end
  e.IsPlayerAceAllowed = function() return ace end
  e.sky, e.fed = 'rain', 0
  e.time, e.ice = { 20, 15 }, false
  e.SixM = { GetWorldTime = function() return e.time[1], e.time[2] end, SetWorldTime = function(h, m) e.time = { h, m } end, FreezeWorldTime = function(on) e.ice = on end, GetWorldWeather = function() return e.sky end, SetWorldWeather = function(w) e.sky = w if w ~= 'rain' then e.seen = w end end }
  e.GetResourceState = function() return 'started' end
  e.GetPlayerIdentifierByType = function() return e.who or 'license:moi' end e.GetPlayerName = function() return 'moi' end
  e.exports = { zexframework = { HasGroup = function(_, _, r) return r == 'owner' and e.rank == r end, SetStatus = function(_, _, _, v) assert(v == 100) e.fed = e.fed + 1 end } }
  e.TriggerClientEvent = function(k, _, a) a = wire(a) thread(cl.h[k], a) end
  src(e, 'config.lua') src(e, 'server.lua') end
local function client() local e = base() cl = e e.ents, e.frozen = {}, false
  local id = 10
  e.PlayerPedId = function() return 1 end e.GetEntityCoords = function() return v3(0, 0, 5) end e.GetAspectRatio = function() return 16 / 9 end
  e.SixM = { Notify = function(t) e.said = t end, CanCaptureGame = function() return e.allowed ~= false end, ResumeGameCapture = function() return true end, SetMinimapMode = function() end,
    CreateObject = function(m) if m == e.missing then return 0, 'model' end if m == e.killer then e.dead = true coroutine.yield(1e12) end id = id + 1 e.ents[id] = m return id end,
    CaptureGame = function(o, cb) assert(o.size <= 512 and o.x > 0.2 and o.w < 0.6) local _, m = next(e.ents)
      if e.regions then assert(math.abs(o.x * 2 + o.w - 1) < 1e-9 and math.abs(o.y * 2 + o.h - 1) < 1e-9) e.regions[('%d/%d'):format(math.floor(o.h * 1080 + .5), o.delay)] = true end
      if e.where and e.where[2] > e.lens[2] then e.shot = { where = e.where, lens = e.lens, fov = e.fov } end
      thread(function() e.Wait(e.slow or 100) cb(e.state or 'ok', 'data:image/webp;base64,' .. B64, { settled = true, print = ((m and m ~= e.ghost) and 'ff8800' or e.drift and ('%02xaaff'):format(now // 100 % 200) or '88aaff'):rep(256) }) end) end }
  e.GetModelDimensions = function() return v3(-.5, -.5, 0), v3(.5, .5, 1) end
  e.DeleteEntity = function(o) assert(e.ents[o], 'objet deja supprime') e.ents[o] = nil end
  e.CreateCamWithParams = function(_, x, y, z, _, _, _, fov) e.cam, e.lens, e.fov = true, { x, y, z }, fov return 7 end
  e.SetCamCoord = function(_, x, y, z) e.lens = { x, y, z } end e.SetCamFov = function(_, f) e.fov = f end
  e.SetEntityCoordsNoOffset = function(_, x, y, z) e.where = { x, y, z } end
  e.RegisterNUICallback = function(k, f) e.nui = e.nui or {} e.nui[k] = f end e.DestroyCam = function() e.cam = nil end
  e.FreezeEntityPosition = function(o, on) if o == 1 then e.frozen = on end end
  e.GetClockHours = function() return 20 end e.GetClockMinutes = function() return 0 end e.NetworkOverrideClockTime = function(h) e.hour = h end
  e.IsEntityDead = function() return false end e.IsPedInAnyVehicle = function() return false end e.DisplayHud = function(on) e.hud = on end
  for _, k in ipairs { 'SetEntityInvincible', 'DisplayRadar', 'PauseClock', 'DrawLightWithRange', 'RenderScriptCams', 'SetCamRot', 'SetEntityCollision', 'SetEntityLodDist', 'SetEntityRotation' } do e[k] = function() end end
  -- la page : ce qu'on voit de l'objet est e.true_size (rayon en metres), decale de e.off par rapport a son origine
  e.SendNUIMessage = function(m)
    e.ui = e.ui or {} e.ui[#e.ui + 1] = m
    if m.action ~= 'measure' or e.mute then return end
    local s, up = e.shot, math.rad(Config.lookUp)
    local v, t = {}, math.tan(math.rad(s.fov) / 2)
    for i = 1, 3 do v[i] = s.where[i] + e.off[i] - s.lens[i] end
    local deep = v[2] * math.cos(up) + v[3] * math.sin(up)
    local cx, cy, h = v[1] / deep / t, (v[3] * math.cos(up) - v[2] * math.sin(up)) / deep / t, e.true_size / deep / t
    local function unit(a) return math.max(0, math.min(1, a)) end
    local box = { x0 = unit((cx - h + 1) / 2), x1 = unit((cx + h + 1) / 2), y0 = unit((1 - cy - h) / 2), y1 = unit((1 - cy + h) / 2) }
    if box.x1 <= box.x0 or box.y1 <= box.y0 or e.unseen then box = false end
    e.last = box
    thread(function() e.nui.measured({ id = m.id, box = box }, function() end) end)
  end
  e.TriggerServerEvent = function(k, a) a = wire(a) thread(function() sv.source = 1 sv.h[k](a) end) end
  src(e, 'config.lua') src(e, 'studio.lua') src(e, 'client.lua') end
local function go(...) thread(sv.cmd.photoprops, 1, { ... }) end
local function res() return json.decode(files['photos/results.json']) end
local function clean() return cl.cam == nil and cl.frozen == false and cl.hud == true and cl.hour == 20 and next(cl.ents) == nil end


local LIST = { 'bon_a', 'absent_b', 'vide_c', 'bon_d', 'bon_e', 'bon_f' }
files['props.txt'] = table.concat(LIST, '\r\n') .. '\r\n../../server\r\nbon_a\r\n'
Config.trial = nil
local function res() local all = {} for k, v in pairs(files) do if k:find('etat%-') then for m, r in pairs(json.decode(v)) do all[m] = r end end end return all end
local function size(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end
local function total() return 6 + #sv.Config.trial end

server() client()
ace = false go() run(50) check('refus sans droit', cl.said:find('droit')) ace = true
cl.allowed = false go() run(50) check('photos interdites : message clair', cl.said:find('6m_photos')) cl.allowed = nil
cl.missing, cl.ghost = 'absent_b', 'vide_c'
sv.fed = 0 go('essai') run(60000) check('essai : seulement les 20', size(res()) == 20 and res().bon_a == nil and clean())
check('beau temps pendant la serie, puis le temps d avant', sv.sky == 'rain' and sv.seen == 'am_clear')
check('heure figee puis rendue', sv.time[1] == 20 and sv.time[2] == 15 and sv.ice == false)
check('faim et soif remontees', sv.fed == 2)
go() run(5000) go() run(4000) local some = size(res())
check('la commande arrete la serie, tout est rendu', some > 20 and some < 26 and clean())
go() run(40000)
check('elle reprend et finit la liste', size(res()) == 26 and clean() and cl.said:find('termin'))
local r = res()
check('absent et vide reconnus', r.absent_b.state == 'absent' and r.vide_c.state == 'vide' and r.bon_d.state == 'ok')
check('nom douteux de la liste ignore', r['../../server'] == nil)
check('image ecrite en octets', files['photos/bon_a.webp']:sub(1, 4) == 'RIFF' and #files['photos/bon_a.webp'] == 26 and files['photos/results.js']:find('window.PHOTOS'))
check('bilan dans la console', sv.logs[#sv.logs]:find('1 inconnus du jeu') and sv.logs[#sv.logs]:find(' 0 .. faire'))
go() run(50) check('tout est fait', cl.said:find('Tout est fait'))
cl.ghost = nil go('vides') run(20000) check('vides : retente seulement les vides', res().vide_c.state == 'ok' and sv.logs[#sv.logs]:find('1 photos cette fois'))
-- le ciel a change depuis la derniere photo vide : l'objet invisible doit rester « vide »
cl.ghost = 'vide_c' cl.drift = true files['photos/etat-000.json'] = json.encode({ bon_a = { state = 'ok' } }) server() go() run(90000)
check('ciel qui change : vide quand meme reconnu', res().vide_c.state == 'vide' and res().bon_d.state == 'ok') cl.drift = nil
local before = {} for k, v in pairs(files) do before[k] = v end
cl.regions = {} go('reglages') run(400000)
local shots, touched, combos = 0, false, #sv.Config.tune * #sv.Config.settings
for k in pairs(files) do if k:find('^essai%-reglages/.+%-%-.+%.webp$') then shots = shots + 1 end end
for k, v in pairs(files) do if not k:find('^essai%-reglages/') and before[k] ~= v then touched = k end end
check(('reglages : %d photos, une par objet et par reglage'):format(shots), shots == combos and size(json.decode(files['essai-reglages/essai.json'])) == combos and clean())
check('reglages : photos et etat de la serie intacts', touched == false)
check('reglages : recadrage et attente bien demandes', cl.regions['1080/700'] and cl.regions['540/700'] and cl.regions['378/700'] and cl.regions['1080/3000'] and size(cl.regions) == 4)
go('reglages') run(3000) go() run(3000) check('reglages : la commande arrete', clean() and sv.logs[#sv.logs]:find('essai de r'))
broken = 'disque' go('essai') run(6000) check('disque refuse : arret propre', cl.said:find('serveur') and clean()) broken = nil
cl.state = 'off' go('essai') run(6000) check('capture refusee : arret propre', cl.said:find('off') and clean()) cl.state = nil

-- un objet fait tomber le jeu : deux fois, puis on passe
local function reset() for k in pairs(files) do if k:find('photos/') then files[k] = nil end end end
reset() server() client() cl.killer = 'bon_d'
for i = 1, 3 do
  go() run(40000)
  if cl.dead then threads = {} sv.source = 1 sv.h.playerDropped() client() cl.killer = 'bon_d' end
end
check('objet qui fait tomber le jeu : deux essais puis passe', res().bon_d.state == 'essai' and res().bon_d.tries == 2 and res().bon_f.state == 'ok' and size(res()) == 26)
-- connexion perdue une seconde en pleine serie, le jeu tourne toujours
local function cut() cl.h.onResourceStop('senary_propshots') threads = {} sv.source = 1 sv.h.playerDropped('connexion perdue') client() end
reset() server() client() go() run(6500) local cutAt = size(res()) ace = false sv.rank = 'owner' check('coupure en pleine serie', cl.cam ~= nil and cutAt > 2 and cutAt < 24)
cut() run(10000) check('connexion perdue : attend 15 s', cl.cam == nil and size(res()) == cutAt)
run(60000) check('puis reprend seule et finit, sans le groupe ACE perdu', size(res()) == 26 and clean())
go() run(50) check('rang owner de ZEX accepte', cl.said:find('Tout est fait')) sv.rank = 'admin' go() run(50) check('autre rang refuse', cl.said:find('droit')) ace = true
local marks = 0 for _, v in pairs(res()) do if v.state == 'essai' then marks = marks + 1 end end
check('l objet en cours n est pas accuse', marks == 0)
reset() server() client() go() run(6500) check('coupure en pleine serie (autre)', cl.cam ~= nil) cut() sv.who = 'license:autre' run(40000) check('un autre joueur ne la relance pas', cl.cam == nil)
reset() server() client() go() run(60000) client() run(40000) check('serie finie : rien ne repart', cl.cam == nil and sv.logs[#sv.logs]:find('photos cette fois'))
reset() files['photos/encours.json'] = json.encode({ model = 'bon_e', tries = 1 }) server()
check('serveur tombe : l objet en cours est note', res().bon_e.state == 'essai')

-- floues et inconnus
reset() server() client() cl.missing = 'absent_b' go() run(60000)
check('depart : une photo par objet, un inconnu', size(res()) == 26 and res().absent_b.state == 'absent')
local function redo(...) files['refaire.txt'] = '# ' .. table.concat({ ... }, '\n') .. '\n' end
go('floues') run(50) check('floues : sans liste, rien a faire', cl.said:find('Tout est fait'))
local when = os.time
sv.os = setmetatable({ time = function() return when() + 100 end }, { __index = os })
redo(when() + 50, 'bon_a', 'bon_d', 'bon_e', '../../server') files['photos/bon_a.webp'], files['photos/bon_d.webp'], files['photos/bon_f.webp'] = 'vieille', 'vieille', 'vieille'
cl.missing = 'bon_d' go('floues') run(30000)
check('floues : refaites, et seulement elles', files['photos/bon_a.webp']:sub(1, 4) == 'RIFF' and files['photos/bon_f.webp'] == 'vieille' and clean())
check('floues : refusee par le jeu, ancienne photo gardee', res().bon_d.state == 'ok' and files['photos/bon_d.webp'] == 'vieille')
cl.missing, cl.ghost = nil, 'bon_d' go('floues') run(30000)
check('floues : relancee, ne fait que le reste', sv.logs[#sv.logs]:find('^%[senary_propshots%] 0 photos cette fois') and res().bon_d.state == 'ok' and files['photos/bon_d.webp'] == 'vieille')
cl.ghost = nil go('floues') run(30000) check('floues : le dernier passe enfin', files['photos/bon_d.webp']:sub(1, 4) == 'RIFF' and sv.logs[#sv.logs]:find('1 photos cette fois'))
go('floues') run(50) check('floues : tout est fait', cl.said:find('Tout est fait'))
cl.missing = 'absent_b' go('inconnus') run(20000) check('inconnus : toujours refuse', res().absent_b.state == 'absent' and sv.logs[#sv.logs - 1]:find('1 refus'))
cl.killer = 'absent_b' cl.missing = nil
for i = 1, 3 do go('inconnus') run(20000) if cl.dead then threads = {} sv.source = 1 sv.h.playerDropped() client() cl.killer = 'absent_b' end end
check('inconnus : un objet qui fait tomber le jeu est vite laisse', res().absent_b.tries == 2 and cl.said:find('Tout est fait'))
files['photos/etat-000.json'] = files['photos/etat-000.json']:gsub('"essai"', '"absent"') server() client()
go('inconnus') run(20000) check('inconnus : retrouve', res().absent_b.state == 'ok' and files['photos/absent_b.webp'] and sv.logs[#sv.logs]:find('1 photos cette fois'))

-- la carte à l'écran
reset() server() client() cl.missing, cl.ghost = 'absent_b', 'bon_d' go() run(60000)
do
  local seen, ok, empty, order, last = 0, 0, 0, true, nil
  for _, m in ipairs(cl.ui) do
    if m.state == 'seen' then seen = seen + 1 elseif m.state == 'ok' then ok = ok + 1 order = order and last == m.model and m.image ~= nil and files['photos/' .. m.model .. '.webp'] ~= nil
    elseif m.state == 'empty' then empty = empty + 1 check('carte : objet invisible', m.model == 'bon_d') end
    if m.state == 'seen' then last = m.model end
    if m.model == 'absent_b' then order = false end
  end
  local e = cl.ui[#cl.ui - 1]
  check('carte : une photo annoncee apres chaque objet detecte', order and ok > 20 and seen >= ok + empty and empty >= 1)
  check('carte : compteurs justes', e.taken == ok and e.refused == 1 and e.n == e.total and ok + empty + 1 == e.total)
  check('carte : retiree a la fin', cl.ui[#cl.ui].action == 'end')
end

-- recadrage : la taille annoncee est fausse, on se fie a la photo
reset() server() client() go() run(60000)
local function shots() local c = 0 for _, m in ipairs(cl.ui) do if m.action == 'measure' then c = c + 1 end end return c end
for i, c in ipairs({ { 'petit et loin du centre', .03, { .2, 0, .35 } }, { 'coupe a gauche', .3, { -.75, 0, .5 } }, { 'trop grand', 1.2, { 0, 0, .5 } }, { 'deja bon', .72, { 0, 0, 0 } } }) do
  files['cadrage.txt'] = '# ' .. (sv.os.time() + 100 * i) .. '\nbon_a\nbon_f\n../../server\n' files['photos/bon_a.webp'] = 'vieille'
  client() cl.true_size, cl.off = c[2], c[3] go('cadrage') run(40000)
  local r = res().bon_a
  check(('recadrage, %s : %d mesures, note %.2f, %.1f degres, %.1f m'):format(c[1], shots(), cl.last and Studio.Score(cl.last) or 9, r.fov, r.distance), cl.last and Studio.Score(cl.last) < 0.08 and files['photos/bon_a.webp']:sub(1, 4) == 'RIFF' and clean() and r.real ~= nil)
end
check('recadrage : taille fausse reperee', (function() files['cadrage.txt'] = '# ' .. (sv.os.time() + 900) .. '\nbon_a\n' client() cl.true_size, cl.off = .02, { 0, 0, .5 } go('cadrage') run(30000) return res().bon_a.real < 0.1 end)())
files['cadrage.txt'] = '# ' .. (sv.os.time() + 1000) .. '\nbon_a\n' files['photos/bon_a.webp'] = 'vieille'
client() cl.true_size, cl.off, cl.unseen = .3, { 0, 0, 0 }, true go('cadrage') run(30000) check('recadrage : rien de visible, ancienne photo gardee', files['photos/bon_a.webp'] == 'vieille' and res().bon_a.state == 'ok' and clean())
client() cl.true_size, cl.off, cl.mute = .3, { 0, 0, 0 }, true go('cadrage') run(30000) check('recadrage : page muette, la serie s arrete et le dit', cl.said:find('page') and files['photos/bon_a.webp'] == 'vieille' and clean())
client() cl.missing = 'bon_a' go('cadrage') run(30000) check('recadrage : refuse par le jeu, ancienne photo gardee', files['photos/bon_a.webp'] == 'vieille' and res().bon_a.state == 'ok')

client() cl.slow = 5000 go('essai') run(5000) sv.source = 1 sv.h['senary_propshots:photo']({ model = '../../server', state = 'ok', image = 'data:image/webp;base64,' .. B64 })
check('nom inconnu jamais ecrit', files['photos/../../server.webp'] == nil)
check('heure et meteo figees pendant la serie', sv.time[1] == 12 and sv.ice == true and sv.sky == 'am_clear')
sv.time, sv.sky = { 3, 0 }, 'am_fog' run(31000) check('changees par un autre : remises', sv.time[1] == 12 and sv.sky == 'am_clear')
check('serie encore en cours', cl.cam ~= nil) sv.h.onResourceStop('senary_propshots') check('arret du serveur : heure et meteo rendues', sv.time[1] == 20 and sv.ice == false and sv.sky == 'rain')
cl.h.onResourceStop('senary_propshots') check('arret de la ressource : tout est rendu', clean())
print(('%d verifications, %d echec(s)'):format(n, fails)) if fails > 0 then error('tests en echec') end
