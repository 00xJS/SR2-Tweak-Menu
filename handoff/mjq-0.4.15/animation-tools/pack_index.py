"""Read only SR2 archive header/index; decompress only a requested entry."""
from pathlib import Path
import struct,zlib,re
ROOT=Path(r'D:/SteamLibrary/steamapps/common/Saints Row 2')
def align(x):return (x+2047)&~2047
def entries(path):
    with path.open('rb') as f:
        h=f.read(0x800);u=lambda o:struct.unpack_from('<I',h,o)[0]
        flags,count,ds,ns,es=[u(o) for o in (0x14C,0x154,0x15C,0x160,0x164)]
        no=align(0x800+ds);eo=align(no+ns);do=align(eo+es)
        f.seek(0x800);directory=f.read(count*28);f.seek(no);names=f.read(ns);f.seek(eo);exts=f.read(es)
    result=[]
    for i in range(count):
        row=struct.unpack_from('<7I',directory,i*28)
        name=names[row[0]:names.index(0,row[0])].decode('latin1')+'.'+exts[row[1]:exts.index(0,row[1])].decode('latin1')
        result.append((name,row))
    return flags,do,result
def read(path,name):
    flags,start,rows=entries(path);row=next(r for n,r in rows if n.lower()==name.lower())
    with path.open('rb')as f:
        if flags&3==3:
            f.seek(start);data=zlib.decompressobj().decompress(f.read());return data[row[3]:row[3]+row[4]]
        f.seek(start+row[3]);data=f.read(row[5] if flags&1 and row[5]!=0xFFFFFFFF else row[4])
    return zlib.decompress(data) if flags&1 and row[5]!=0xFFFFFFFF else data
if __name__=='__main__':
    for path in ROOT.glob('*.vpp_pc'):
        for name,row in entries(path)[2]:
            if re.search(r'anim.*\.(xtbl|tbl)|gml1.*\.(xtbl|tbl)',name,re.I):print(path.name,name,row[4])
