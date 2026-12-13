import hashlib, json, pathlib, subprocess, sys

device, ksrc, out, objdir, bootimg, hv, template = sys.argv[1:8]
out = pathlib.Path(out)
objdir = pathlib.Path(objdir)

def sha(path):
	h = hashlib.sha256()
	with open(path, 'rb') as f:
		for chunk in iter(lambda: f.read(1 << 20), b''):
			h.update(chunk)
	return h.hexdigest()

release = 'unknown'
rel = objdir / 'include' / 'config' / 'kernel.release'
if rel.is_file():
	release = rel.read_text().strip()
try:
	commit = subprocess.run(['git', '-C', ksrc, 'rev-parse', 'HEAD'],
				check=True, capture_output=True, text=True).stdout.strip()
except Exception:
	commit = 'unknown'

artifacts = {}
for name in ('Image', f'{device}.dtb', 'kernel.config', 'System.map',
	     'Module.symvers', 'modules.sha256'):
	path = out / 'artifacts' / name
	if path.is_file():
		artifacts[name] = sha(path)

manifest = {
	'device': device,
	'release': release,
	'source': commit,
	'template_sha256': sha(template),
	'boot_image': {'file': bootimg.name, 'header_version': int(hv),
		       'sha256': sha(bootimg), 'bytes': pathlib.Path(bootimg).stat().st_size},
	'artifacts': artifacts,
}
(out / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
print(json.dumps(manifest, indent=2))
