-- senary_propshots — client : pose chaque objet dans le ciel, le photographie, l'envoie au serveur.
local shoot = nil   -- la série en cours : { stop, ped, cam, light, clock }
local answer = nil  -- réponse du serveur : { ok, model, n, total }

local function say(text)
  print('[senary_propshots] ' .. text)
  if SixM.Notify then SixM.Notify(text) end
end

-- La carte en haut à gauche : objet détecté, photo prise, compteurs. Hors du carré photographié.
local function show(s, state, model, image)
  if shoot ~= s then return end
  SendNUIMessage({ action = 'shot', state = state, model = model, image = image, n = s.n, total = s.total, taken = s.taken, refused = s.refused })
end

local function capture(set)
  local crop, delay = set and set.crop or 1.0, set and set.delay or Config.delay
  local ratio = tonumber(GetAspectRatio(false)) or 16 / 9
  local w, h = math.min(1.0, 1.0 / ratio) * crop, math.min(1.0, ratio) * crop
  for _ = 1, 10 do
    local r
    SixM.CaptureGame({ x = (1.0 - w) / 2, y = (1.0 - h) / 2, w = w, h = h, size = Config.size, delay = delay, settle = true },
      function(state, image, info) r = r or { state = state, image = image, info = type(info) == 'table' and info or {} } end)
    local limit = GetGameTimer() + 20000
    while not r and GetGameTimer() < limit do Wait(20) end
    if not r then return { state = 'unavailable', info = {} } end
    if r.state ~= 'busy' then return r end
    Wait(1000)
  end
  return { state = 'busy', info = {} }
end

local function film(s, place)
  local c = place.cam
  if s.cam then
    SetCamCoord(s.cam, c[1], c[2], c[3])
    SetCamRot(s.cam, place.pitch, 0.0, 0.0, 2)
    SetCamFov(s.cam, place.fov)
  else
    s.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', c[1], c[2], c[3], place.pitch, 0.0, 0.0, place.fov, true, 2)
    RenderScriptCams(true, false, 0, true, true)
  end
  s.light = { c[1] + place.distance * 0.3, c[2], c[3] + place.distance * 0.3, place.distance * 2.5 + 1.0 }
end

-- Tout est rendu au joueur, quoi qu'il se soit passé.
local function finish()
  local s = shoot
  shoot = nil
  if not s then return end
  SendNUIMessage({ action = 'end' })
  if s.object then DeleteEntity(s.object) end
  if s.cam then RenderScriptCams(false, false, 0, true, true) DestroyCam(s.cam, false) end
  PauseClock(false)
  NetworkOverrideClockTime(s.clock[1], s.clock[2], 0)
  FreezeEntityPosition(s.ped, false)
  SetEntityInvincible(s.ped, false)
  DisplayHud(true)
  if SixM.SetMinimapMode then SixM.SetMinimapMode('player') end
end

-- Le ciel seul, pour chaque ouverture : il sert à reconnaître une photo où l'objet n'apparaît pas.
local skies = {}
local function removeObject(s)
  if s.object then DeleteEntity(s.object) s.object = nil end
end

local function one(s, model, close, set)
  local start = GetGameTimer()
  local object, why = SixM.CreateObject(model, s.at.x, s.at.y, s.at.z + Config.height, 0.0)
  if not object or object == 0 then return { model = model, state = 'absent', why = tostring(why or 'inconnu du jeu') } end
  s.object = object
  show(s, 'seen', model)
  FreezeEntityPosition(object, true)
  SetEntityCollision(object, false, false)
  SetEntityLodDist(object, 500)
  local min, max = GetModelDimensions(model)
  local known = min and max and (max.x - min.x) + (max.y - min.y) + (max.z - min.z) > 0.001 or false
  if not known then min, max = { x = -0.5, y = -0.5, z = -0.5 }, { x = 0.5, y = 0.5, z = 0.5 } end
  local place = Studio.Place(min, max, s.at, close, set)
  SetEntityCoordsNoOffset(object, place.object[1], place.object[2], place.object[3])
  SetEntityRotation(object, place.rot[1], place.rot[2], place.rot[3], 2)
  film(s, place)
  local r = capture(set)
  if r.state ~= 'ok' then removeObject(s) return { model = model, state = r.state } end
  if set then   -- essai de réglages : ces objets apparaissent, pas besoin de comparer avec le ciel
    removeObject(s)
    return { model = model, state = 'ok', image = r.image, settled = r.info.settled == true, ms = GetGameTimer() - start, fov = place.fov, distance = place.distance }
  end
  local key = place.fov // 5
  local sky = skies[key]
  local gap = sky and GetGameTimer() - sky.at < 300000 and Studio.Gap(sky.print, r.info.print)
  removeObject(s)
  if not gap or gap < Config.sure then   -- un doute : on photographie le ciel juste après, sans bouger
    Wait(150)
    local empty = capture()
    if empty.state ~= 'ok' then return { model = model, state = empty.state } end
    skies[key] = { print = empty.info.print, at = GetGameTimer() }
    gap = Studio.Gap(empty.info.print, r.info.print)
  end
  if gap and gap < Config.minGap then
    if not close and place.distance > Config.far then return one(s, model, true) end
    return { model = model, state = 'vide', gap = gap }
  end
  return {
    model = model, state = 'ok', image = r.image, gap = gap, settled = r.info.settled == true,
    ms = GetGameTimer() - start, known = known, fov = place.fov, distance = place.distance,
    size = { max.x - min.x, max.y - min.y, max.z - min.z },
  }
