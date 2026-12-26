-- Les calculs du studio, sans aucune fonction du jeu : où mettre l'objet et la caméra. Testé par tests/run.py.
-- La caméra regarde le nord (X à droite, Y devant, Z en haut), soleil de midi dans le dos.
Studio = {}

-- Le côté à montrer : de combien de degrés au-dessus, et de combien l'objet est tourné.
function Studio.Side(x, y, z)
  if z < Config.flat * math.min(x, y) then return Config.seenFlat, 20.0 end   -- couché
  if x < Config.flat * math.min(y, z) then return Config.seenFrom, 65.0 end   -- mince, face à l'est ou à l'ouest
  if y < Config.flat * math.min(x, z) then return Config.seenFrom, 25.0 end   -- mince, face au sud ou au nord
  return Config.seenFrom, 30.0
end

-- min, max : les coins du modèle. p : le joueur. Renvoie la position et les angles de l'objet, et la caméra.
-- close : plus près, avec une vue plus large, pour un grand objet que le jeu n'affiche pas de loin.
-- set : near et crop, pour l'essai de réglages.
function Studio.Place(min, max, p, close, set)
  local nearest, crop = set and set.near or Config.near, set and set.crop or 1.0
  local seen, turn = Studio.Side(max.x - min.x, max.y - min.y, max.z - min.z)
  local maxFov = close and Config.wideFov or Config.maxFov
  local up, a, b = math.rad(Config.lookUp), math.rad(Config.lookUp + seen), math.rad(turn)
  -- axes de l'objet : tourné de b, puis penché de a vers la caméra
  local X = { math.cos(b), math.sin(b) * math.cos(a), math.sin(b) * math.sin(a) }
  local Y = { -math.sin(b), math.cos(b) * math.cos(a), math.cos(b) * math.sin(a) }
  local Z = { 0.0, -math.sin(a), math.cos(a) }
  local function world(x, y, z)
    return { X[1] * x + Y[1] * y + Z[1] * z, X[2] * x + Y[2] * y + Z[2] * z, X[3] * x + Y[3] * y + Z[3] * z }
  end
  local rot = { math.deg(math.asin(Y[3])), math.deg(math.atan(-X[3], Z[3])), math.deg(math.atan(-Y[1], Y[2])) }

  local mid = world((min.x + max.x) / 2, (min.y + max.y) / 2, (min.z + max.z) / 2)
  local corners = {}
  for _, x in ipairs({ min.x, max.x }) do for _, y in ipairs({ min.y, max.y }) do for _, z in ipairs({ min.z, max.z }) do
    local v = world(x, y, z)
    local dy, dz = v[2] - mid[2], v[3] - mid[3]
    corners[#corners + 1] = { math.max(math.abs(v[1] - mid[1]), math.abs(dz * math.cos(up) - dy * math.sin(up))), dy * math.cos(up) + dz * math.sin(up) }
  end end end

  -- distance pour que tous les coins tiennent dans l'image
  local function distance(fov)
    local t, d = math.tan(math.rad(fov) / 2) * Config.fill, 0
    for _, c in ipairs(corners) do d = math.max(d, c[1] / t - c[2]) end
    return d
  end
  local fov, front = Config.fov, 0
  for _, c in ipairs(corners) do front = math.max(front, -c[2]) end
  local d = math.max(distance(fov), front + 0.2)
  if d < nearest or d > Config.far then   -- trop près ou trop loin : on change plutôt l'ouverture
    d = math.max(math.min(math.max(d, nearest), Config.far), front + math.min(0.5, nearest / 2))
    local t = 0
    for _, c in ipairs(corners) do t = math.max(t, c[1] / (d + c[2]) / Config.fill) end
    fov = math.deg(2 * math.atan(t))
    if fov > maxFov then
      fov = maxFov
      d = math.max(distance(fov), front + 0.5)
    end
  end
  if crop < 1.0 then fov = math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) / crop)) end   -- on ne gardera que le centre
  fov = math.max(1.5, fov)
  local target = { p.x, p.y, p.z + Config.height + math.sin(up) * d }   -- la caméra reste à Config.height
  return {
    object = { target[1] - mid[1], target[2] - mid[2], target[3] - mid[3] }, rot = rot,
    cam = { target[1], target[2] - math.cos(up) * d, target[3] - math.sin(up) * d }, pitch = Config.lookUp, fov = fov, distance = d,
  }
end

-- ZexM donne chaque photo en 16 × 16 couleurs moyennes (info.print). Écart moyen des 26 cases les plus différentes, de 0 à 255.
function Studio.Gap(a, b)
  if type(a) ~= 'string' or type(b) ~= 'string' or #a ~= 1536 or #b ~= 1536 then return nil end
  local cells = {}
  for i = 1, 1536, 6 do
    local x, y = tonumber(a:sub(i, i + 5), 16), tonumber(b:sub(i, i + 5), 16)
    if not x or not y then return nil end
    cells[#cells + 1] = (math.abs((x >> 16) - (y >> 16)) + math.abs((x >> 8 & 255) - (y >> 8 & 255)) + math.abs((x & 255) - (y & 255))) / 3
  end
  table.sort(cells, function(p, q) return p > q end)
  local sum = 0
  for i = 1, 26 do sum = sum + cells[i] end
  return sum / 26
end

-- Le jeu annonce parfois une taille bien plus grande que ce qu'on voit. box : où est l'objet sur la photo, de 0 à 1, haut à gauche = 0, 0.
-- Note d'un cadrage : 0 est parfait. Un objet coupé par le bord est le pire.
function Studio.Score(box)
  local cut = math.min(box.x0, box.y0, 1 - box.x1, 1 - box.y1) < 0.011
  local aside = math.max(math.abs(box.x0 + box.x1 - 1), math.abs(box.y0 + box.y1 - 1)) / 2
  local wide = math.max(box.x1 - box.x0, box.y1 - box.y0)
  return math.abs(wide - Config.fill) + aside + (cut and 1 or 0), cut
end
-- Le même objet, recentré et à la bonne taille. La caméra ne bouge pas : l'objet se déplace et la vue s'ouvre ou se ferme.
function Studio.Reframe(place, box)
  local x0, y0, x1, y1 = box.x0, box.y0, box.x1, box.y1
  -- coupé : la suite est hors de l'image, on suppose qu'il en manque autant de ce côté
  if x0 < 0.011 then x0 = x0 - 0.4 end
  if y0 < 0.011 then y0 = y0 - 0.4 end
  if x1 > 0.989 then x1 = x1 + 0.4 end
  if y1 > 0.989 then y1 = y1 + 0.4 end
  local up, t, d = math.rad(place.pitch), math.tan(math.rad(place.fov) / 2), place.distance
  local right, high = -(x0 + x1 - 1) * t * d, -(1 - y0 - y1) * t * d
  local open = t * math.max(x1 - x0, y1 - y0) / Config.fill
  local most, away = math.tan(math.rad(Config.maxFov) / 2), 0
  if open > most then away = d * (open / most - 1) open = most end
  local o = place.object
  return {
    object = { o[1] + right, o[2] - math.sin(up) * high + math.cos(up) * away, o[3] + math.cos(up) * high + math.sin(up) * away }, rot = place.rot,
    cam = place.cam, pitch = place.pitch, fov = math.max(1.0, math.deg(2 * math.atan(open))), distance = d + away,
  }
end
