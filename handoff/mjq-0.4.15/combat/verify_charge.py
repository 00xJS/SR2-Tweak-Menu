from pathlib import Path
import sys
sys.path.insert(0, 'C:/Users/User/Documents/SR-ModWork/sr2/tools')
from xref import PE
import capstone
base = Path('D:/SteamLibrary/steamapps/common/Saints Row 2')
dll = PE(str(base / 'DFEngine.dll'))
exe = PE(str(base / 'SR2_pc.exe'))
def raw(pe, addr, n):
    off = pe.off(addr)
    assert off is not None
    return pe.data[off:off+n]
assert raw(dll,0x1001E3C0,3) == bytes.fromhex('33c0c3')
assert raw(dll,0x1007F1B9,5) == bytes.fromhex('bfc0e30110')
md=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_32)
ops=list(md.disasm(raw(dll,0x1007F1B9,0x1007F62D-0x1007F1B9),0x1007F1B9))
assert ops[-1].address == 0x1007F627
assert not [i for i in ops[1:] if i.mnemonic in ('mov','lea','pop','xor','sub','add') and i.op_str.startswith('edi,')]
assert raw(dll,0x1007F641,6) == bytes.fromhex('66a3e51e9800')
assert raw(dll,0x1007F666,7) == bytes.fromhex('c605401f9800e9')
assert raw(dll,0x1007F69A,7) == bytes.fromhex('c60580239800e9')
# Native charge setup calls the overwritten predicate and jumps to false exit.
assert raw(exe,0x9820A5,9) == bytes.fromhex('e896feffff84c074df')
old=(base/'juiced.ini').read_text()
new=Path(__file__).with_name('juiced.ini').read_text()
assert old.count('SR1MovingAttacks=1') == 1
assert new == old.replace('SR1MovingAttacks=1','SR1MovingAttacks=0')
print('PASS: installed Juiced option disables native charge; staged ini changes exactly that option')

