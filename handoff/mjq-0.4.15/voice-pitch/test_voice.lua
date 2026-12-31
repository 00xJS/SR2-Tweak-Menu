local root="C:/Users/User/Documents/Codex/2026-11-09/x20/work/finish-all/voice-custom/SRTweakMenu/"
local p,actor,channel,handle=0x1000,123,0xEEB8F8,7<<8
local mem={[p+0x13B0]=0x2000,[p+0x44]=actor,[0x1450408]=1,[0x27D83C8]=actor,[0x27D83D0]=handle,[channel]=0,[channel+0xB4]=7,[channel+0xA4]=1}
local value,amount,private,calls=0,0,true,0
wml={read_u32=function(a)return mem[a] or 0 end,read_u8=function()return 0 end,read_f32=function()return value end,
 buffer=function()return 0x4000 end,write_u32=function(a,v)mem[a]=v end,f2u=function(v)return v end,
 callx=function(_,_,v)value=v calls=calls+1 end,
 voice_pitch=function(v,h) amount=v if h then return true,private end return true end}
local G={player=function()return p end,playing=function()return true end,
 vint=function(code)if code:find("current_voice")then return true,0 end return true end}
package.loaded.game=G
local B=dofile(root.."face_body.lua")
local page=B.voice_page({},p)
assert(#page.rows[1].options==6)
local pitch,deep=page.rows[2],page.rows[3]
pitch.v=12 pitch.change(nil,nil,nil,pitch) assert(amount==12 and value==1)
deep.v=50 deep.change(nil,nil,nil,deep) assert(math.abs(amount)<1e-9 and value==0)
pitch.v=0 pitch.change(nil,nil,nil,pitch) assert(amount==-12 and value==-1)
pitch.v=-12 pitch.change(nil,nil,nil,pitch) assert(amount==-12 and value==-1,"combined range escaped octave")
B.enabled=false B.update(p)assert(value==0,"disable did not restore current cue")
B.enabled=true private=false local before=calls B.update(p)assert(calls==before,"stock cue received private-only pitch")
private=true mem[0x27D83C8]=456 before=calls B.update(p)assert(calls==before,"NPC cue pitch changed")
mem[0x27D83C8]=actor mem[channel+0xB4]=8 before=calls B.update(p)assert(calls==before,"recycled generation pitch changed")
print("PASS voice: six voices, semitone/deep scale logarithmic combination, one-octave clamp, active-cue restoration, private-only/NPC/full-generation guards")
