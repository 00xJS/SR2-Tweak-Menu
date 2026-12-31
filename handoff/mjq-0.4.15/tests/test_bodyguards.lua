local root = "C:/Users/User/Documents/Codex/2026-11-09/x20/work/finish-all/upstream/SRTweakMenu/"
local mem, dead, calls = {}, {}, {}
local p, cap, playing, reject = 0x10000, 3, true, false
local function read(a) return mem[a] or 0 end
local function set(a,v) mem[a]=v end
local function human(o,h,model)
  set(o+0x44,h) set(o+0x4C,1) set(o+0xD4,model or 0x777)
  set(o+0x111C,1) set(0x02149C64+(h&0xFFF)*16,o)
end
local function call(address,...)
  local a={...} calls[#calls+1]={address,...}
  if address==0x00985630 then return dead[a[1]] and 1 or 0 end
  if address==0x0098EC10 then
    assert(a[3]==0 and a[4]==1,"forced native recruitment bypassed capacity")
    if reject then return 0 end
    set(a[2]+0x2A4,read(a[1]+0x44)) set(a[1]+0xC3C,read(a[1]+0xC3C)+1) return 1
  end
  if address==0x0098F1B0 then
    set(a[2]+0x2A4,0) set(a[1]+0xC3C,math.max(0,read(a[1]+0xC3C)-1)) return 1
  end
  if address==0x00B716E0 then return 0x9990 end
  return 0
end
wml={read_u32=read,read_u8=read,read_f32=function(a) return a==0xE84384 and 0.1 or read(a) end,
  write_u8=set, buffer=function(_,s) return s end,call=call,log=function() end,
  callx=function(address,regs,...)
    local a={...} calls[#calls+1]={address,regs,...}
    if address==0x0098E640 then assert(regs.eax==p) return cap end
    if address==0x00960240 then set(0x02149C64+(read(regs.ecx+0x44)&0xFFF)*16,0) return 1 end
    if address==0x0098F460 then
      assert(regs.edi==p)
      for _,o in ipairs({0x20000,0x30000,0x40000,0x50000}) do
        if read(o+0x2A4)==read(p+0x44) then set(o+0x2A4,0) end
      end
      set(p+0xC3C,0)
    end
    return 0
  end}
package.loaded.game={player=function()return p end,playing=function()return playing end}
human(p,0x1001) set(0x033D630C,4)
local B=dofile(root.."bodyguards.lua")
assert(B.room(p)==3)
cap=0 assert(select(2,B.room(p)):find("locked")) cap=3
local a,b,c,d=0x20000,0x30000,0x40000,0x50000
human(a,0x1002) human(b,0x1003) human(c,0x1004) human(d,0x1005)
dead[a]=true set(a+0x14,1) set(b+0x14,2) set(c+0x14,3) set(d+0x14,4)
set(b+0x2A4,0x3001)
assert(B.recruit(p,{a,b,c,d}):find("Recruited")) assert(read(c+0x2A4)==0x1001)
assert(B.recruit(p,{a,b,c}):find("No living"),"dead/existing/other-party NPC recruited")
reject=true assert(B.recruit(p,{d}):find("couldn't join")) assert(read(d+0x2A4)==0)
assert(B.track(p,d,true,0x777)) assert(B.room(p)==1,"pending guard didn't reserve a slot")
playing=false for i=1,60 do B.update(p) end assert(read(0x02149C64+5*16)==d,"pause timed out pending guard") playing=true
reject=false B.update(p) assert(read(d+0x2A4)==0x1001 and read(p+0xC3C)==2)
local armed=false for _,v in ipairs(calls) do if v[1]==0x00559890 then armed=true end end assert(armed)
set(p+0xC3C,3) assert(select(2,B.room(p)):find("full")) set(p+0xC3C,2)
assert(B.dismiss(p)=="Homies dismissed" and read(p+0xC3C)==0)
assert(B.remove(p)=="Removed 1") assert(read(0x02149C64+4*16)==c,"ambient recruit incorrectly owned/deleted")
human(d,0x1905) assert(B.track(p,d,false,0x777))
assert(B.remove_one(p,0x1905) and read(0x02149C64+5*16)==0,"scene cleanup did not remove its owned actor")
assert(not B.remove_one(p,0x1905),"scene cleanup repeated deletion")
-- Pending joins must not rejoin after dismissal.
human(d,0x2005) reject=true assert(B.track(p,d,true,0x777))
B.dismiss(p) reject=false B.update(p) assert(read(0x02149C64+5*16)==0)
-- A level transition abandons stale ownership; recycled indices remain untouched.
human(d,0x3005) assert(B.track(p,d,false,0x777)) B.update(0)
B.update(p) assert(B.remove(p)=="Removed 0" and read(0x02149C64+5*16)==d)
-- Same handle with a changed model is not still ours.
assert(B.track(p,d,false,0x777)) set(d+0xD4,0x888)
assert(B.remove(p)=="Removed 0" and read(0x02149C64+5*16)==d)
-- A failed bodyguard is cleaned up after bounded native retries.
human(d,0x4005) reject=true assert(B.track(p,d,true,0x777))
for i=1,32 do B.update(p) end assert(read(0x02149C64+5*16)==0)
-- Dead players cannot spawn or recruit; replacement players abandon pending handles.
dead[p]=true assert(select(2,B.room(p)):find("Can't recruit")) dead[p]=false
human(d,0x5005) assert(B.track(p,d,true,0x777)) human(p,0x2001)
B.update(p) assert(B.remove(p)=="Removed 0")
print("PASS: native capacity/physical slots, dead and duplicate recruit filtering, failed native result, reserved pending joins, pause/retry/arming, dismissal cancellation, owned-only removal, level/model/player generation guards, bounded failed-join cleanup")
