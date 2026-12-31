package.path='work/finish-all/upstream/SRTweakMenu/?.lua;'..package.path
local p,mem,enabled,disabled_count,releases=1000,{},0,0,0
local TOKEN=0x02529750
local W={read_u32=function(a)return mem[a] or 0 end,read_u8=function(a)return mem[a] or 0 end,write_u32=function(a,v)mem[a]=v end,callx=function(a,r)assert(a==0x4F5210 and r.edx==mem[TOKEN]);releases=releases+1 end}
mem[p+0x44]=17;mem[0x4F5210]=0x83EC8B55
local G={in_cutscene=function()return false end,player=function()return p end,playing=function()return true end,lua=function(code)
 if code:find('disable',1,true) then disabled_count=disabled_count+1;mem[p+0x1163]=0x20;mem[TOKEN]=100+disabled_count
 else enabled=enabled+1;mem[p+0x1163]=0;mem[TOKEN]=0 end
 return true,true
end}
local c=require('menu_control_guard').new(G,W)
c.update(true);c.update(true);assert(disabled_count==1)
c.update(false);assert(enabled==1 and mem[TOKEN]==0)
mem[p+0x1163]=0x20;mem[TOKEN]=999;c.update(true);c.update(false);assert(enabled==1 and mem[TOKEN]==999,'mission lock preserved')
mem[p+0x1163]=0;mem[TOKEN]=0;c.update(true)
p=2000;mem[p+0x44]=18;c.update(true);assert(releases==1 and enabled==1 and disabled_count==3,'respawn releases only owned token, then holds new actor')
mem[TOKEN]=777;c.update(false);assert(enabled==1 and mem[TOKEN]==777,'foreign replacement token preserved')
print('PASS control guard: repeated updates, close, existing mission lock, destroyed actor/respawn, foreign token')

