-- SR Tweak Menu (Saints Row 2) - Christmas snow, made as on Saints Row 1:
-- the game's own rain falls slowly with flakes for drops, and the ground
-- pictures of the loaded city are turned white. All of it is in memory only
-- and is put back when it's switched off.
--
-- Rain (rain.xtbl, read by 0x004CD230): a table of levels, 64 bytes each,
-- by how hard it rains (+0). A level has three cones round the camera at +4,
-- +24 and +44: speed, picture scale, drop length, opacity, picture.
-- Pictures: a table of 12 bytes each: name, the loaded entry, ... An entry
-- (48 bytes) has its size at +4 / +6, its kind at +8, flags at +18, the next loaded copy at +32
-- (a ring) and its Direct3D texture at +44. The host does the drawing in
-- them (wml.snow, host/snow_host.h).

local G = require("game")
local TEX = require("snow_textures")
local M = {}
local read_u16, read_u32, read_f32, write_u32, write_f32 = wml.read_u16, wml.read_u32, wml.read_f32, wml.write_u32, wml.write_f32

local A = {
  RAIN_COUNT = 0x02526D8C, RAIN_TABLE = 0x02526D90,
  RAIN_HELD = 0x02526D78, RAIN_HOLD = 0x02526D7C,     -- u8: use this density, whatever the weather says
  SPLASHES = { 0x00F99904, 0x00F99908 },              -- the effects rain makes on the ground and round you
  PICTURES = 0x02348908, PICTURE_TABLE = 0x0234890C,
  FORCED = 0x02526E14,                                -- the weather set_weather holds, 0 when the game picks its own
  ZERO = 0x00DD2750,                                  -- a 0.0 among the game's constants
}
M.A = A
-- Where the game's sound reads how hard it rains: `at` holds the address it reads.
local HEARD = { { 0x0047393A, "\xD9\x05" }, { 0x0047444A, "\xD9\x05" }, { 0x0047725E, "\xD8\x1D" },
  -- and where people ask whether it rains (over 0.25: umbrellas up, running for a roof)
  { 0x00435A4F, "\xD8\x1D" }, { 0x00913EEC, "\xD8\x1D" }, { 0x009365F8, "\xD8\x1D" }, { 0x00943BB7, "\xD8\x1D" } }
local RAIN_NOW = 0x02526D74

local function ptr(a) return a >= 0x10000 and a < 0xFFFF0000 and a & 3 == 0 end
local function log(fmt, ...) wml.log("snow: " .. string.format(fmt, ...)) end

-- ---------------------------------------------------------------- which pictures lie on the ground
local KNOWN = {}
for kind, w in pairs({ FULL = 1.0, PART = 0.6, DECAL = 0.8 }) do
  for n in TEX[kind]:gmatch("%S+") do KNOWN[n] = w end
end
local YES = { "asphalt", "blacktop", "concrete_?fl", "street", "road", "xwalk", "crosswalk", "sidewa?l?k", "sidewlk", "cobble", "gravel",
  "_dirt%f[^y]", "^dirt%f[^y]", "gendirt", "grass", "_gs$", "beach", "roof", "shingle", "freeway", "frwy", "pavement", "parking", "_plaza", "^plaza",
  "paver", "_lot", "driveway", "_ter_", "^ter_", "terrain", "runway", "tarmac", "lawn", "mulch", "soil", "snow", "cliff", "rockface" }
local NO = { "wall", "light", "lamp", "sign", "pole", "sewer", "window", "door", "awning", "railing", "fence", "poster", "graf", "tag_", "tunnel",
  "int_", "_int", "interior", "ceil", "carpet", "rug", "broad", "roofund", "roofedge", "barrier", "cone_", "guard", "snowman", "minimap", "map_" }
