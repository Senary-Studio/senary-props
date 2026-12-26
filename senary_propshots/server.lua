-- senary_propshots — serveur : la liste à faire, les images dans photos/, et results.js pour la page photos/index.html.
local RES = GetCurrentResourceName()
local MAX, TRIES, BLOCK = 640 * 1024, 2, 200
local list, place = {}, {}   -- les noms de props.txt et de l'essai ; [modèle] = son rang
local results = {}           -- [modèle] = { state, tries, ms… }
local active = nil           -- { src, license, queue, at, now, weather, taken, ms, size, since }
local lost = nil             -- la série coupée par une perte de connexion : { a, at }

local function add(m)
  if m:match('^[%w_%-]+$') and not place[m] then list[#list + 1] = m place[m] = #list end
end
for m in (LoadResourceFile(RES, 'props.txt') or ''):gmatch('[^\r\n]+') do add(m) end
for _, m in ipairs(Config.trial) do add(m) end

-- Un fichier par bloc de 200 objets : réécrire toute la liste à chaque photo serait trop long.
local interrupted
local function blockFile(b) return ('photos/etat-%03d.json'):format(b) end
local function load()
  for b = 0, (#list - 1) // BLOCK do
    local text = LoadResourceFile(RES, blockFile(b))
    local ok, data = pcall(json.decode, text or '')
    if text and ok and type(data) == 'table' then for m, r in pairs(data) do results[m] = r end end
  end
  local ok, now = pcall(json.decode, LoadResourceFile(RES, 'photos/encours.json') or '')
  if ok and type(now) == 'table' and place[now.model] then interrupted(now.model, now.tries) end
end
local function write(file, text) return SaveResourceFile(RES, file, text, -1) ~= false end
local function save(model)
  local b, part = (place[model] - 1) // BLOCK, {}
  for i = b * BLOCK + 1, math.min(#list, (b + 1) * BLOCK) do part[list[i]] = results[list[i]] end
  return write(blockFile(b), json.encode(part))
end
-- L'objet en cours quand le jeu ou le serveur est tombé.
function interrupted(m, tries)
  if results[m] and (results[m].state == 'ok' or results[m].state == 'vide') then return end
  results[m] = { state = 'essai', tries = tries or 1 }
  save(m)
end
local function savePage() return write('photos/results.js', 'window.PHOTOS = ' .. json.encode(results) .. ';\n') end

local LETTERS = {}
for i = 1, 64 do LETTERS[('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'):byte(i)] = i - 1 end
function Decode(text)
  local bytes = {}
  for i = 1, #text, 4 do
    local a, b, c, d = text:byte(i, i + 3)
    local n = LETTERS[a] << 18 | LETTERS[b] << 12 | (LETTERS[c] or 0) << 6 | (LETTERS[d] or 0)
    bytes[#bytes + 1] = string.char(n >> 16, n >> 8 & 255, n & 255)
  end
  local out = table.concat(bytes)
  return out:sub(1, #out - #text:match('=*$'))
end

-- Les octets de l'image, ou nil et la raison.
local function webp(image)
  if type(image) ~= 'string' or #image > MAX then return nil, 'image absente ou trop grosse' end
  local text = image:match('^data:image/webp;base64,([A-Za-z0-9+/]+=?=?)$')
  if not text or #text % 4 ~= 0 then return nil, 'pas une image WebP' end
  local bytes = Decode(text)
  if bytes:sub(1, 4) ~= 'RIFF' or bytes:sub(9, 12) ~= 'WEBP' then return nil, 'pas une image WebP' end
  return bytes
end

local function num(v, max) v = tonumber(v) return v and v == v and math.max(0, math.min(max, v)) or 0 end

-- Le suivant. Il est noté avant d'être tenté : un objet qui fait tomber le jeu deux fois ne le sera plus.
local function step()
  local a = active
  a.at = a.at + 1
  local m = a.queue[a.at]
  a.now = m
  if not m then return { ok = true } end
  if a.tune then return { ok = true, model = m, set = (a.at - 1) % #Config.settings + 1, n = a.at, total = #a.queue } end
  local r = results[m]
  a.tries = (r and r.state == 'essai' and r.tries or 0) + 1
  if not write('photos/encours.json', json.encode({ model = m, tries = a.tries })) then return { ok = false } end
  return { ok = true, model = m, frame = a.frame, n = a.at, total = #a.queue }
end

-- L'heure et la météo du serveur, figées pendant la série et rendues à la fin.
local function hold(a)
  if SixM.GetWorldTime then a.hour, a.minute = SixM.GetWorldTime() end
  a.weather = SixM.GetWorldWeather and SixM.GetWorldWeather()
  if SixM.FreezeWorldTime then SixM.FreezeWorldTime(true) end
  CreateThread(function()
    while active == a do   -- /weather, /time ou un autre script peuvent les changer
      if SixM.SetWorldTime then
        local h, m
        if SixM.GetWorldTime then h, m = SixM.GetWorldTime() end
        if h ~= Config.hour or m ~= 0 then SixM.SetWorldTime(Config.hour, 0) end
      end
      if SixM.SetWorldWeather and not (SixM.GetWorldWeather and SixM.GetWorldWeather() == Config.weather) then SixM.SetWorldWeather(Config.weather, 0) end
      Wait(30000)
    end
  end)
end
local function release(a)
  if SixM.FreezeWorldTime then SixM.FreezeWorldTime(false) end
  if a.hour and SixM.SetWorldTime then SixM.SetWorldTime(a.hour, a.minute or 0) end
  if a.weather and a.weather ~= '' and SixM.SetWorldWeather then SixM.SetWorldWeather(a.weather, 5) end
end

local function allowed(src)
  if IsPlayerAceAllowed(src, Config.ace) then return true end
  if not Config.rank or GetResourceState('zexframework') ~= 'started' then return false end
  local ok, yes = pcall(function() return exports.zexframework:HasGroup(src, Config.rank) end)
  return ok and yes == true
end

-- Les photos à refaire : refaire.txt ou cadrage.txt, écrits par tools/flou.py et tools/cadrage.py, avec l'heure du tri en première ligne. Celles reprises depuis sont passées.
local function again(file)
  local text, queue = LoadResourceFile(RES, file) or '', {}
  local since = tonumber(text:match('^# (%d+)')) or 0
  for m in text:gmatch('[^\r\n]+') do
    if place[m] and not (results[m] and (results[m].at or 0) > since) then queue[#queue + 1] = m end
  end
  return queue
end
-- Les noms que le jeu ne connaissait pas : il peut les connaître ailleurs ou plus tard.
local function unknown()
  local queue = {}
  for _, m in ipairs(list) do
    local r = results[m]
    if r and (r.state == 'absent' or r.state == 'essai' and r.tries < TRIES) then queue[#queue + 1] = m end
  end
  return queue
end

local function begin(src, queue, tune, frame)
  lost = nil
  active = { src = src, license = GetPlayerIdentifierByType(src, 'license'), queue = queue, tune = tune and {}, frame = frame, at = 0, taken = 0, kept = 0, refused = 0, ms = 0, size = 0, since = os.time() }
  local mine = active
  CreateThread(function()   -- plusieurs heures sans manger : ZEX blesserait le personnage
    while active == mine do
      if GetResourceState('zexframework') == 'started' then
        for _, name in ipairs({ 'hunger', 'thirst' }) do pcall(function() exports.zexframework:SetStatus(src, name, 100) end) end
      end
      Wait(600000)
    end
  end)
  print(('[senary_propshots] %d photos à prendre'):format(#queue))
  TriggerClientEvent('senary_propshots:start', src, false)   -- avant de figer : le jeu y note son heure
  hold(mine)
end

RegisterCommand(Config.command, function(src, args)
  if src == 0 then return print('[senary_propshots] à taper en jeu : /' .. Config.command) end
  local function tell(text) TriggerClientEvent('senary_propshots:say', src, text) end
  if not allowed(src) then return tell("Tu n'as pas le droit de lancer les photos.") end
  if active then
    if active.src == src then return TriggerClientEvent('senary_propshots:start', src, true) end   -- arrête la série
    return tell('Un autre joueur prend déjà les photos.')
  end
  if args[1] == 'reglages' then
    local queue = {}
    for _, m in ipairs(Config.tune) do for _ = 1, #Config.settings do queue[#queue + 1] = m end end
    return begin(src, queue, true)
  end
  if args[1] == 'floues' or args[1] == 'cadrage' or args[1] == 'inconnus' then
    local queue = args[1] == 'floues' and again('refaire.txt') or args[1] == 'cadrage' and again('cadrage.txt') or args[1] == 'inconnus' and unknown() or {}
    if #queue == 0 then return tell('Tout est fait.') end
    return begin(src, queue, nil, args[1] == 'cadrage')
  end
  local trial, again, queue = args[1] == 'essai', args[1] == 'vides', {}
  for _, m in ipairs(trial and Config.trial or list) do
    local r = results[m]
    if trial or not r or r.state == 'essai' and (again or r.tries < TRIES) or again and r.state == 'vide' then queue[#queue + 1] = m end
  end
  if #queue == 0 then return tell('Tout est fait.') end
  begin(src, queue)
end, false)

RegisterNetEvent('senary_propshots:next', function()
  if active and source == active.src and active.at == 0 then TriggerClientEvent('senary_propshots:step', source, step()) end
end, { debit = 5 })

RegisterNetEvent('senary_propshots:photo', function(d)
  local src = source
  local a = active
  if not a or src ~= a.src or type(d) ~= 'table' or not a.now or d.model ~= a.now then return end
  local function fail(text)
    print(('[senary_propshots] %s : %s'):format(a.now, text))
    TriggerClientEvent('senary_propshots:step', src, { ok = false })
  end
  if a.tune then   -- l'essai de réglages ne touche ni aux photos ni à l'état de la série
    local name = a.now .. '--' .. Config.settings[(a.at - 1) % #Config.settings + 1].id
    if d.state == 'ok' then
      local bytes, why = webp(d.image)
      if not bytes then return fail('image refusée, ' .. why) end
      if not write('essai-reglages/' .. name .. '.webp', bytes) then return fail("l'image n'a pas pu être écrite dans essai-reglages/") end
      a.taken = a.taken + 1
      a.tune[name] = { ms = num(d.ms, 1e6), fov = num(d.fov, 180), distance = num(d.distance, 1000), settled = d.settled == true }
    end
    return TriggerClientEvent('senary_propshots:step', src, step())
  end
  local r = { state = d.state == 'absent' and 'absent' or d.state == 'vide' and 'vide' or 'ok' }
  if r.state == 'ok' then
    local bytes, why = webp(d.image)
    if not bytes then return fail('image refusée, ' .. why) end
    if not write('photos/' .. d.model .. '.webp', bytes) then return fail("l'image n'a pas pu être écrite dans photos/") end
    local size = type(d.size) == 'table' and d.size or {}
    r.at = os.time()
    r.ms, r.gap, r.settled, r.known = num(d.ms, 1e6), num(d.gap, 255) // 1, d.settled == true, d.known == true
    r.fov, r.distance, r.kb = num(d.fov, 180) // 1, num(d.distance, 1000) // 0.1 / 10, #bytes // 1024
    if tonumber(d.real) then r.real = num(d.real, 100) // 0.001 / 1000 end   -- taille vue / taille annoncée par le jeu
    r.size = {}
    for i = 1, 3 do r.size[i] = num(size[i], 1000) // 0.001 / 1000 end
    a.taken, a.ms, a.size = a.taken + 1, a.ms + r.ms, a.size + #bytes
  end
  if r.state == 'absent' then a.refused = a.refused + 1 end
  local keep = r.state ~= 'ok' and results[d.model] and results[d.model].state == 'ok'   -- une photo réussie n'est jamais perdue
  if keep then a.kept = a.kept + 1 else results[d.model] = r end
  if not keep and not save(d.model) then return fail("l'état n'a pas pu être écrit dans photos/") end
  if a.at % 25 == 0 then
    local left = (os.time() - a.since) / a.at * (#a.queue - a.at)
    print(('[senary_propshots] %d / %d, %d photos, encore %d h %02d environ'):format(a.at, #a.queue, a.taken, left // 3600, left % 3600 // 60))
  end
  if a.at % 500 == 0 then savePage() end
  TriggerClientEvent('senary_propshots:step', src, step())
end, { debit = 40 })

local function done(src, dropped)
  if not active or active.src ~= src then return end
  local a = active
  active = nil
  if a.tune then
    release(a)
    write('essai-reglages/essai.json', json.encode(a.tune))
    return print(('[senary_propshots] essai de réglages : %d photos sur %d, dans essai-reglages/'):format(a.taken, #a.queue))
  end
  if dropped then lost = { a = a, at = os.time(), before = results[a.now] } end
  if dropped and a.now then interrupted(a.now, a.tries) end   -- le jeu est tombé, peut-être à cause de cet objet
  release(a)
  savePage()
  write('photos/encours.json', '{}')
  local count = { ok = 0, vide = 0, absent = 0, essai = 0 }
  print(('[senary_propshots] cette fois : %d refusés par le jeu ; %d anciennes photos gardées, faute de mieux'):format(a.refused, a.kept))
  for _, r in pairs(results) do count[r.state] = (count[r.state] or 0) + 1 end
  print(('[senary_propshots] %d photos cette fois, %.1f s et %d Ko chacune. En tout : %d réussies, %d vides, %d inconnus du jeu, %d interrompus, %d à faire.')
    :format(a.taken, a.ms / math.max(1, a.taken) / 1000, a.size / math.max(1, a.taken) // 1024, count.ok, count.vide, count.absent, count.essai, #list - count.ok - count.vide - count.absent - count.essai))
end
RegisterNetEvent('senary_propshots:end', function() done(source) end, { debit = 2 })
-- ZexM perd parfois la connexion une seconde : il revient seul et relance les scripts. La série repart alors d'elle-même.
-- Un vrai plantage du jeu prend plus de 2 minutes à revenir : là, c'est au joueur de la relancer.
RegisterNetEvent('senary_propshots:ready', function()
  local src, l = source, lost
  if active or not l or not l.a.license or os.time() - l.at > 120 or GetPlayerIdentifierByType(src, 'license') ~= l.a.license then return end
  lost = nil
  local from = l.a.at
  if l.a.at > 1 and l.a.now then   -- la série avançait : cet objet n'y est pour rien
    results[l.a.now] = l.before
    save(l.a.now)
  else from = from + 1 end         -- coupée deux fois au même endroit : on passe au suivant
  local queue = {}
  for i = math.max(1, from), #l.a.queue do queue[#queue + 1] = l.a.queue[i] end
  if #queue == 0 then return end
  print('[senary_propshots] connexion revenue : la série reprend dans 15 s')
  CreateThread(function()
    Wait(15000)   -- le temps que le personnage revienne
    for _ = 1, 10 do   -- ZEX peut mettre un moment à charger le personnage
      if active or not GetPlayerName(src) then return end
      if allowed(src) then return begin(src, queue, nil, l.a.frame) end
      Wait(5000)
    end
    print("[senary_propshots] la série n'a pas repris : ce joueur n'a plus le droit")
  end)
end, { debit = 2 })
AddEventHandler('playerDropped', function() done(source, true) end)
AddEventHandler('onResourceStop', function(name)
  if name == RES and active then local a = active active = nil release(a) end
end)

load()
