"""SR1 v8 Xbox skeletal animation -> SR2 v10 PC. User-owned inputs only."""
from pathlib import Path
import struct
import math
import json
import hashlib

ROOT = Path(__file__).parent
def align(n, a=2): return (n+a-1)&~(a-1)
def signed(n, bits): return (n+(1<<(bits-1)))%(1<<bits)-(1<<(bits-1))
def f32(n): return struct.unpack('f', struct.pack('f', n))[0]

# Native SR1 sub_826F8340. PPC fmadds/fmsubs round only after each operation.
TABLE = [0]*256
for v in range(129):
    square=f32(v*v)
    subtract=f32(v*46.0-f32(square*f32(.30666667222976685)))
    result=int(f32(f32(square*v)*f32(.003215434029698372)+subtract))
    TABLE[127+v]=signed(result,16)
for v in range(1,128): TABLE[127-v]=-TABLE[127+v]

def rig(path, endian):
    d=path.read_bytes(); n,common,virtual,tags=struct.unpack_from(endian+'4I',d,36)
    start=64+n*4; strings=start+n*36+tags*60
    out=[]
    for i in range(n):
        offset=struct.unpack_from(endian+'I',d,start+i*36)[0]+strings
        name=d[offset:d.index(0,offset)].decode('ascii')
        parent=struct.unpack_from(endian+'i',d,start+i*36+28)[0]
        out.append((name,parent))
    return out

def source_block(d, pos, short):
    rk,ro,to,tk,extra0,extra1=struct.unpack_from('>6H',d,pos);pos+=12
    assert not extra0 and not extra1, 'Unsupported weight/scale keys'
    residual=[struct.unpack_from('>4b',d,pos+i*4) for i in range(rk)];pos+=rk*4
    bases=[d[pos+i*4:pos+i*4+4] for i in range(ro)];pos+=ro*4
    def times(count):
        nonlocal pos
        result=list(struct.unpack_from('>'+('H' if short else 'B')*count,d,pos));pos+=count*(2 if short else 1)
        return result
    rt=times(rk);pos=align(pos)
    offsets=[struct.unpack_from('>H3h',d,pos+i*8) for i in range(to)];pos+=to*8
    tr=[struct.unpack_from('>3b',d,pos+i*3) for i in range(tk)];pos+=tk*3
    if short:pos=align(pos)
    tt=times(tk)
    rotations=[]
    for i,key in enumerate(residual):
        base=bases[i*ro//rk]
        rotations.append(tuple(signed(TABLE[b]+k*128,16)/16383 for b,k in zip(base,key)))
    translations=[]; j=0; end=offsets[0][0] if offsets else 0
    for i,key in enumerate(tr):
        while i>=end:
            j+=1;end+=offsets[j][0]
        translations.append(tuple(o/64+k/4000 for o,k in zip(offsets[j][1:],key)))
    return {'r':rotations,'rt':rt,'t':translations,'tt':tt}

def source(path):
    d=path.read_bytes();magic,version,flags=struct.unpack_from('>3I',d)
    assert magic==0x4D494E41 and version==8 and flags&8 and not flags&0x10
    frames=struct.unpack_from('>H',d,12)[0]
    n,controller=struct.unpack_from('>2H',d,28)
    mapping=struct.unpack_from('>'+str(n)+'i',d,72)
    offset=72+n*4
    pointers=struct.unpack_from('>'+str(n+1)+'I',d,offset)
    blocks=[source_block(d,pointers[i],bool(flags&2)) if i>=0 else None for i in mapping]
    return frames,struct.unpack_from('>7f',d,32),blocks,source_block(d,pointers[controller],bool(flags&2))

def encode_rot(q):
    encoded=[];res=[];selector=0
    for i,value in enumerate(q):
        target=round(value*16383)
        choices=[]
        for scale_index,scale in enumerate((1,2,4,32)):
            for base in range(-64,64):
                key=round((target-base*256)/scale)
                if -128<=key<=127:
                    choices.append((abs(base*256+key*scale-target),scale,base,key,scale_index))
        if not choices: raise ValueError(('Quaternion component out of range',value))
        _,scale,base,key,si=min(choices)
        encoded.append(base&127);res.append(key)
        selector|=(si&1)<<(3-i)
        selector|=((si>>1)&1)<<(7-i)
    for i in range(4): encoded[i]|=((selector>>(7-i))&1)<<7
    encoded.append((selector&15)<<4) # one key, low nibble = count-1 = 0
    return bytes(encoded),struct.pack('4b',*res)

EMPTY={'r':[],'rt':[],'t':[],'tt':[]}
def write_block(out,block,short):
    b=block or EMPTY;rk=len(b['r']);tk=len(b['t'])
    assert rk<256 and tk<256
    out.extend(bytes((rk,tk)))
    encoded=[encode_rot(q) for q in b['r']]
    for base,_ in encoded:out.extend(base)
    for _,key in encoded:out.extend(key)
    def times(values):
        if short:out.extend(b'\0'*(align(len(out))-len(out)))
        out.extend(struct.pack('<'+('H' if short else 'B')*len(values),*values))
    times(b['rt']);out.extend(b'\0'*(align(len(out))-len(out)))
    offsets=[];keys=[]
    for key in b['t']:
        base=[round(v*64) for v in key]
        residual=[round((v-o/64)*4000) for v,o in zip(key,base)]
        assert all(-32768<=v<=32767 for v in base) and all(-128<=v<=127 for v in residual)
        offsets.append(struct.pack('<H3h',1,*base));keys.append(struct.pack('3b',*residual))
    for offset in offsets:out.extend(offset)
    for key in keys:out.extend(key)
    times(b['tt'])

def convert(path,source_rig,target_rig):
    frames,total,blocks,controller=source(path)
    src={name:i for i,(name,_) in enumerate(source_rig)}
    for name,parent in target_rig:
        if name in src:
            old_parent=source_rig[src[name]][1]
            assert (source_rig[old_parent][0] if old_parent>=0 else None)==(target_rig[parent][0] if parent>=0 else None),name
    short=frames>255
    # Identity index mapping over the complete SR2 rig, absent tracks remain empty.
    out=bytearray(struct.pack('<IBBH4B7fII',0x4D494E41,10,2 if short else 0,frames,10,10,len(target_rig),len(target_rig),*total,0,0))
    for name,_ in target_rig:write_block(out,blocks[src[name]] if name in src else None,short)
    struct.pack_into('<I',out,44,len(out));write_block(out,controller,short)
    return bytes(out)

if __name__=='__main__':
    dst=ROOT/'converted';dst.mkdir(exist_ok=True)
    target=rig(ROOT/'source/sr2_main_rig.rig_pc','<')
    for path in (ROOT/'source').glob('*.anim_xbox2'):
        native=rig(ROOT/'source'/('cml1.rig_xbox2' if path.name.startswith('cml1') else 'gml1.rig_xbox2'),'>')
        output=convert(path,native,target)
        name='sr1_'+path.stem+'.anim_pc';(dst/name).write_bytes(output)
        print(name,len(output),hashlib.sha256(output).hexdigest())
