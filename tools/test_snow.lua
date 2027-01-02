-- From the repo root: build/lua.exe tools/test_snow.lua
-- Christmas snow against a made-up game: the rain table, the picture table with loaded copies in a ring,
-- and a host that keeps count. On, a picture unloaded, ground off and on, off: every byte must be back.
package.path = "SRTweakMenu/?.lua"
local mem, sent = {}, {}
local function rd(a, n) local v = 0 for i = n - 1, 0, -1 do v = v << 8 | (mem[a + i] or 0) end return v end
local function wr(a, n, v) for i = 0, n - 1 do mem[a + i] = v & 255; v = v >> 8 end end
local held, refs, drawn = {}, {}, 0
wml = {
  log = function() end, mod_folder = ".",
  read_u8 = function(a) return rd(a, 1) end, read_u16 = function(a) return rd(a, 2) end, read_u32 = function(a) return rd(a, 4) end,
  read_f32 = function(a) return (string.unpack("<f", string.pack("<I4", rd(a, 4)))) end,
  write_u8 = function(a, v) wr(a, 1, v) end, write_u32 = function(a, v) wr(a, 4, v) end,
  write_f32 = function(a, v) wr(a, 4, (string.unpack("<I4", string.pack("<f", v)))) end,
  read_string = function(a, max) local t = {} for i = 0, max - 1 do local c = rd(a + i, 1) if c == 0 then break end t[#t + 1] = string.char(c) end return table.concat(t) end,
  patch = function(a, b) for i = 1, #b do mem[a + i - 1] = b:byte(i) end end,
  script = function(code)
    sent[#sent + 1] = code
    local n = code:match("set_weather%((%-?%d+)")
    if n then wr(0x02526E14, 4, n == "-1" and 0 or 0x400000 + n * 0xD8) end
    return true
  end,
  snow = function(what, t, v)
    if what == "white" or what == "flakes" then
      if held[t] then return nil, "already changed" end
      if refs[t] == "video" then return nil, "only in video memory" end
      assert(refs[t], "a texture that isn't there"); held[t] = what .. (what == "white" and v or ""); drawn = what == "flakes" and v or drawn return true
    end
    local n = 0
    for k in pairs(held) do if what == "back" and (not t or k == t) or what == "sweep" and not refs[k] then held[k] = nil; n = n + 1 end end
    return n
  end,
}
local function str(a, s) for i = 1, #s do mem[a + i - 1] = s:byte(i) end mem[a + #s] = 0 end
local M = require("snow")
local A = M.A
-- rain: three levels
wr(A.RAIN_COUNT, 4, 3); wr(A.RAIN_TABLE, 4, 0x500000)
for i = 0, 2 do
  wml.write_f32(0x500000 + i * 64, (i + 1) / 3)
  for _, c in ipairs({ 4, 24, 44 }) do for k = 0, 3 do wml.write_f32(0x500000 + i * 64 + c + k * 4, 1 + i + k) end wr(0x500000 + i * 64 + c + 16, 4, i) end
end
wr(A.SPLASHES[1], 4, 11); wr(A.SPLASHES[2], 4, 12)
for a, op in pairs({ [0x47393A] = 0x05D9, [0x47444A] = 0x05D9, [0x47725E] = 0x1DD8, [0x435A4F] = 0x1DD8, [0x913EEC] = 0x1DD8, [0x9365F8] = 0x1DD8, [0x943BB7] = 0x1DD8 }) do wr(a, 2, op); wr(a + 2, 4, 0x02526D74) end
-- pictures: 0..2 rain, then the city's
local LIST = { "rain_light.tga", "rain_med.tga", "rain_heavy.tga", "ter_asphalt01_co.tga", "gegrass01_gs.tga", "brick_wall_co.tga", "ter_asphalt01_n.tga", "ter_whitestrp_co.tga", "sr2_sidewalk_co.tga", "unloaded_road_co.tga" }
wr(A.PICTURES, 4, #LIST); wr(A.PICTURE_TABLE, 4, 0x600000)
local tex = {}
for i, n in ipairs(LIST) do
  local e, r = 0x610000 + i * 256, 0x600000 + (i - 1) * 12
  str(0x620000 + i * 128, n); wr(r, 4, 0x620000 + i * 128)
  if n ~= "unloaded_road_co.tga" then
    local copies = i == 4 and 3 or 1
    wr(r + 4, 4, e)
    for c = 0, copies - 1 do
      local t = 0x700000 + i * 4096 + c * 64
      wr(e + c * 48 + 0x20, 4, e + (c + 1) % copies * 48); wr(e + c * 48 + 0x2C, 4, t)
      refs[t] = i == 9 and "video" or true; tex[n .. c] = t
    end
  end
end
local before = {} for a, v in pairs(mem) do before[a] = v end
local F = { items = { weather = { v = 1 } } }
local rows = M.rows(F)
assert(#rows == 3) for _, r in ipairs(rows) do F.items[r.id] = r end
F.items.snow_amount.v = 2
local it = F.items.christmas_snow
local function run(n) for _ = 1, n do it.update() end end
run(4) assert(rd(A.RAIN_HELD, 1) == 1 and wml.read_f32(A.RAIN_HOLD) == 0 and rd(0x500004, 4) == before[0x500004] | before[0x500005] << 8 | before[0x500006] << 16 | before[0x500007] << 24)
run(60)
assert(math.abs(wml.read_f32(A.RAIN_HOLD) - 0.65) < 1e-6)
for i = 0, 2 do for _, c in ipairs({ 4, 24, 44 }) do local a = 0x500000 + i * 64 + c assert(wml.read_f32(a) < 0.03 and rd(a + 16, 4) == 2) end end
assert(held[tex["rain_heavy.tga0"]] == "flakes" and not held[tex["rain_med.tga0"]])
for c = 0, 2 do assert(held[tex["ter_asphalt01_co.tga" .. c]] == "white1.0") end
assert(held[tex["gegrass01_gs.tga0"]] and held[tex["ter_whitestrp_co.tga0"]] == "white0.8")
assert(not held[tex["brick_wall_co.tga0"]] and not held[tex["ter_asphalt01_n.tga0"]] and not held[tex["sr2_sidewalk_co.tga0"]])
assert(rd(0x47393C, 4) == A.ZERO and rd(0x477260, 4) == A.ZERO and rd(A.SPLASHES[1], 4) == 0xFFFFFFFF)
assert(sent[1] == "set_weather(5, true)", sent[1])
assert(M.report():find("5 turned white %(1 x only in video memory%)"), M.report())
-- the game lets one go, and its address comes back as another picture
local gone = tex["gegrass01_gs.tga0"]
refs[gone] = nil; wr(0x610000 + 5 * 256 + 0x2C, 4, 0); run(20) assert(not held[gone])
refs[gone] = true; wr(0x610000 + 6 * 256 + 0x2C, 4, gone); run(60) assert(not held[gone], "a wall turned white")
wr(0x610000 + 6 * 256 + 0x2C, 4, tex["brick_wall_co.tga0"]); wr(0x610000 + 5 * 256 + 0x2C, 4, gone); run(60) assert(held[gone] == "white1.0")
-- ground off: only the flakes stay
F.items.snow_air_only.v = true run(40)
local n = 0 for t, what in pairs(held) do n = n + 1 assert(what == "flakes") end assert(n == 1)
F.items.snow_air_only.v = false F.items.snow_amount.v = 3 run(60) assert(drawn == 1100 and held[tex["rain_heavy.tga0"]] == "flakes" and held[gone] and wml.read_f32(A.RAIN_HOLD) == 1)
-- a save is loaded: the game's own weather is back, ours follows; a mission's or the World tab's stays
local asked = #sent wr(A.FORCED, 4, 0) run(60) assert(#sent == asked + 1 and sent[#sent] == "set_weather(5, true)") run(200) assert(#sent == asked + 1)
wr(A.FORCED, 4, 0) F.items.weather.v = 3 run(120) assert(#sent == asked + 1) F.items.weather.v = 1 run(60)
assert(rd(0x435A51, 4) == A.ZERO and rd(0x943BB9, 4) == A.ZERO)
for n, w in pairs({ ["tt_sdwalkbrick01d_co.tga"] = 1, ["tt_sdwalkbrick01n_co.tga"] = 0, ["ttbricktrmsdwlkd_co.tga"] = 1, ["ter_btoppatchsewer_co.tga"] = 0.8,
  ["ter_btoppatchsewer_n_co.tga"] = 0, ["parklinediag_co.tga"] = 0.8, ["sq_brick_blocks_s.tga"] = 0, ["redbricka01_co.tga"] = 0 }) do
  assert(M.weight(n) == w, n .. " " .. M.weight(n))
end
-- off: all as it was
it.off() assert(not next(held) and sent[#sent] == "set_weather(-1, false)")
wr(A.RAIN_HOLD, 4, 0)
for a, v in pairs(mem) do assert(v == (before[a] or 0), string.format("%08X", a)) end
print("snow: ok")