end

-- La page compare la photo et le ciel. Renvoie l'endroit de l'objet, false s'il n'y a rien, ou nil si elle n'a pas répondu.
local measured, asked = nil, 0
RegisterNUICallback('measured', function(d, reply) if type(d) == 'table' and d.id == asked then measured = d end reply('ok') end)
local function measure(photo, sky)
  asked, measured = asked + 1, nil
  SendNUIMessage({ action = 'measure', id = asked, photo = photo, sky = sky })
  local limit = GetGameTimer() + 5000
  while not measured and GetGameTimer() < limit do Wait(10) end
  if not measured or measured.error then print('[senary_propshots] mesure impossible : ' .. tostring(measured and measured.error or 'la page ne répond pas')) return nil end
  local b = measured.box
  if type(b) ~= 'table' then return false end
  return { x0 = b.x0 + 0.0, y0 = b.y0 + 0.0, x1 = b.x1 + 0.0, y1 = b.y1 + 0.0 }
end

-- /photoprops cadrage : photo, ciel, mesure, puis on recentre. Quatre essais au plus, le mieux cadré est gardé.
local function framed(s, model)
  local start = GetGameTimer()
  local object = SixM.CreateObject(model, s.at.x, s.at.y, s.at.z + Config.height, 0.0)
  if not object or object == 0 then return { model = model, state = 'absent' } end
  s.object = object
  show(s, 'seen', model)
  FreezeEntityPosition(object, true)
  SetEntityCollision(object, false, false)
  SetEntityLodDist(object, 500)
  local min, max = GetModelDimensions(model)
  local known = min and max and (max.x - min.x) + (max.y - min.y) + (max.z - min.z) > 0.001 or false
  if not known then min, max = { x = -0.5, y = -0.5, z = -0.5 }, { x = 0.5, y = 0.5, z = 0.5 } end
  local place = Studio.Place(min, max, s.at)
  local first, best = place, nil
  for _ = 1, 4 do
    SetEntityCoordsNoOffset(object, place.object[1], place.object[2], place.object[3])
    SetEntityRotation(object, place.rot[1], place.rot[2], place.rot[3], 2)
    film(s, place)
    local r = capture()
    if r.state ~= 'ok' then removeObject(s) return { model = model, state = r.state } end
    SetEntityCoordsNoOffset(object, place.cam[1], place.cam[2] - 100.0, place.cam[3])   -- derrière la caméra, le temps du ciel seul
    local empty = capture({ delay = 300 })
    if empty.state ~= 'ok' then removeObject(s) return { model = model, state = empty.state } end
    local box = measure(r.image, empty.image)
    if box == nil then removeObject(s) return { model = model, state = 'mesure' } end
    if not box then break end
    local score = Studio.Score(box)
    if not best or score < best.score then best = { score = score, r = r, place = place, gap = Studio.Gap(empty.info.print, r.info.print) } end
    if score < 0.08 then break end
    place = Studio.Reframe(place, box)
  end
  removeObject(s)
  if not best then return { model = model, state = 'vide' } end
  local function width(p) return math.tan(math.rad(p.fov) / 2) * p.distance end
  return {
    model = model, state = 'ok', image = best.r.image, gap = best.gap, settled = best.r.info.settled == true,
    ms = GetGameTimer() - start, known = known, fov = best.place.fov, distance = best.place.distance,
    size = { max.x - min.x, max.y - min.y, max.z - min.z }, real = width(best.place) / width(first),
  }
end

