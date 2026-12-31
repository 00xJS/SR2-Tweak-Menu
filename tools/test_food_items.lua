-- From the repo root: build/lua.exe tools/test_food_items.lua
-- Give item against a fake game: it must send the game's script the right inv_item_add_do call.
package.path = "SRTweakMenu/?.lua"

local sent = {}
wml = {
  log = function() end, mod_folder = ".",
  read_u8 = function() return 0 end, read_u32 = function() return 0 end, read_f32 = function() return 0 end,
  script = function(code) sent[#sent + 1] = code return true end,
}
local G = require("game")
local WEAPONS = require("data.weapons")
local F = { items = {}, fmtint = function(v) return string.format("%d", v) end,
  data = function(name) return name == "weapons" and WEAPONS or {} end }

local rows = require("food_items").rows(F, G)
local by_id = {}
for _, r in ipairs(rows) do
  assert(r.id and not by_id[r.id], "every row has its own id")
  by_id[r.id] = r
  F.items[r.id] = r
  if r.kind == "list" then r.v = r.v or 1 end
end
assert(#rows == 3 and by_id.items and by_id.give_item and by_id.give_item_count)
local page = by_id.items.open(nil, 1)
assert(#page.rows == 2 and page.rows[2].run() == "Given: 1 x PCP" and #sent == 1)
sent = {}
local list = by_id.give_item
for i, e in ipairs(list.items) do if e[1] == "bong" then list.v = i end end
by_id.give_item_count.v = 3
assert(list.run(nil, 1, nil, list) == "Given: 3 x Bong")
assert(#sent == 1 and sent[1] == 'inv_item_add_do("bong", 3, LOCAL_PLAYER, false)', sent[1])
print("food_items: ok")
