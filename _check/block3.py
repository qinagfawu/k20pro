import sys
src, dst, off, size = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
data = open(src, 'rb').read()[off:off + size]
open(dst, 'wb').write(data)
print(f'    extracted {len(data)} bytes -> {dst}')
