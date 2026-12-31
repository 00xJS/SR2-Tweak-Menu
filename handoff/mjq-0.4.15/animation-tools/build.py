from pathlib import Path
import sys,struct,copy,json,hashlib,xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parent
BASE=ROOT.parents[1]
sys.path.insert(0,str(BASE/'parity-all/animation'))
sys.path.insert(0,str(BASE/'major-fixes/animation'))
from source_assets import XboxPack
from convert import convert,rig,source
import pack_index
import pefile
GAME=Path('D:/SteamLibrary/steamapps/common/Saints Row 2')
TABLES=BASE/'major-fixes/animation/tables'
SR1=BASE/'major-fixes/animation/sr1_tables'
OUT=ROOT/'loose';OUT.mkdir(exist_ok=True)
# These are existing executable enums, absent from every stock skeleton table.
ROUTES={'walk':'custom state','run':'run variant 5','sprint':'search walk',
 'walk ready':'sprint left','walk ready back':'sprint right','walk ready left':'sprint back',
 'walk ready right':'ready sprint','run ready':'pimp sprint','run ready back':'attack stand',
 'run ready left':'attack walk','run ready right':'attack run'}
p=pefile.PE(str(GAME/'SR2_pc.exe'));image=p.get_memory_mapped_image();base=p.OPTIONAL_HEADER.ImageBase
enums=[]
for i in range(0x2a4):
 ptr=struct.unpack_from('<I',image,0xe8ee90-base+i*12)[0]-base
 enums.append(image[ptr:image.index(0,ptr)].decode())
assert all(n in enums for n in ROUTES.values())
used=set()
for path in TABLES.glob('*.xtbl'):
 used.update(e.text.lower() for e in ET.parse(path).findall('.//State/ID') if e.text)
assert not any(n.lower() in used for n in ROUTES.values())
def effective(name):
 for pack in ['m_pat.vpp_pc','patch.vpp_pc','common.vpp_pc']:
  if any(n.lower()==name.lower() for n,r in pack_index.entries(GAME/pack)[2]):
   data=pack_index.read(GAME/pack,name)
   assert data==(TABLES/name).read_bytes(),(name,pack,'staged input differs')
   return data,pack
 raise AssertionError(name)
provenance={};targets={}
for name in ['Anim_Files.xtbl','GML1.xtbl','GFL1.xtbl','anim_states.xtbl']:
 data,pack=effective(name);targets[name]=ET.fromstring(data)
 provenance[name]={'pack':pack,'sha256':hashlib.sha256(data).hexdigest()}
src=ET.parse(SR1/'GML1.xtbl');groups={g.findtext('group'):g for g in src.findall('.//Group')}
clips={};mappings=[]
for group,g in groups.items():
 for st in g.findall('States/State'):
  key=st.findtext('ID','').lower()
  if key not in ROUTES:continue
  filename=st.findtext('Animation/Filename').lower();name=Path(filename).stem
  if name in clips:
   def event_list(s):return [(t.findtext('Name'),t.findtext('Frame')) for t in s.findall('Triggers/Trigger')]
   old,new=event_list(clips[name]),event_list(st)
   assert not old or not new or old==new,(name,'nonempty state triggers conflict')
   if new and not old:clips[name]=st
  clips.setdefault(name,st)
  mappings.append((group,key,name))
# SR1's standing kick shares this clip with its medium prone kick. The latter
# owns the original impact/combo triggers in the source table.
kick=next(a for a in groups['Default'].findall('Actions/Action') if a.findtext('ID')=='prone kick med')
clips['gml1_mc_rd_atkpk_b']=kick
pack=XboxPack('D:/SaintsReborn/dist/game/packfiles/preload.vpp_xbox2')
sr=rig(BASE/'parity-all/animation/source/gml1.rig_xbox2','>')
tr=rig(BASE/'parity-all/animation/source/sr2_main_rig.rig_pc','<')
inputs=ROOT/'source';inputs.mkdir(exist_ok=True)
report=[]
animfiles=targets['Anim_Files.xtbl'].find('.//Anim_files')
stockevents={s.findtext('Animation/Filename','').lower():[(t.findtext('Name'),int(t.findtext('Frame'))) for t in s.findall('Triggers/Trigger')] for s in animfiles}
emote_preloads=[]
for entry in animfiles:
 name=entry.findtext('Animation/Filename','').lower()
 if name.startswith(('gml1_bs_sd_taunt_','gml1_bs_sd_comp_')):
  flag=entry.find('Animation/Preload')
  if flag is None:flag=ET.SubElement(entry.find('Animation'),'Preload')
  if (flag.text or '').lower()!='true':emote_preloads.append(name)
  flag.text='True'