-- (normal maps, shine and the like aren't colours)
local OTHER = { n = 1, nm = 1, nrm = 1, norm = 1, normal = 1, sp = 1, spec = 1, s = 1, gl = 1, glow = 1, b = 1, bump = 1, refl = 1, env = 1, mask = 1, r = 1 }
-- Seen dark in the snow in the first test: brick and tile walks, parking marks. Their bumps and shine
-- end in 01n / 01s before the kind (_co), and stay.
local ALSO = { "sdwa?lk", "sdwlk", "^al_pave", "groundbrick", "groundtest", "asphault", "^plot_", "parkline", "dirtrock", "dirtgrowth", "woodchips",
  "toppatchsewer", "^sq_redwalk", "^ct_ground" }
local LIGHTER = { "crack", "grime", "stain", "line", "strip", "decal", "dash", "patch", "skid" }
local function any(list, s) for _, p in ipairs(list) do if s:find(p) then return true end end return false end
function M.weight(name)
  name = name:lower()
  local stem, ext = name:match("^(.*)%.([^.]*)$")
  stem, ext = stem or name, ext or ""
  if KNOWN[stem] then return KNOWN[stem] end
  local last = stem:match("_(%a+)%d*$")
  if ext == "tgn" or (last and OTHER[last]) then return 0 end
  local sand = (stem:find("^sand") or stem:find("_sand")) and not stem:find("sandstone") and not stem:find("sandbl")
  if any(ALSO, stem) and not stem:find("%d[ns]_%a+$") and not stem:find("sewer_[ns]_") then return any(LIGHTER, stem) and 0.8 or 1.0 end
  if not (sand or any(YES, stem)) or any(NO, stem) then return 0 end
  return any(LIGHTER, stem) and 0.8 or 1.0
end

-- ---------------------------------------------------------------- white ground
M.LOOK = 400          -- pictures looked at an update
M.CHANGE = 2          -- pictures turned white an update
local weights = {}    -- address of a name -> weight (names stay where they are)
local names = {}      -- the same -> the name itself, to notice when they don't
local done = {}       -- texture -> true, or why not
local at, white, refused = 0, 0, {}
-- The textures of one picture: every loaded copy of it.
local function textures(entry)
  local out, e, n = {}, entry, 0
  while ptr(e) and n < 64 do
    local t = read_u32(e + 0x2C)
    if ptr(t) and read_u16(e + 0x12) & 8 == 0 then out[#out + 1] = t end
    e, n = read_u32(e + 0x20), n + 1
    if e == entry then break end
  end
  return out
end
M.textures = textures
local function each_picture(from, count, fn)
  local n, base = read_u32(A.PICTURES), read_u32(A.PICTURE_TABLE)
  if n == 0 or n > 0x8000 or not ptr(base) then return 0 end
  for i = from, math.min(from + count, n) - 1 do
    local r = base + i * 12
    local name, entry = read_u32(r), read_u32(r + 4)
    if name ~= 0 and ptr(entry) and fn(name, entry, i) == false then return i end
  end
  return from + count >= n and 0 or from + count
end
local function weight_at(name)
  local w = weights[name]
  if not w then
    names[name] = wml.read_string(name, 80)
    w = M.weight(names[name])
    weights[name] = w
  end
  return w
end
local function ground()
  local left = M.CHANGE
  at = each_picture(at, M.LOOK, function(name, entry)
    local w = weight_at(name)
    if w == 0 then return end
    for _, t in ipairs(textures(entry)) do
      if not done[t] then
        if left == 0 then return false end
        local ok, why = wml.snow("white", t, w)
        if ok then left = left - 1 end
        ok = ok or why == "already changed"      -- (counted again after a sweep)
        done[t] = ok and "white" or why
        if ok then white = white + 1
        else refused[why] = (refused[why] or 0) + 1 end
      end
    end
  end)
end
-- (a picture the game has let go of: its address may come to mean another)
local function sweep()
  if wml.snow("sweep") > 0 then done, white, refused = {}, 0, {} end
end
M.ground_on = false
local function ground_off()
  if not M.ground_on then return end
  M.ground_on = false
  log("%d ground pictures put back", wml.snow("back"))
  done, white, refused, at = {}, 0, {}, 0
  M.flakes = nil
end

-- ---------------------------------------------------------------- falling snow
-- Light, Steady, Heavy: how much shows by the number of flakes in the picture and their speed.
-- (The density alone changes next to nothing: it picks a level, and all levels fall as snow.)
M.FALL = {
  { speed = 0.016, scale = 1.0, length = 0.15, opacity = 0.9, flakes = 130 },
  { speed = 0.02, scale = 1.0, length = 0.15, opacity = 1.0, flakes = 420 },
  { speed = 0.032, scale = 1.0, length = 0.15, opacity = 1.0, flakes = 1100 },
}
M.DENSITY = { 0.35, 0.65, 1.0 }
M.amount = 2
local CONES = { 4, 24, 44 }
local kept, splashes, heard
-- What's in the table now is ours if it's what we wrote.
local function rain_table()
  local base, n = read_u32(A.RAIN_TABLE), read_u32(A.RAIN_COUNT)
  if not ptr(base) or n == 0 or n > 64 then return nil end
  return base, n
end
local function fall_on()
  local base, n = rain_table()
  if not base then return false end
  local fall = M.FALL[M.amount] or M.FALL[2]
  if not kept or kept.base ~= base or read_u32(base + 4) ~= kept.first then
    kept = { base = base, n = n, was = {} }
    for i = 0, n - 1 do
      for _, c in ipairs(CONES) do for k = 0, 4 do local a = base + i * 64 + c + k * 4; kept.was[a] = read_u32(a) end end
    end
    local pic = kept.was[base + (n - 1) * 64 + 60]      -- (the levels are in order: the heaviest one's)
    kept.picture = pic
    log("%d levels of rain fall as snow, picture %d", n, pic)
  end
  if kept.fall ~= fall then
    kept.fall = fall
    for i = 0, n - 1 do
      for k, c in ipairs(CONES) do
        local a = base + i * 64 + c
        write_f32(a, fall.speed * (0.85 + 0.15 * k)); write_f32(a + 4, fall.scale)
        write_f32(a + 8, fall.length); write_f32(a + 12, fall.opacity); write_u32(a + 16, kept.picture)
      end
    end
    kept.first = read_u32(base + 4)
  end
  -- The drops' picture becomes flakes (it's loaded with the city's own).
  local h, total = kept.picture, read_u32(A.PICTURES)
  if h < total and ptr(read_u32(A.PICTURE_TABLE)) then
    for _, t in ipairs(textures(read_u32(read_u32(A.PICTURE_TABLE) + h * 12 + 4))) do
      if done[t] ~= fall then
        if done[t] then wml.snow("back", t) end
        local ok, why = wml.snow("flakes", t, fall.flakes)
        ok = ok or why == "already changed"
        if M.flakes ~= (ok or why) then log("flakes: %s", ok and "drawn" or why) end
        done[t], M.flakes = fall, ok or why
      end
    end
  end
  if not splashes then
    splashes = {}
    for i, a in ipairs(A.SPLASHES) do splashes[i] = read_u32(a); write_u32(a, 0xFFFFFFFF) end
  end
  -- Snow makes no sound, and nobody opens an umbrella.
  if not heard then
    heard = {}
    for _, h2 in ipairs(HEARD) do
      local a, same = h2[1], true
      for i = 1, 2 do if wml.read_u8(a + i - 1) ~= h2[2]:byte(i) then same = false end end
      if same and read_u32(a + 2) == RAIN_NOW then wml.patch(a + 2, string.pack("<I4", A.ZERO)); heard[#heard + 1] = a + 2 end
    end
    if #heard < #HEARD then log("rain heard and seen: only %d of %d places are as expected", #heard, #HEARD) end
  end
  return true
end
local function fall_off()
  if kept and read_u32(A.RAIN_TABLE) == kept.base and read_u32(kept.base + 4) == kept.first then
    for a, v in pairs(kept.was) do write_u32(a, v) end
  end
  kept = nil
  if splashes then for i, a in ipairs(A.SPLASHES) do if read_u32(a) == 0xFFFFFFFF then write_u32(a, splashes[i]) end end end
  splashes = nil
  for _, a in ipairs(heard or {}) do if read_u32(a) == A.ZERO then wml.patch(a, string.pack("<I4", RAIN_NOW)) end end
  heard = nil
end

-- ---------------------------------------------------------------- on and off
M.ground = true
local started, tick = false, 0
-- Overcast, unless the World tab picked one or a mission holds its own. The game forgets it when a save is
-- loaded: then the sun came out over the snow, so this is asked again and again.
local function overcast()
  if M.weather() == 1 and read_u32(A.FORCED) == 0 then G.lua("set_weather(5, true)") end
end
function M.start()
  overcast()
  -- (no rain for a moment: splashes that are there end)
  write_f32(A.RAIN_HOLD, 0); wml.write_u8(A.RAIN_HELD, 1)
  started, tick = true, 0
  log("on")
end
function M.stop()
  if not started then return end
  started = false
  fall_off()
  M.ground_on = true
  ground_off()
  wml.write_u8(A.RAIN_HELD, 0)
  if M.weather() == 1 then G.lua("set_weather(-1, false)") end
  log("off")
end
-- Every update while it's switched on and a game is loaded.
function M.update()
  if not started then M.start() end
  tick = tick + 1
  if tick < 5 then return end
  if tick % 15 == 0 then
    sweep()
    fall_on()
    if tick % 60 == 0 then overcast() end
    write_f32(A.RAIN_HOLD, M.DENSITY[M.amount] or 0.65); wml.write_u8(A.RAIN_HELD, 1)
  end
  if M.ground then M.ground_on = true ground() elseif M.ground_on then ground_off() end
end
-- What was found, for the log and the test: names turned white, and big pictures left alone.
function M.report()
  local on, off = {}, {}
  each_picture(0, 0x8000, function(name, entry)
    local w, t = weight_at(name), textures(entry)
    if #t > 0 then
      local line = string.format("%s %dx%d kind %d copies %d: %s", names[name], read_u16(entry + 4), read_u16(entry + 6), read_u16(entry + 8), #t,
        type(done[t[1]]) == "table" and "flakes" or done[t[1]] or "as it was")
      if w > 0 then on[#on + 1] = line else off[#off + 1] = line end
    end
  end)
  table.sort(on); table.sort(off)
  local why = {}
  for k, v in pairs(refused) do why[#why + 1] = v .. " x " .. k end
  return string.format("%d turned white (%s), flakes: %s, %d levels of rain\n== GROUND\n%s\n== LEFT ALONE\n%s\n", white, table.concat(why, ", "),
    tostring(M.flakes), kept and kept.n or 0, table.concat(on, "\n"), table.concat(off, "\n"))
end
function M.state() return { white = white, flakes = M.flakes, started = started } end

-- ---------------------------------------------------------------- menu rows (World, after Weather)
function M.rows(F)
  M.weather = function() return F.items.weather and F.items.weather.v or 1 end
  if not wml.snow then return {} end      -- (a dinput8.dll from before)
  return {
    { id = "christmas_snow", label = "Christmas snow", kind = "toggle", needs = "player",
      help = "Snow falls on a white Stilwater. The ground turns white over a few seconds.",
      update = function()
        M.amount, M.ground = F.items.snow_amount.v, not F.items.snow_air_only.v
        M.update()
      end,
      off = function() M.stop() end },
    { id = "snow_amount", label = "Snowfall", kind = "value", needs = "none", default = 2, min = 1, max = 3, step = 1, oneshot = true,
      fmt = function(v) return ({ "Light", "Steady", "Heavy" })[v] or tostring(v) end,
      help = "How much snow is in the air while Christmas snow is on." },
    { id = "snow_air_only", label = "Snow only in the air", kind = "toggle", needs = "none",
      help = "Christmas snow leaves roads, sidewalks, grass and roofs as they are." },
  }
end
return M
