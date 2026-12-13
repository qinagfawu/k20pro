import gzip, sys
try:
	raw = gzip.decompress(open(sys.argv[1], 'rb').read())
except Exception:
	sys.exit(1)
sys.exit(0 if raw[:6] in (b'070701', b'070702') else 1)