aliases=[]
for name,st in clips.items():
 raw=pack.read(name+'.anim_xbox2');path=inputs/(name+'.anim_xbox2');path.write_bytes(raw)
 data=convert(path,sr,tr);(OUT/('sr1_'+name+'.anim_pc')).write_bytes(data)
 entry=ET.SubElement(animfiles,'Anim_file');a=ET.SubElement(entry,'Animation')
 ET.SubElement(a,'Filename').text='sr1_'+name+'.animx';ET.SubElement(a,'Preload').text='True'
 triggers=st.find('Triggers');entry.append(copy.deepcopy(triggers) if triggers is not None else ET.Element('Triggers'))
 for tag in ['IKs','Sounds','Voice_Lines','Props','OldProps']:ET.SubElement(entry,tag)
 frames=source(path)[0]
 events=[(e.findtext('Name'),int(e.findtext('Frame'))) for e in entry.findall('Triggers/Trigger')]
 # The event arena is fixed at3250 entries. Share only proven identical
 # immutable stock arrays; all differing SR1 contact phases remain imported.
 if events and events==stockevents.get(name+'.animx'):
  aliases.append((name,events))
  entry.find('Triggers').clear()
 assert all(frame*2<=frames for event,frame in events),(name,frames,events)
 report.append({'name':name,'source_sha256':hashlib.sha256(raw).hexdigest(),'output_sha256':hashlib.sha256(data).hexdigest(),'frames_60hz':frames,'triggers_30hz':events})
for targetname in ['GML1.xtbl','GFL1.xtbl']:
 root=targets[targetname];container=root.find('.//Groups');tg={g.findtext('group'):g for g in container.findall('Group')}
 for group,key,name in mappings:
  if group not in tg:
   tg[group]=ET.SubElement(container,'Group');ET.SubElement(tg[group],'group').text=group
   ET.SubElement(tg[group],'States');ET.SubElement(tg[group],'Actions')
  states=tg[group].find('States')
  if states is None:states=ET.SubElement(tg[group],'States')
  st=ET.SubElement(states,'State');ET.SubElement(st,'ID').text=ROUTES[key]
  a=ET.SubElement(st,'Animation');ET.SubElement(a,'Filename').text='sr1_'+name+'.animx'
 actions=tg['Default'].find('Actions')
 assert not any(a.findtext('ID','').lower()=='custom action' for a in actions)
 action=ET.SubElement(actions,'Action');ET.SubElement(action,'ID').text='custom action'
 a=ET.SubElement(action,'Animation');ET.SubElement(a,'Filename').text='sr1_gml1_mc_rd_atkpk_b.animx'
state_nodes={s.findtext('Name','').lower():s for s in targets['anim_states.xtbl'].findall('.//State')}
for original,channel in ROUTES.items():
 target=state_nodes.get(channel.lower())
 if target is None:
  target=ET.SubElement(targets['anim_states.xtbl'].find('Table'),'State')
  ET.SubElement(target,'Name').text=channel
 flags=target.find('Anim_Flags')
 if flags is not None:target.remove(flags)
 target.append(copy.deepcopy(state_nodes[original].find('Anim_Flags')))
for name,root in targets.items():
 ET.ElementTree(root).write(OUT/name,encoding='utf-8',xml_declaration=False)
assert len(animfiles)<5600
assert len(targets['Anim_Files.xtbl'].findall('.//Triggers/Trigger'))<=3250
header=['/* Generated exact source-event matches. XML event frames are30Hz. */',
 'typedef struct sg_event_alias {const char *source,*target;unsigned n;const char *names[4];unsigned frames[4];} sg_event_alias;',
 'static const sg_event_alias sg_aliases[]={']
for name,events in aliases:
 header.append('{'+','.join([json.dumps(name+'.anim'),json.dumps('sr1_'+name+'.anim'),str(len(events)),'{'+','.join(json.dumps(n) for n,f in events)+'}','{'+','.join(str(f) for n,f in events)+'}'])+'},')
header+=['};']
(ROOT/'gait_event_aliases.h').write_text('\n'.join(header)+'\n')
manifest={'tables':provenance,'enum_count':len(enums),'routes':{k:{'channel':v,'id':enums.index(v)} for k,v in ROUTES.items()},'clips':report,'mappings':mappings,'file_registration_count':len(animfiles)}
manifest['event_aliases']=aliases
manifest['allocated_event_count']=len(targets['Anim_Files.xtbl'].findall('.//Triggers/Trigger'))
manifest['emote_preload_changes']=emote_preloads
manifest['preload_count']=sum(s.findtext('Animation/Preload','').lower()=='true' for s in animfiles)
assert manifest['preload_count']<4000
(ROOT/'manifest.json').write_text(json.dumps(manifest,indent=2))
print('Converted',len(clips),'actual SR1 clips;',len(mappings),'weapon-group mappings per skeleton;',len(animfiles),'file registrations')

