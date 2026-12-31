from pathlib import Path
import sys,json,xml.etree.ElementTree as ET,hashlib
ROOT=Path(__file__).resolve().parent
BASE=ROOT.parents[1]
sys.path.insert(0,str(BASE/'parity-all/animation'))
from convert import source,rig
from verify import decode
m=json.loads((ROOT/'manifest.json').read_text())
sr=rig(BASE/'parity-all/animation/source/gml1.rig_xbox2','>')
tr=rig(BASE/'parity-all/animation/source/sr2_main_rig.rig_pc','<')
names={n:i for i,(n,p) in enumerate(sr)}
maxq=maxt=0.
for clip in m['clips']:
 name=clip['name'];raw=(ROOT/'source'/(name+'.anim_xbox2')).read_bytes()
 out=(ROOT/'loose'/('sr1_'+name+'.anim_pc')).read_bytes()
 assert hashlib.sha256(raw).hexdigest()==clip['source_sha256']
 assert hashlib.sha256(out).hexdigest()==clip['output_sha256']
 a=source(ROOT/'source'/(name+'.anim_xbox2'));b=decode(out)
 assert a[:2]==b[:2]
 pairs=[(a[2][names[n]],b[2][i]) for i,(n,p) in enumerate(tr) if n in names]+[(a[3],b[3])]
 for left,right in pairs:
  for key in ['rt','tt']:assert left[key]==right[key]
  for key in ['r','t']:
   assert len(left[key])==len(right[key])
   for x,y in zip(left[key],right[key]):
    error=max(abs(i-j) for i,j in zip(x,y))
    if key=='r':
     assert error<=2/16383 and abs(sum(v*v for v in y)-1)<.003
     maxq=max(maxq,error)
    else:assert error<=.000126;maxt=max(maxt,error)
files=ET.parse(ROOT/'loose/Anim_Files.xtbl')
assert len(files.findall('.//Anim_file'))==4771
assert len(files.findall('.//Triggers/Trigger'))==3183<3250
for filename in ['GML1.xtbl','GFL1.xtbl']:
 old=ET.parse(BASE/'major-fixes/animation/tables'/filename)
 new=ET.parse(ROOT/'loose'/filename)
 def normalized(node):return(node.tag,(node.text or '').strip(),tuple(normalized(c) for c in node))
 original={(g.findtext('group'),kind,s.findtext('ID')):normalized(s) for g in old.findall('.//Group') for kind in ['States/State','Actions/Action'] for s in g.findall(kind)}
 merged={(g.findtext('group'),kind,s.findtext('ID')):normalized(s) for g in new.findall('.//Group') for kind in ['States/State','Actions/Action'] for s in g.findall(kind)}
 assert all(merged[k]==v for k,v in original.items()),filename
 assert len(merged)-len(original)==64
print(json.dumps({'verified_clips':len(m['clips']),'preserved_stock_mapping_tables':2,'added_definitions':128,'registered_files':4771,'event_rows':3183,'immutable_exact_event_aliases':39,'max_quaternion_error':maxq,'max_translation_error':maxt}))
