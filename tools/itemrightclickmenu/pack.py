import shutil,pathlib,sys,hashlib
src=pathlib.Path('out/ItemRightClickMenu'); dst=pathlib.Path(sys.argv[1]); assert not dst.exists()
shutil.copytree(src,dst)
for p in dst.rglob('*'):
    if p.suffix in('.lua','.toc'): p.write_bytes(p.read_bytes().replace(b'\n',b'\r\n'))
for p in sorted(dst.rglob('*')):
    if p.is_file(): print(p.stat().st_size,hashlib.md5(p.read_bytes()).hexdigest(),p.relative_to(dst))
