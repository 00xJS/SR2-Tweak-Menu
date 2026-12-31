-- Use the same native melee-move start and state transition as 0x97EDCA.
-- Avoid the NPC kind-5 wrapper: it constructs an elevated lunge endpoint.
local G = require("game")
local K = { button = 0x0100 }
local START, STATE = 0x0097EA80, 0x00960A80
local TABLE = 0x0215FEF8
local last_said
local function say(s)
  if s ~= last_said then wml.log("kick: " .. s) last_said = s end
end
function K.available(p)
  return G.playing(p) and wml.read_u32(0x0097EB90) == 0x533CEC83
end
-- Retained for main.lua compatibility. Never cancel another input's grab.
function K.watch(p)
  if K.combo and (p == 0 or K.combo.player ~= p
      or wml.read_u32(p + 0x44) ~= K.combo.actor) then K.combo = nil end
end
function K.release()
  K.combo = nil
  if wml.sr1_kick then wml.sr1_kick(false) end
end
local function move(p, slot)
  local style = wml.read_u32(p + 0x10BC)
  if style > 3 then return nil end
  local id = wml.read_u8(TABLE + style * 48 + slot)
  if id == 0xFF then return nil end
  return id
end
local function start(p, target, id, kind)
  if not id then return false end
  -- Native punches use this zero sentinel before START, not after STATE.
  -- No frame can process the NPC's elevated lunge endpoint.
  wml.write_u32(p + 0xB2C, 0)
  wml.write_u32(p + 0xB30, 0)
  wml.write_u32(p + 0xB34, 0)
  if (wml.callx(START, { esi = p, edi = target }, id) & 0xFF) == 0 then return false end
  wml.write_u32(p + 0xB20, kind)
  wml.callx(STATE, { esi = p }, 1, 0)
  return true
end
function K.try(p)
  if not K.available(p) or wml.read_u32(p + 0x18D4) ~= 0
    or wml.read_u8(p + 0x595) ~= 0 or wml.read_u8(p + 0x590) == 2
    or wml.read_u32(p + 0x5E0) == 0 then return false end
  local _, ready = G.lua("tweak_out(not character_is_dead(LOCAL_PLAYER) and not character_is_ragdolled(LOCAL_PLAYER))")
  if ready ~= true then return false end
  if (wml.callx(0x00977CB0, { esi = p }) & 0xFF) == 0 then return false end
  local sprint = wml.callx(0x006EF510, {}, wml.buffer(14, "sprint"))
  if sprint ~= 0xFFFFFFFF and wml.read_u32(p + 0x1130) == sprint then return false end
  local lock = wml.read_u32(p + 0xAF4)
  if lock == 0xFFFFFFFF then wml.write_u32(p + 0xAF4, 0) end
  local ok, target = pcall(wml.callx, 0x00974FB0, {}, p)
  if lock == 0xFFFFFFFF then wml.write_u32(p + 0xAF4, lock) end
  if not ok then say(tostring(target)) return false end
  local prone = target ~= 0 and target ~= p and wml.read_u32(target + 0x4C) == 1
    and (wml.callx(0x009777C0, { eax = target, ecx = p }) & 0xFF) ~= 0
  if prone then
    local actor, victim = wml.read_u32(p + 0x44), wml.read_u32(target + 0x44)
    local combo, now = K.combo, os.clock()
    local count = combo and combo.player == p and combo.actor == actor
      and combo.target == target and combo.victim == victim and now - combo.at < 3
      and combo.count + 1 or 1
    -- Style-table slots 7/8/9 are short/medium/long prone kicks.
    local id = move(p, count >= 3 and 9 or 7)
    if not start(p, target, id, 2) then return false end
    K.combo = { player = p, actor = actor,
      target = target, victim = victim, at = now, count = count }
    if count >= 3 then K.combo = nil end
    say(count >= 3 and "prone kick (long, third strike)" or "prone kick")
    return true
  end
  K.combo = nil
  -- EDI=0 supplies no victim to the native move starter, so this strike
  -- cannot become a paired grapple. Slot 2 is the style's standing kick.
  if not wml.sr1_kick then say("SR1 kick import host unavailable") return false end
  local ok, why = wml.sr1_kick(true, p)
  if not ok then say(why or "SR1 kick import unavailable") return false end
  local result = start(p, 0, move(p, 2), 5)
  if result then say("kick") end
  return result
end
return K


