"""Read selected animation inputs from the user's own SR1 and SR2 archives."""
from pathlib import Path
import struct
import zlib


class XboxPack:
    def __init__(self, path):
        self.data = Path(path).read_bytes()
        data = self.data
        uint = lambda offset: struct.unpack_from(">I", data, offset)[0]
        align = lambda offset: (offset + 2047) & ~2047
        self.flags = uint(0x14C)
        count = uint(0x154)
        names = align(0x800 + uint(0x15C))
        self.start = align(names + uint(0x160))
        self.entries = {}
        for index in range(count):
            row = struct.unpack_from(">7I", data, 0x800 + index * 28)
            begin = names + row[0]
            name = data[begin:data.index(0, begin)].decode("latin1")
            self.entries[name.lower()] = row
        self.blob = None
        if self.flags & 2:
            payload = data[self.start:]
            self.blob = zlib.decompressobj().decompress(payload) if self.flags & 1 else payload

    def read(self, name):
        row = self.entries[name.lower()]
        if self.blob is not None:
            return self.blob[row[2]:row[2] + row[4]]
        if self.flags & 1:
            raise ValueError("Separate compressed entries are not used by these inputs")
        return self.data[self.start + row[2]:self.start + row[2] + row[4]]


if __name__ == "__main__":
    root = Path(__file__).parent
    source = XboxPack(r"D:/SaintsReborn/dist/game/packfiles/preload.vpp_xbox2")
    target = root / "source"
    target.mkdir(exist_ok=True)
    names = ["pc.rig_xbox2", "gml1.rig_xbox2", "cml1.rig_xbox2"]
    names.extend(name + ".anim_xbox2" for name in (
        "gml1_bs_walk", "gml1_bs_run", "gml1_bs_sprint", "cml1_bs_walk", "cml1_bs_run"))
    for name in names:
        data = source.read(name)
        (target / name).write_bytes(data)
        print(name, len(data), data[:80].hex(" "))
