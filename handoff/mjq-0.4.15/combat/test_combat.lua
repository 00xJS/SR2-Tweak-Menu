local root = arg[0]:match("^(.*)[/\\]") or "."
package.path = root .. "/?.lua;" .. package.path
local P,T=0x1000,0x5000
local mem, calls={},{}
local prone, accepted, sprint=false,true,false
mem[P+0x5E0]=0x8000; mem[P+0x44]=100; mem[T+0x44]=200
mem[T+0x4C]=1; mem[0x0097EB90]=0x533CEC83
for i=0,20 do mem[0x0215FEF8+i]=i end
local routed=false
wml={ sr1_kick=function(on,p) routed=on return true end, read_u32=function(a)return mem[a] or 0 end, read_u8=function(a)return mem[a] or 0 end,
 write_u32=function(a,v)mem[a]=v end, log=function()end, buffer=function()return 1 end,
 callx=function(a,r,...)
 local args={...}; calls[#calls+1]={a=a,r=r,args=args}
 if a==0x00977CB0 then return 1 end
 if a==0x006EF510 then return sprint and 10 or 0xFFFFFFFF end
 if a==0x00974FB0 then return prone and T or 0 end
 if a==0x009777C0 then return prone and 1 or 0 end
 if a==0x0097EA80 then return accepted and 1 or 0 end
 return 0 end }
package.preload.game=function()return {playing=function()return true end,lua=function()return true,true end}end
local K=require("prone_kick")
assert(K.try(P) and routed); local start=calls[#calls-1]
assert(start.a==0x0097EA80 and start.r.edi==0 and start.args[1]==2)
assert(mem[P+0xB2C]==0 and mem[P+0xB30]==0 and mem[P+0xB34]==0)
mem[P+0x590]=2; local n=#calls; K.watch(P); assert(#calls==n)
assert(not K.try(P)); mem[P+0x590]=0
sprint=true; mem[P+0x1130]=10; assert(not K.try(P)); sprint=false
prone=true; assert(K.try(P)); assert(K.combo.count==1)
accepted=false; assert(not K.try(P)); assert(K.combo.count==1)
accepted=true; assert(K.try(P)); assert(K.combo.count==2)
assert(K.try(P)); assert(calls[#calls-1].args[1]==9 and K.combo==nil)
assert(K.try(P)); mem[T+0x44]=201; assert(K.try(P)); assert(K.combo.count==1)
K.release(); assert(not routed and K.combo==nil)
prone=false
local route=wml.sr1_kick; wml.sr1_kick=nil; assert(not K.try(P))
wml.sr1_kick=function()return false, "data unavailable" end; assert(not K.try(P))
wml.sr1_kick=route
print("PASS: native start, stationary sentinel, Y grab preserved, sprint rejected, success-only combo, third long, recycled target reset")


