"""Minimal flattened device tree reader: list nodes with compatible strings."""
import struct
import sys

def parse(path):
    b = open(path, 'rb').read()
    magic, totalsize, off_struct, off_strings, off_rsv, ver, lastcomp, boot_cpu, size_strings, size_struct = \
        struct.unpack_from('>10I', b, 0)
    assert magic == 0xd00dfeed, hex(magic)
    strings = b[off_strings:off_strings + size_strings]
    struct_blob = b[off_struct:off_struct + size_struct]

    def s(off):
        end = strings.index(b'\0', off)
        return strings[off:end].decode('utf-8', 'replace')

    pos = 0
    depth = 0
    path = []
    nodes = []
    props = {}

    def u32():
        nonlocal pos
        v = struct.unpack_from('>I', struct_blob, pos)[0]
        pos += 4
        return v

    node_started = None
    while pos < len(struct_blob):
        tok = u32()
        if tok == 1:  # BEGIN_NODE
            name = b[off_struct:off_struct + size_struct][pos:struct_blob.index(b'\0', pos)].decode('utf-8', 'replace')
            pos += len(name) + 1
            path.append(name)
            props[tuple(path)] = {}
            node_started = tuple(path)
        elif tok == 2:  # END_NODE
            if path:
                path.pop()
        elif tok == 3:  # PROP
            ln = u32()
            nameoff = u32()
            val = struct_blob[pos:pos + ln]
            pos += ln
            pos += (-pos) % 4
            if node_started:
                props[node_started][s(nameoff)] = val
        elif tok == 4:  # NOP
            pass
        elif tok == 9:  # END
            break
        else:
            raise SystemExit(f'bad token {tok} at {pos}')
    return props

def cstr(v):
    return v.rstrip(b'\0').decode('utf-8', 'replace')

def main():
    props = parse(sys.argv[1])
    want = sys.argv[2] if len(sys.argv) > 2 else 'compatible'
    for node, p in props.items():
        if want in p:
            print('/'.join(node), '->', cstr(p[want]))

if __name__ == '__main__':
    main()
