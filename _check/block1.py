import struct, sys

path = sys.argv[1]
data = open(path, 'rb').read()
if len(data) < 4096 + 1648:
	sys.exit(f'{path}: only {len(data)} bytes, shorter than a boot image header')
if data[:8] != b'ANDROID!':
	sys.exit(f'{path}: not an Android boot image (no ANDROID! magic)')

def u32(off):
	return struct.unpack_from('<I', data, off)[0]

kernel_size = u32(8)
ramdisk_size = u32(16)
page = u32(36)
hv = u32(40)
dtb_size = u32(1648) if hv >= 2 else 0

print(f'bytes={len(data)}')
print(f'pagesize={page}')
print(f'header_version={hv}')
print(f'kernel_size={kernel_size}')
print(f'ramdisk_size={ramdisk_size}')
print(f'dtb_size={dtb_size}')
avb = 'yes' if data[-64:-60] == b'AVBf' else 'no'
print(f'avb_footer={avb}')

kernel = data[page:page + kernel_size]
if kernel[:4] == b'\x04\x22\x4d\x18':
	print('kernel_format=lz4')
elif kernel[:2] == b'\x1f\x8b':
	print('kernel_format=gzip')
elif kernel[0x38:0x3c] == b'ARM\x64':
	print('kernel_format=raw-image')
else:
	print('kernel_format=unknown')

ramdisk_off = page + ((kernel_size + page - 1) // page) * page
ramdisk = data[ramdisk_off:ramdisk_off + ramdisk_size]
print(f'ramdisk_offset={ramdisk_off}')
print(f'ramdisk_head={ramdisk[:2].hex()}')
