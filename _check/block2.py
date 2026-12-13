import struct, sys, zlib
d = open(sys.argv[1], 'rb').read()
page = struct.unpack_from('<I', d, 36)[0]
ks = struct.unpack_from('<I', d, 8)[0]
stream = zlib.decompressobj(31)
stream.decompress(d[page:page + ks])
tail = stream.unused_data
if not stream.eof or len(tail) < 40 or tail[:4] != b'\xd0\x0d\xfe\xed':
	sys.exit(1)
count = 0
pos = 0
while pos < len(tail):
	if tail[pos:pos + 4] != b'\xd0\x0d\xfe\xed':
		sys.exit(1)
	size = struct.unpack_from('>I', tail, pos + 4)[0]
	if size < 40 or pos + size > len(tail):
		sys.exit(1)
	pos += size
	count += 1
print(f'    vendor_dtbs={count}')
