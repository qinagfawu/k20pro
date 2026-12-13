import re, pathlib, sys, py_compile
src = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").splitlines()
out = pathlib.Path(sys.argv[2])
blocks, i = [], 0
while i < len(src):
    if re.search(r"<<'PY'", src[i]):
        j = i + 1
        body = []
        while j < len(src) and src[j] != 'PY':
            body.append(src[j]); j += 1
        blocks.append((i + 1, "\n".join(body) + "\n"))
        i = j + 1
    else:
        i += 1
ok = True
for n, (line, body) in enumerate(blocks, 1):
    p = out / f"block{n}.py"
    p.write_text(body, encoding="utf-8")
    try:
        py_compile.compile(str(p), cfile=str(out / f"block{n}.pyc"), doraise=True)
        print(f"block{n} (script line {line}): OK")
    except Exception as e:
        ok = False
        print(f"block{n} (script line {line}): FAIL {e}")
print("blocks:", len(blocks))
sys.exit(0 if ok else 1)
