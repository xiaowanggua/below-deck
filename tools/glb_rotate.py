"""Wrap a GLB's scene roots in a node rotated about Y (degrees). Usage: glb_rotate.py deg file.glb..."""
import json, math, struct, sys

def rotate(path, deg):
    data = open(path, 'rb').read()
    magic, ver, length = struct.unpack_from('<III', data, 0)
    assert magic == 0x46546C67
    off = 12
    chunks = []
    while off < length:
        clen, ctype = struct.unpack_from('<II', data, off)
        chunks.append([ctype, data[off + 8: off + 8 + clen]])
        off += 8 + clen
    js = json.loads(chunks[0][1].decode('utf-8').rstrip(' \x00'))
    if any(n.get('name') == 'FacingFix' for n in js['nodes']):
        print(path, 'already fixed'); return
    s = js['scenes'][js.get('scene', 0)]
    h = math.radians(deg) * 0.5
    js['nodes'].append({'name': 'FacingFix', 'rotation': [0.0, math.sin(h), 0.0, math.cos(h)], 'children': s['nodes']})
    s['nodes'] = [len(js['nodes']) - 1]
    raw = json.dumps(js, separators=(',', ':')).encode('utf-8')
    raw += b' ' * ((4 - len(raw) % 4) % 4)
    chunks[0][1] = raw
    out = b''.join(struct.pack('<II', len(c[1]), c[0]) + c[1] for c in chunks)
    open(path, 'wb').write(struct.pack('<III', magic, ver, 12 + len(out)) + out)
    print(path, 'rotated', deg)

for f in sys.argv[2:]:
    rotate(f, float(sys.argv[1]))
