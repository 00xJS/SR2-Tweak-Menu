-- SR1 movement is normal registered animation data; selections only route the
-- local player's native gait states to those table definitions.
local M={}
function M.setup(F,G)
  local settings={}
  for _,name in ipairs({"walk","run","sprint","combat_movement"}) do
    settings[#settings+1]={id="sr1_"..name,label="Saints Row 1 "..name,kind="toggle",needs="none",v=false}
  end
  F.register(settings)
  local signature
  local function disable()
    signature=nil
    if type(wml.sr1_gait)=="function" then wml.sr1_gait(false) end
  end
  local function sync(p)
    local mask=0
    for i,row in ipairs(settings) do if row.v then mask=mask+2^(i-1) end end
    if not F.enabled or mask==0 or p==0 or not G.playing(p) or wml.read_u32(p+0x18D4)~=0 then disable();return end
    local actor,owner=wml.read_u32(p+0x44),wml.read_u32(p+0x5E0)
    if owner==0 or owner==0xFFFFFFFF then disable();return end
    local identity=wml.read_u32(owner)
    local token=table.concat({p,actor,owner,identity,mask},":")
    if token==signature then return end
    if type(wml.sr1_gait)~="function" then return "Movement needs the matching menu host" end
    local ok,message=wml.sr1_gait("configure",p,actor,owner,identity,mask)
    if not ok then disable();return message or "Could not apply movement" end
    signature=token
  end
  local function choose(index,enabled,p)
    p=p or G.player()
    if p==0 or not G.playing(p) or wml.read_u32(p+0x18D4)~=0 then return "Movement needs a player on foot" end
    local row=settings[index]
    local prior=row.v
    if index<=2 and enabled then
      local what=index==1 and "walk" or "run"
      if not G.lua('character_set_'..what..'_variant(LOCAL_PLAYER, "default")') then return "Could not restore the native movement state" end
    end
    row.v=enabled;signature=nil
    local why=sync(p)
    if why then row.v=prior;signature=nil;sync(p);return why end
    return enabled and "Saints Row 1 movement applied" or "Default movement restored"
  end
  local walk=assert(F.items.walk_variant,"Movement needs Walk Style")
  local open=walk.open
  walk.open=function(ctx,p,...)
    local pg=open(ctx,p,...)
    if type(pg)~="table" or not pg.rows then return pg end
    for _,r in ipairs(pg.rows) do
      local run=r.run
      if run and r.kind=="action" then
        r.run=function(...)
          local result=run(...)
          -- Stock choices independently restore native walking.
          settings[1].v=false;signature=nil;sync(G.player())
          return result
        end
      end
    end
    table.insert(pg.rows,1,{label="Saints Row 1",kind="action",
      value=function()return settings[1].v and "ON" or nil end,
      help="Apply the original SR1 walking clips, including supported weapon groups.",
      run=function(_,who)return choose(1,true,who or p)end})
    if settings[1].v then pg.cursor=1 elseif pg.cursor then pg.cursor=pg.cursor+1 end
    return pg
  end
  local run=assert(F.items.run_variant)
  local preview={}
  for k,v in pairs(run)do preview[k]=v end
  preview.id=nil;preview.label="Other Run Previews"
  preview.run=function()return "Preview only. Choose Default or Saints Row 1 to change running."end
  local function selection_page(label,index,extra)
    local rows={
      {label="Default",kind="action",run=function(_,p)
        if index==2 then G.lua('character_set_run_variant(LOCAL_PLAYER, "default")')end
        return choose(index,false,p)
      end},
      {label="Saints Row 1",kind="action",run=function(_,p)return choose(index,true,p)end,
       help="Use actual imported SR1 animations through the normal movement system."}
    }
    if extra then rows[#rows+1]=extra end
    return {title=label,rows=rows,cursor=settings[index].v and 2 or 1}
  end
  run.kind,run.label="page","Run Style"
  run.items,run.run,run.change,run.preview_clip=nil,nil,nil,nil
  run.help="Choose normal SR2 or original SR1 running."
  run.open=function()return selection_page("Run Style",2,preview)end
  local sprint={id="sprint_style",label="Sprint Style",kind="page",
    open=function()return selection_page("Sprint Style",3)end}
  local combat={id="combat_movement_style",label="Combat Movement",kind="page",
    help="Choose original SR1 aiming movement. Unsupported weapon directions retain their normal clips.",
    open=function()return selection_page("Combat Movement",4)end}
  F.register({sprint,combat})
  local page=assert(F.items.style_movement)
  local contents=page.open().rows
  contents[#contents+1]=sprint;contents[#contents+1]=combat
  local last_error
  F.after_updates[#F.after_updates+1]=function(p)
    local why=sync(p)
    if why and why~=last_error then wml.log("SR1 movement: "..why)end
    last_error=why
  end
  return settings
end
return M
