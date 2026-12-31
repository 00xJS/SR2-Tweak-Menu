package.path='work/finish-all/upstream/SRTweakMenu/?.lua;'..package.path
local mem,calls={},{}
local p,car,h=0x10000,0x20000,0x1002
local G={player=function()return p end,in_cutscene=function()return false end,vehicle_handle=function()return h end}
package.loaded.game=G
wml={read_u32=function(a)return mem[a] or 0 end,call=function(...)calls[#calls+1]={...}end}
mem[p+0x44]=0x1001;mem[0x2149C64+32]=car;mem[car+0x44]=h;mem[car+0x4C]=5;mem[car+0x84D4]=33;mem[car+0x84E4]=44;mem[0xAB0D60]=0x83EC8B55
local V=require('vehicle_customize');local session={p=p,actor=0x1001,vehicle=car,handle=h,instance=33,info=44}
assert(V.hold(session) and calls[1][1]==0xAB0D60 and calls[1][2]==h and calls[1][3]==1)
mem[car+0x44]=0x2002;assert(not V.hold(session) and #calls==1,'recycled vehicle must not be stopped')
print('PASS native vehicle hold: current handle, native stop/immediate arguments, recycled handle rejection')
