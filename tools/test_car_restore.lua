-- Run from the repository root: switching a car row off never writes into the memory of a car that's gone.
package.path = "SRTweakMenu/?.lua;" .. package.path
local mem, writes = {}, {}
local function rd(a) return mem[a] or 0 end
wml = { read_u8 = rd, read_u16 = rd, read_u32 = rd, read_f32 = rd, write_f32 = function(a, v) mem[a] = v; writes[#writes + 1] = a end,
  setting = function(_, d) return d end, log = function() end }
setmetatable(wml, { __index = function() return function() return 0 end end })
local LIST = 0x02149C64
local function car(i, o)
  mem[LIST + i * 16] = o; mem[o + 0x4C] = 5; mem[o + 0x44] = 0x7000 + i; mem[o + 0x84D8] = 1
  mem[o + 0x53C] = o + 0x10000                                   -- instance
  local inst = o + 0x10000
  mem[inst + 0x34] = o + 0x11000; mem[o + 0x11000 + 0x14] = o + 0x12000; mem[o + 0x11000 + 0x18] = 1
  mem[o + 0x12004] = 100; mem[o + 0x12008] = 200
  mem[inst + 0x44] = o + 0x13000; mem[o + 0x13008] = 10; mem[o + 0x1300C] = 20
  mem[inst + 0x18] = o + 0x14000; mem[o + 0x14188] = 30
end
local rows = {}
local F = { tick = 30, enabled = true, items = {}, data = function() return {} end, fmtint = tostring, fmtx = tostring }
function F.on(id) return F.items[id] and F.items[id].v end
function F.add_rows(_, _, list) for _, r in ipairs(list) do rows[r.id] = r; if r.v == nil then r.v = r.default end; F.items[r.id] = r end end
function F.page() return {} end
package.loaded.vehicle_customize = { page = function() end, presets_page = function() end }
require("physics").setup(F)
local A, B, C = 0x10000000, 0x11000000, 0x12000000
for _, id in ipairs({ "soft_spin" }) do
  local first = 0x13008
  car(1, A); car(2, B); car(3, C)
  local own = mem[A + first]
  rows[id].v = true
  rows[id].update()
  assert(mem[A + first] ~= own and mem[B + first] ~= own, id .. " changes cars")
  local scaled = mem[A + first]
  rows[id].update()
  assert(mem[A + first] == scaled, id .. " changes a car once")
  mem[LIST + 16] = 0                       -- car 1 is gone, its memory keeps our value for now
  mem[LIST + 32] = 0; mem[B + first] = 7   -- car 2 is gone, its memory is something else
  mem[C + first] = 55                      -- car 3: the game wrote its own value since
  writes = {}
  rows[id].off()
  assert(mem[A + first] == scaled and mem[B + first] == 7, id .. " left gone cars alone")
  assert(mem[C + first] == 55, id .. " kept the game's newer value")
  for _, a in ipairs(writes) do assert(a >= C, id .. " wrote outside the car that's left") end
  car(1, A); rows[id].update(); rows[id].off()
  assert(mem[A + first] == own, id .. " puts a living car back")
end

-- Bouncy cars: a car on its wheels hops, one in the air, on its roof or wrecked is left alone.
local now = 100
os.clock = function() return now end
local D = 0x13000000
car(3, D); mem[D + 0x30] = 1; mem[D + 0x8C28] = 1000
local VY = D + 0x14000 + 0x1A4
local row = rows.bouncy_cars
local function frames(dt, fall)
  local before = mem[VY]
  for _ = 1, 5 do now = now + dt; if fall then mem[VY] = mem[VY] - 9.8 * dt end; row.update() end
  return before
end
row.v, mem[VY] = true, 0; row.update()
local woken
wml.callx = function(a, r) if a == 0x00D58FF0 then woken = r.esi end return 0 end
frames(0.05); assert(mem[VY] > 1, "a standing car is thrown up")
assert(woken == D + 0x14000, "a sleeping car is woken first")
mem[VY] = 3; frames(0.05, true); assert(mem[VY] < 1, "a falling car isn't pushed: " .. mem[VY])
row.off(); mem[VY], mem[D + 0x30] = 0, -1; frames(0.05); assert(mem[VY] == 0, "not on its roof")
row.off(); mem[D + 0x30], mem[D + 0x8C28] = 1, 0; frames(0.05); assert(mem[VY] == 0, "not a wreck")
row.off(); writes = {}; assert(#writes == 0)
print("car rows restore only cars that are still there")
