-- SR Tweak Menu (Saints Row 2) - jumping, swimming, how cars ride, and paint.
-- The jump height is the game's own multiplier (the one its Low Gravity
-- cheat uses); cars are changed on their live Havok vehicle (springs,
-- dampers), so cars already on the road change too; paint goes through the
-- calls the paint shop's live preview makes. Addresses and conventions were
-- read in the game's code; every value is put back when a row goes off.

local G = require("game")
local read_u8, read_u32, read_f32 = wml.read_u8, wml.read_u32, wml.read_f32
local write_f32 = wml.write_f32

local P = {}
local F

-- ---------------------------------------------------------------- jumping and swimming
local JUMP = 0x027A6A58   -- f32: jump height x this (0 = the game's own 0.85 m); zeroed on every load
local SWIM = 0x00EB7D3C   -- f32: fast swimming speed, m/s (4.5)
local jump_written = false
local swim_own

local function jump_frame()
  local j = 1.0
  if F.enabled then
    j = (F.items.jump_height.v or 0.85) / 0.85
    if F.items.jump.v then j = j * (F.items.jump_boost.v or 1) end
    -- The game jumps to a set height whatever the gravity, so the Gravity row has to raise (or lower) it: the same
    -- push against half the pull goes twice as high. Not on top of the low gravity cheat, which sets its own.
    local g = F.items.gravity and F.items.gravity.v or 1
    if g > 0 and not F.on("low_gravity") then j = j / g end
  end
  if math.abs(j - 1.0) > 1e-3 then write_f32(JUMP, j); jump_written = true
  elseif jump_written then
    jump_written = false
    if not F.on("low_gravity") then write_f32(JUMP, 0) end   -- (the cheat keeps its own)
  end
end

-- ---------------------------------------------------------------- cars on the road
-- Every live car: its Havok vehicle instance (veh+0x53C, cars only).
local function each_car(fn)
  for i = 0, 0xFFF do
    local o = read_u32(0x02149C64 + i * 16)
    if o ~= 0 and read_u32(o + 0x4C) == 5 and (read_u32(o + 0x44) & 0xFFF) == i and read_u8(o + 0x84D8) == 1 then
      local inst = read_u32(o + 0x53C)
      if inst ~= 0 then fn(o, inst) end
    end
  end
end
-- Bouncy cars: whenever a car stands on the ground it is thrown up again, as SR1's row does with its upward pull. The
-- speed is written into the car's body (Havok's rigid body, instance + 0x18). In the air a car falls with gravity; one
-- that doesn't is on its wheels. Nothing has to be put back: switched off, the cars land and drive on.
local BODY_SPEED = 0x1A0   -- 3 floats, m/s
-- A car that stands still for a while is put to sleep: it keeps a speed that's written, but doesn't move. The game wakes
-- a body with this before it gives one a push (0x006FCA3A: the body is in esi).
local BODY_WAKE = 0x00D58FF0
local seen, live_cars, listed = {}, {}, -1
local function bounce_frame(strength)
  local now = os.clock()
  if now - listed > 0.25 or now < listed then
    listed, live_cars = now, {}
    each_car(function(o) live_cars[#live_cars + 1] = { o, read_u32(o + 0x44) } end)
    for h, c in pairs(seen) do if now - c.t > 2 then seen[h] = nil end end
  end
  local g = read_u32(0x02527D94)
  local pull = g ~= 0 and math.abs(read_f32(g + 0x14)) or 9.8
  local push = (0.5 + 0.1 * strength) * math.sqrt(math.max(0.1, math.min(2, pull / 9.8)))
  for _, e in ipairs(live_cars) do
    local o, h = e[1], e[2]
    if read_u32(0x02149C64 + (h & 0xFFF) * 16) == o and read_u32(o + 0x44) == h then
      local inst = read_u32(o + 0x53C)
      local body = inst ~= 0 and read_u32(inst + 0x18) or 0
      -- (not one that lies on its side or roof, nor a wreck)
      if body ~= 0 and read_f32(o + 0x30) > 0.7 and read_u32(o + 0x8C28) > 0 and read_u32(o + 0x8C28) < 0x80000000 then
        local vy, c = read_f32(body + BODY_SPEED + 4), seen[h]
        if not c then seen[h] = { t = now, vy = vy, up = 0 }
        elseif now < c.up then      -- (kept up for a moment: a car that is being driven is held to the road and loses a single push)
          c.t, c.vy = now, math.max(vy, push)
          if vy < push then write_f32(body + BODY_SPEED + 4, push) end
        elseif now - c.t >= 0.08 then
          local a = (vy - c.vy) / (now - c.t)
          c.t, c.vy = now, vy
          if a > -0.4 * pull and vy < 1.5 then
            wml.callx(BODY_WAKE, { esi = body, ecx = body })
            write_f32(body + BODY_SPEED + 4, push); c.vy, c.up = push, now + 0.12
          end
        end
      end
    end
  end
end
-- The places a row changes in one car. Less stiff: spin damping (normal, in collisions) and the chassis' angular damping.
local PLACES = {
  soft_spin = function(inst, add)
    local D = read_u32(inst + 0x44)
    if D ~= 0 then add(D + 0x08); add(D + 0x0C) end
    local C = read_u32(inst + 0x18)
    if C ~= 0 then add(C + 0x188) end
  end,
}
-- Kept per key: address -> { the game's value, what we wrote }. Cars come and go, and the game uses a gone car's memory
-- for other things: only places a car on the road holds right now, and that still have our value, are ever put back.
local kept = {}
local function live(key)
  local at = {}
  each_car(function(_, inst) PLACES[key](inst, function(addr) at[addr] = true end) end)
  return at
end
local function scale(key, factor)
  local old, new = kept[key] or {}, {}
  for addr in pairs(live(key)) do
    local now, e = read_f32(addr), old[addr]
    if not (e and e[2] == now) then
      write_f32(addr, now * factor)
      e = { now, read_f32(addr) }
    end
    new[addr] = e
  end
  kept[key] = new   -- (cars that are gone are forgotten)
end
local function restore(key)
  local old = kept[key]
  kept[key] = nil
  if not old then return end
  for addr in pairs(live(key)) do
    local e = old[addr]
    if e and read_f32(addr) == e[2] then write_f32(addr, e[1]) end
  end
end

-- ---------------------------------------------------------------- paint
local PAINT_SLOT, PAINT_COLOUR, PAINT_INSTALL, PAINT_SET = 0x00ACA360, 0x00AC9F40, 0x00AC7AE0, 0x00AC7C60
local function vehicle(p)
  local h = G.vehicle_handle(p)
  if not h then return nil end
  local veh = read_u32(0x02149C64 + (h & 0xFFF) * 16)
  if veh == 0 or read_u32(veh + 0x44) ~= h then return nil end
  return veh
end
-- The component the model paints `slot_name` ("Body Color1" primary, "Body Color2" secondary) with. Not every model has
-- its paint under those names or in the slot's first component: then the model's own paint slots (kind + 8 = 1) are
-- taken in their order. Returns nil and why if there is none.
local function takes_paint(entry)
  local comps, n = read_u32(entry + 8), read_u8(entry + 0xC)
  if comps == 0 then return nil end
  for k = 0, math.min(n, 128) - 1 do
    if read_u8(comps + k * 0x38 + 0x10) ~= 0 then return comps + k * 0x38 end
  end
end
local function paint_component(veh, slot_name)
  local info = read_u32(veh + 0x84E4)
  local T = info ~= 0 and read_u32(info + 0x78) or 0
  if T == 0 or read_u8(info + 0x7C) ~= 1 then return nil, "This vehicle's paint isn't loaded: try again in a moment" end
  local n, arr = read_u32(T), read_u32(T + 4)
  if n > 200 or arr == 0 then return nil, "This vehicle takes no paint" end
  local st = wml.callx(PAINT_SLOT, { ecx = wml.buffer(11, slot_name) })
  if st ~= 0 then
    for i = 0, n - 1 do
      if read_u32(arr + i * 16) == st then
        local comp = takes_paint(arr + i * 16)
        if comp then return comp end
      end
    end
  end
  local list = {}
  for i = 0, n - 1 do
    local kind = read_u32(arr + i * 16)
    local comp = kind ~= 0 and read_u32(kind + 8) == 1 and takes_paint(arr + i * 16)
    if comp then list[#list + 1] = comp end
  end
  local comp = list[slot_name == "Body Color2" and 2 or 1]
  if comp then return comp end
  return nil, #list > 0 and "This vehicle has only one color" or "This vehicle takes no paint"
end
function P.paintable(veh) return paint_component(veh, "Body Color1") end   -- (nil and why, for tests)
local function paint(p, slot_name, colour)
  local veh = vehicle(p)
  if not veh then return "Get in a vehicle first" end
  if read_u8(veh + 0x84D8) ~= 1 then return "Only cars can be painted" end
  local inst = read_u32(veh + 0x84D4)
  local comp, why = paint_component(veh, slot_name)
  if inst == 0 or not comp then return why or "This vehicle takes no paint" end
  local col = wml.callx(PAINT_COLOUR, { eax = wml.buffer(12, colour) })
  if col == 0 then return "The game doesn't know " .. colour end
  wml.call(PAINT_INSTALL, inst, comp, 0)
  wml.call(PAINT_SET, inst, comp, 0, col)
end

-- ---------------------------------------------------------------- car customization
-- The live editor fits parts directly on the current vehicle.
local VEHICLE_CUSTOMIZE = require("vehicle_customize")

-- ---------------------------------------------------------------- rows
function P.setup(features)
  F = features
  local fmtx = F.fmtx

  F.add_rows("Player", nil, {
    { id = "jump", label = "High jump", kind = "toggle", needs = "none", v = wml.setting("high_jump", false),
      help = "Jump higher. Set the height below." },
    { id = "jump_boost", label = "High jump boost", kind = "value", needs = "none", default = 1.0, min = 1, max = 10, step = 0.5, fmt = fmtx,
      oneshot = true, v = wml.setting("jump_multiplier", 4.0), help = "How many times higher High jump takes you." },
    { id = "jump_height", label = "Game jump height", kind = "value", needs = "none", default = 0.85, min = 0.2, max = 6, step = 0.05,
      fmt = function(v) return string.format("%.2f m", v) end, oneshot = true,
      help = "The game's own jump height (0.85 m)." },
    { id = "swim_speed", label = "Swim speed", kind = "value", needs = "none", default = 4.5, min = 1, max = 40, step = 0.5,
      fmt = function(v) return string.format("%.1f", v) end,
      help = "How fast you swim when you swim fast (game: 4.5).",
      update = function(ctx, p, v, it) swim_own = swim_own or read_f32(SWIM); write_f32(SWIM, it.v) end,
      off = function() if swim_own then write_f32(SWIM, swim_own); swim_own = nil end end },
  })

  F.add_rows("Vehicles", nil, {
    { id = "bouncy_cars", label = "Bouncy cars", kind = "toggle", needs = "none", v = wml.setting("bouncy_cars", false),
      help = "Every car on the road hops along, yours too.",
      update = function()
        bounce_frame(F.items.bounce_strength.v or 25)
      end,
      off = function() seen, live_cars, listed = {}, {}, -1 end },
    { id = "bounce_strength", label = "Bounce strength", kind = "value", needs = "none", default = 25, min = 5, max = 60, step = 5,
      fmt = F.fmtint, oneshot = true, hidden = function() return not F.items.bouncy_cars.v end,
      help = "How high the cars hop." },
    { id = "soft_spin", label = "Less stiff cars", kind = "toggle", needs = "none", v = wml.setting("less_stiff_cars", false),
      help = "Cars turn, slide and spin more freely: their spin damping is cut.",
      update = function()
        if F.tick % 30 ~= 0 then return end
        scale("soft_spin", F.items.spin_damping.v or 0.2)
      end,
      off = function() restore("soft_spin") end },
    { id = "spin_damping", label = "Spin damping", kind = "value", needs = "none", default = 0.2, min = 0, max = 0.9, step = 0.1,
      fmt = fmtx, oneshot = true, hidden = function() return not F.items.soft_spin.v end,
      help = "How much of the game's spin damping cars keep (0.5 = half, 0 = none).",
      change = function() restore("soft_spin") end },
  })

  local COLOURS = F.data("vehicle_colors")
  local colour_items = {}
  for _, c in ipairs(COLOURS) do colour_items[#colour_items + 1] = { c[1], c[1] } end
  F.add_rows("Vehicles", nil, {
    { id = "vehicle_custom", label = "Customize Vehicle", kind = "page", needs = "vehicle", noresume = true,
      help = "Preview and fit parts on your parked vehicle. Use the sticks or I/J/K/L to orbit and the triggers or Z/X to zoom.",
      open = function(ctx, p) return VEHICLE_CUSTOMIZE.page(F, p) end },
    { id = "vehicle_presets", label = "Vehicle Presets", kind = "page", needs = "vehicle",
      help = "Save this vehicle's parts and paint in a slot, and fit them again on any vehicle of the same model.",
      open = function(ctx, p) return VEHICLE_CUSTOMIZE.presets_page(p) end },
    { id = "paint", label = "Paint vehicle", kind = "list", needs = "vehicle", items = colour_items, nosave = true,
      help = "Left/Right to choose (Shift: 10 at a time), Enter to apply.",
      run = function(ctx, p, v, it) return paint(p, "Body Color1", it.items[it.v][1]) or ("Painted " .. it.items[it.v][2]) end },
    { id = "paint2", label = "Secondary color", kind = "list", needs = "vehicle", items = colour_items, nosave = true,
      help = "Left/Right to choose (Shift: 10 at a time), Enter to apply.",
      run = function(ctx, p, v, it) return paint(p, "Body Color2", it.items[it.v][1]) or ("Secondary: " .. it.items[it.v][2]) end },
  })
end

function P.after_update(p) jump_frame() end

return P