-- La capture peut rater un instant (menu, fenêtre réduite) : trois essais avant d'abandonner.
local function patient(s, model, set, frame)
  local d
  for i = 1, 3 do
    if frame then d = framed(s, model) else d = one(s, model, nil, set) end
    if d.state == 'ok' or d.state == 'vide' or d.state == 'absent' or d.state == 'stopped' or d.state == 'off' or d.state == 'mesure' then return d end
    if s.stop or i == 3 then return d end
    Wait(5000)
    if SixM.ResumeGameCapture then SixM.ResumeGameCapture() end
  end
  return d
end

local function ask(event, d)
  answer = nil
  TriggerServerEvent('senary_propshots:' .. event, d)
  local limit = GetGameTimer() + 15000
  while answer == nil and GetGameTimer() < limit do Wait(10) end
  return answer
end

local function run()
  local ped = PlayerPedId()
  local s = { ped = ped, at = GetEntityCoords(ped), clock = { GetClockHours(), GetClockMinutes() }, light = { 0, 0, 0, 1 }, n = 0, total = 0, taken = 0, refused = 0 }
  shoot, skies = s, {}
  FreezeEntityPosition(ped, true)
  SetEntityInvincible(ped, true)
  DisplayHud(false)
  DisplayRadar(false)
  PauseClock(true)
  CreateThread(function()
    local at = -10000
    while shoot == s do
      local l, now = s.light, GetGameTimer()
      if now - at > 5000 then at = now NetworkOverrideClockTime(Config.hour, 0, 0) end   -- l'heure du serveur peut revenir
      if Config.light > 0 and DrawLightWithRange then DrawLightWithRange(l[1] + 0.0, l[2] + 0.0, l[3] + 0.0, 255, 250, 242, l[4] + 0.0, Config.light) end
      Wait(0)
    end
  end)
  film(s, Studio.Place({ x = -0.5, y = -0.5, z = -0.5 }, { x = 0.5, y = 0.5, z = 0.5 }, s.at))
  Wait(4000)   -- le temps que le ciel et l'heure changent
  local ending, step = 'terminé', ask('next')
  if step and step.model then s.total = step.total show(s, 'wait') end
  while true do
    if not step or not step.ok then ending = "arrêté, le serveur n'a pas enregistré (regarde sa console)" break end
    if not step.model then break end
    if s.stop or shoot ~= s or IsEntityDead(ped) then ending = 'arrêté, la même commande reprendra ici' break end
    s.n = step.n
    if step.n % 25 == 1 then print(('[senary_propshots] %d / %d : %s'):format(step.n, step.total, step.model)) end
    local d = patient(s, step.model, step.set and Config.settings[step.set], step.frame)
    if shoot ~= s then return end
    if d.state ~= 'ok' and d.state ~= 'vide' and d.state ~= 'absent' then ending = d.state == 'mesure' and 'arrêté, la page ne mesure pas les photos (F8)' or 'arrêté, la capture a répondu : ' .. d.state break end
    if d.state == 'absent' then Wait(60) end   -- refusé tout de suite : ne pas noyer le serveur
    step = ask('photo', d)
    if step and step.ok then   -- « Photo prise » seulement quand le serveur a écrit le fichier
      if d.state == 'absent' then s.refused = s.refused + 1 show(s)
      elseif d.state == 'ok' then s.taken = s.taken + 1 show(s, 'ok', d.model, d.image)
      else show(s, 'empty', d.model) end
    end
  end
  finish()
  TriggerServerEvent('senary_propshots:end')
  say('Photos : ' .. ending .. '.')
end

RegisterNetEvent('senary_propshots:step', function(step) answer = step end)
RegisterNetEvent('senary_propshots:say', function(text) say(text) end)
RegisterNetEvent('senary_propshots:start', function(stop)
  if shoot then
    shoot.stop = true
    return say('Arrêt après cette photo.')
  end
  if stop then return TriggerServerEvent('senary_propshots:end') end
  local function no(text) TriggerServerEvent('senary_propshots:end') say(text) end
  if type(SixM.CaptureGame) ~= 'function' or type(SixM.CanCaptureGame) ~= 'function' then return no("Cette version de ZexM n'a pas la capture.") end
  if not SixM.CanCaptureGame() then return no('Photos interdites sur ce PC : « set 6m_photos 1 » dans logs/client.cfg du launcher, puis relance le jeu.') end
  if IsPedInAnyVehicle(PlayerPedId(), false) then return no("Descends d'abord du véhicule.") end
  if SixM.ResumeGameCapture then SixM.ResumeGameCapture() end
  run()
end)

AddEventHandler('onResourceStop', function(name) if name == GetCurrentResourceName() then finish() end end)
CreateThread(function() Wait(2000) TriggerServerEvent('senary_propshots:ready') end)   -- après une perte de connexion, le serveur relance la série
