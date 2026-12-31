local root = "C:/Users/User/Documents/Codex/2026-11-09/x20/work/finish-all/voice-custom/SRTweakMenu/"
local p, owner, actor, streaming, skin = 0x1000, 0x2000, 44, true, 2
local values, queries = {}, {}
local function key(set, id) return set .. ":" .. type(id) .. ":" .. tostring(id) end
local env = setmetatable({}, { __index = _G })
env._G = env
env.pcu_is_streaming_done = function() return streaming end
env.pcr_report_avail_morphs = function(set, callback)
  assert(set == "eyes")
  for id = 0, 69 do env[callback](id, id == 0 and 0xF7F3336C or id == 1 and 0x90BC7FFD or nil, id == 0 and "skull top width" or id == 2 and "eyeballs spacing" or nil, 0.5, false) end
end
env.pcr_get_morph_value = function(set, id)
  queries[#queries + 1] = { set, id }
  local value = values[key(set,id)]
  return value == nil and 0.5 or value
end
env.pcr_apply_morph_value = function(set, id, value) values[key(set,id)] = value end
env.pcr_report_skin_colors = function(callback)
  for id = 0, 35 do env[callback](id, 123, nil, "Skin " .. id, id == skin) end
end
env.pcr_change_skin_color = function(id) skin = id end
local G = { player = function() return p end, playing = function() return true end }
G.vint = function(code)
  local results = {}
  env.tweak_out = function(...)
    local args = table.pack(...)
    for i = 1, args.n do results[#results + 1] = args[i] end
  end
  local f = assert(load(code, "native bridge", "t", env))
  f()
  assert(#results <= 128, "bridge result cap exceeded")
  return true, table.unpack(results)
end
package.loaded.game = G
wml = { read_u32 = function(address)
  if address == p + 0x13B0 then return owner end
  if address == p + 0x44 then return actor end
  return 0
end, read_u8 = function() return 0 end }
local B = dofile(root .. "face_body.lua")
local face = B.morph_page(p, "eyes", "Eyes")
assert(type(face) == "table" and #face.rows == 70, "numeric morph IDs or batched catalog lost")
assert(face.rows[1].label == "Crown Width" and face.rows[2].label == "Skull Top Width" and face.rows[3].label == "Eyeball Spacing" and face.rows[70].label == "Control 70")
assert(queries[1][2] == 0 and queries[70][2] == 69, "numeric IDs coerced to strings")
face.rows[1].v = 25 face.rows[1].change(nil,nil,nil,face.rows[1])
assert(values[key("eyes",0)] == 0.25 and face.dirty())
face.back()
assert(values[key("eyes",0)] == 0.5, "numeric ID zero rollback failed")
face.rows[70].v = 80 face.rows[70].change(nil,nil,nil,face.rows[70])
assert(face.accept() == nil and not face.dirty()) face.back()
assert(values[key("eyes",69)] == 0.8, "accepted changes rolled back")
local body = B.type_page(p)
assert(#body.rows == 5 and body.rows[1].label == "Gender" and body.rows[5].label == "Skin Color")
body.rows[1].v = 30 body.rows[1].change(nil,nil,nil,body.rows[1])
body.rows[2].v = 70 body.rows[2].change(nil,nil,nil,body.rows[2])
assert(values[key("global gender","body gender")] == 0.3)
assert(values[key("global body","body fat")] == 0.7)
body.back()
assert(values[key("global gender","body gender")] == 0.5 and values[key("global body","body fat")] == 0.5)
local page = B.skin_page(p)
assert(#page.rows == 36 and page.cursor == 3)
streaming = false page.rows[36].hover()
assert(skin == 2 and page.dirty())
streaming = true B.update(p)
assert(skin == 35, "pending skin preview was not retried")
page.back() assert(skin == 2, "skin rollback failed")
page = B.skin_page(p) page.rows[1].hover()
assert(skin == 0 and page.accept() == nil and not page.dirty())
page.back() assert(skin == 0, "accepted skin color rolled back")
face = B.morph_page(p,"eyes","Eyes")
face.rows[1].v = 90 face.rows[1].change(nil,nil,nil,face.rows[1])
streaming = false face.back() actor = actor + 1
streaming = true B.update(p)
assert(values[key("eyes",0)] == 0.9, "stale actor restoration wrote to replacement")
print("PASS: numeric IDs 0..69, catalog batches, slider apply/save/discard, mixed body sets, 36 skin previews/save/discard, streaming retry, actor-generation guard")
