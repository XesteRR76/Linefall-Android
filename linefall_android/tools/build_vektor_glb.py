import struct, json
import numpy as np

SRC = '/home/koksik/Documents/antigravity/jolly-hypatia/linefall_android/art/geometry/StraleTouring.glb'
DST = '/home/koksik/Documents/antigravity/jolly-hypatia/linefall_android/art/geometry/VektorTouring.glb'

raw = open(SRC, 'rb').read()
magic, ver, length = struct.unpack_from('<III', raw, 0)
assert magic == 0x46546C67 and ver == 2
clen, ctype = struct.unpack_from('<II', raw, 12)
gltf = json.loads(raw[20:20 + clen])
blen, btype = struct.unpack_from('<II', raw, 20 + clen)
bin_buf = bytearray(raw[28 + clen:28 + clen + blen])

def read_acc(idx):
    acc = gltf['accessors'][idx]
    bv = gltf['bufferViews'][acc['bufferView']]
    off = bv.get('byteOffset', 0) + acc.get('byteOffset', 0)
    cnt = acc['count']
    ncomp = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[acc['type']]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8, 5122: np.int16, 5120: np.int8}[acc['componentType']]
    return np.frombuffer(bin_buf, dtype=dt, count=cnt * ncomp, offset=off).reshape(cnt, ncomp).copy()

def pad4(buf):
    rem = len(buf) % 4
    if rem:
        buf.extend(b'\x00' * (4 - rem))

def append_acc(arr, acc_type, comp_type, target=None, minmax=False):
    pad4(bin_buf)
    off = len(bin_buf)
    b = arr.tobytes()
    bin_buf.extend(b)
    bv = {'buffer': 0, 'byteOffset': off, 'byteLength': len(b)}
    if target is not None:
        bv['target'] = target
    bv_idx = len(gltf['bufferViews'])
    gltf['bufferViews'].append(bv)
    acc = {'bufferView': bv_idx, 'componentType': comp_type, 'count': int(arr.shape[0]), 'type': acc_type}
    if minmax:
        acc['min'] = [float(x) for x in arr.min(axis=0)]
        acc['max'] = [float(x) for x in arr.max(axis=0)]
    acc_idx = len(gltf['accessors'])
    gltf['accessors'].append(acc)
    return acc_idx

def make_box(p0, p1):
    # Axis-aligned box with outward flat normals (24 verts, 36 indices)
    x0, y0, z0 = p0
    x1, y1, z1 = p1
    faces = [
        ([(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)], (0,0,1)),
        ([(x1,y0,z0),(x0,y0,z0),(x0,y1,z0),(x1,y1,z0)], (0,0,-1)),
        ([(x1,y0,z1),(x1,y0,z0),(x1,y1,z0),(x1,y1,z1)], (1,0,0)),
        ([(x0,y0,z0),(x0,y0,z1),(x0,y1,z1),(x0,y1,z0)], (-1,0,0)),
        ([(x0,y1,z1),(x1,y1,z1),(x1,y1,z0),(x0,y1,z0)], (0,1,0)),
        ([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)], (0,-1,0)),
    ]
    vs, ns, uvs, ix = [], [], [], []
    for verts, n in faces:
        base = len(vs)
        vs.extend(verts)
        ns.extend([n]*4)
        uvs.extend([(0,0),(1,0),(1,1),(0,1)])
        ix.extend([base, base+1, base+2, base, base+2, base+3])
    return np.array(vs, np.float32), np.array(ns, np.float32), np.array(uvs, np.float32), np.array(ix, np.uint32)

def make_tilted_box(center, size, pitch_deg=0.0, yaw_deg=0.0, roll_deg=0.0):
    hx, hy, hz = size[0]*0.5, size[1]*0.5, size[2]*0.5
    v, n, uv, ix = make_box((-hx,-hy,-hz), (hx,hy,hz))
    rx, ry, rz = np.deg2rad([pitch_deg, yaw_deg, roll_deg])
    Rx = np.array([[1,0,0],[0,np.cos(rx),-np.sin(rx)],[0,np.sin(rx),np.cos(rx)]], np.float32)
    Ry = np.array([[np.cos(ry),0,np.sin(ry)],[0,1,0],[-np.sin(ry),0,np.cos(ry)]], np.float32)
    Rz = np.array([[np.cos(rz),-np.sin(rz),0],[np.sin(rz),np.cos(rz),0],[0,0,1]], np.float32)
    R = Ry @ Rx @ Rz
    v = (v @ R.T) + np.array(center, np.float32)
    n = (n @ R.T)
    return v, n, uv, ix

def concat_parts(parts):
    vs, ns, uvs, ixs = [], [], [], []
    offset = 0
    for v, n, uv, ix in parts:
        vs.append(v); ns.append(n); uvs.append(uv)
        ixs.append(ix.astype(np.uint32) + offset)
        offset += v.shape[0]
    return np.vstack(vs), np.vstack(ns), np.vstack(uvs), np.concatenate(ixs)

def append_to_prim(prim, extra_parts):
    ev, en, euv, eix = concat_parts(extra_parts)
    attrs = prim['attributes']
    ov = read_acc(attrs['POSITION'])
    on = read_acc(attrs['NORMAL'])
    oix = read_acc(prim['indices']).reshape(-1).astype(np.uint32)
    nv = np.vstack([ov, ev])
    nn = np.vstack([on, en])
    nix = np.concatenate([oix, eix + ov.shape[0]])
    attrs['POSITION'] = append_acc(nv, 'VEC3', 5126, target=34962, minmax=True)
    attrs['NORMAL'] = append_acc(nn, 'VEC3', 5126, target=34962)
    if 'TEXCOORD_0' in attrs:
        ouv = read_acc(attrs['TEXCOORD_0'])
        nuv = np.vstack([ouv, euv])
        attrs['TEXCOORD_0'] = append_acc(nuv, 'VEC2', 5126, target=34962)
    if 'TANGENT' in attrs:
        ot = read_acc(attrs['TANGENT'])
        et = np.zeros((ev.shape[0], 4), np.float32)
        et[:, 0] = 1.0; et[:, 3] = 1.0
        attrs['TANGENT'] = append_acc(np.vstack([ot, et]), 'VEC4', 5126, target=34962)
    if 'COLOR_0' in attrs:
        oc = read_acc(attrs['COLOR_0'])
        ec = np.ones((ev.shape[0], oc.shape[1]), dtype=oc.dtype)
        attrs['COLOR_0'] = append_acc(np.vstack([oc, ec]), gltf['accessors'][attrs['COLOR_0']]['type'], gltf['accessors'][attrs['COLOR_0']]['componentType'], target=34962)
    prim['indices'] = append_acc(nix.reshape(-1, 1), 'SCALAR', 5125, target=34963)

def mat_index_by_name(name):
    for i, m in enumerate(gltf['materials']):
        if m.get('name') == name:
            return i
    return 0

graphite_idx = mat_index_by_name('Graphite')
blackout_idx = mat_index_by_name('Blackout')

# Rename Paint_Strale -> Paint_Vektor and give it Hyper-Ruby #ff2255
for m in gltf['materials']:
    if m.get('name') == 'Paint_Strale':
        m['name'] = 'Paint_Vektor'
        pbr = m.setdefault('pbrMetallicRoughness', {})
        pbr['baseColorFactor'] = [1.0, 0.133, 0.333, 1.0]
        pbr['metallicFactor'] = 0.72
        pbr['roughnessFactor'] = 0.22

# Also give Graphite a crisp carbon-fiber matte sheen
gm = gltf['materials'][graphite_idx].setdefault('pbrMetallicRoughness', {})
gm['baseColorFactor'] = [0.055, 0.062, 0.072, 1.0]
gm['metallicFactor'] = 0.35
gm['roughnessFactor'] = 0.38

def find_prim(node_name, mat_idx):
    for n in gltf['nodes']:
        if n.get('name') == node_name and 'mesh' in n:
            for p in gltf['meshes'][n['mesh']]['primitives']:
                if p.get('material') == mat_idx:
                    return p
    return None

# 1. Massive GT3 Swan-Neck Carbon Rear Wing on Strale__Spoiler (origin t=[0, 1.129, 2.036])
sp_prim = find_prim('Strale__Spoiler', graphite_idx)
assert sp_prim is not None
wing_parts = [
    # Main wide cambered airfoil blade (1.98m wide)
    make_tilted_box((0.0, 0.25, 0.11), (1.98, 0.036, 0.28), pitch_deg=11.0),
    # Upper Gurney / secondary flap
    make_tilted_box((0.0, 0.295, 0.20), (1.96, 0.022, 0.11), pitch_deg=24.0),
    # Dual swan-neck uprights
    make_tilted_box((-0.44, 0.04, 0.07), (0.038, 0.44, 0.18), pitch_deg=-16.0),
    make_tilted_box(( 0.44, 0.04, 0.07), (0.038, 0.44, 0.18), pitch_deg=-16.0),
    # Top swan-neck hooks
    make_box((-0.46, 0.25, -0.02), (-0.42, 0.31, 0.12)),
    make_box(( 0.42, 0.25, -0.02), ( 0.46, 0.31, 0.12)),
    # Aggressive angular endplates
    make_tilted_box((-0.99, 0.22, 0.12), (0.026, 0.30, 0.44), pitch_deg=8.0),
    make_tilted_box(( 0.99, 0.22, 0.12), (0.026, 0.30, 0.44), pitch_deg=8.0),
]
append_to_prim(sp_prim, wing_parts)

# 2. Front Carbon Aero Splitter + Dual Dive-Plane Canards on Strale__Bumper_F (origin t=[0, 0.426, -2.194])
bf_prim = find_prim('Strale__Bumper_F', graphite_idx)
assert bf_prim is not None
front_parts = [
    # Wide front splitter lip (sleek carbon blade)
    make_box((-1.00, -0.268, -0.175), (1.00, -0.244, 0.08)),
    # Splitter vertical side fences
    make_box((-1.005, -0.268, -0.165), (-0.985, -0.19, 0.04)),
    make_box(( 0.985, -0.268, -0.165), ( 1.005, -0.19, 0.04)),
    # Upper & lower side dive-plane canards
    make_tilted_box((-0.97, -0.04, -0.04), (0.14, 0.018, 0.28), pitch_deg=18.0, yaw_deg=12.0, roll_deg=-10.0),
    make_tilted_box(( 0.97, -0.04, -0.04), (0.14, 0.018, 0.28), pitch_deg=18.0, yaw_deg=-12.0, roll_deg=10.0),
    make_tilted_box((-0.96,  0.07, -0.01), (0.12, 0.016, 0.24), pitch_deg=22.0, yaw_deg=10.0, roll_deg=-8.0),
    make_tilted_box(( 0.96,  0.07, -0.01), (0.12, 0.016, 0.24), pitch_deg=22.0, yaw_deg=-10.0, roll_deg=8.0),
]
append_to_prim(bf_prim, front_parts)

# 3. Rear Carbon Diffuser + 6 Vertical Strakes on Strale__Bumper_R (origin t=[0, 0.552, 2.192])
br_prim = find_prim('Strale__Bumper_R', graphite_idx)
assert br_prim is not None
diff_parts = [
    make_tilted_box((0.0, -0.37, 0.05), (1.38, 0.028, 0.30), pitch_deg=-14.0),
]
for fx in [-0.62, -0.38, -0.14, 0.14, 0.38, 0.62]:
    diff_parts.append(make_tilted_box((fx, -0.31, 0.09), (0.024, 0.18, 0.28), pitch_deg=-12.0))
append_to_prim(br_prim, diff_parts)

# 4. Wide Side Skirt Aero Blades on Sill_L / Sill_R
sl_prim = find_prim('Strale__Sill_L', blackout_idx)
sr_prim = find_prim('Strale__Sill_R', blackout_idx)
if sl_prim:
    append_to_prim(sl_prim, [
        make_box((-0.095, -0.075, -0.89), (0.04, -0.045, 0.89)),
        make_box((-0.095, -0.075, 0.58), (-0.065, 0.10, 0.86)),
    ])
if sr_prim:
    append_to_prim(sr_prim, [
        make_box((-0.04, -0.075, -0.89), (0.095, -0.045, 0.89)),
        make_box((0.065, -0.075, 0.58), (0.095, 0.10, 0.86)),
    ])

# 5. Subtle widebody stance: push outer wheels out +4cm per side (matches wider fenders)
for n in gltf['nodes']:
    nm = n.get('name', '')
    if nm.startswith('Strale__Wheel_') or nm.startswith('Strale__Spokes_') or nm.startswith('Strale__Aero_') or nm.startswith('Strale__Disc_'):
        if 'translation' in n:
            t = n['translation']
            t[0] = t[0] * 1.055
    # Rename nodes cleanly to Vektor
    if nm == 'StraleTouring':
        n['name'] = 'VektorTouring'
    elif nm == 'Strale':
        n['name'] = 'Vektor'
    elif nm.startswith('Strale__'):
        n['name'] = 'Vektor__' + nm[len('Strale__'):]

# Update mesh names too
for m in gltf.get('meshes', []):
    if m.get('name', '').startswith('Strale'):
        m['name'] = m['name'].replace('Strale', 'Vektor', 1)

pad4(bin_buf)
gltf['buffers'][0]['byteLength'] = len(bin_buf)
json_bytes = json.dumps(gltf, separators=(',', ':')).encode('utf-8')
while len(json_bytes) % 4 != 0:
    json_bytes += b' '

total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
with open(DST, 'wb') as out:
    out.write(struct.pack('<III', 0x46546C67, 2, total_len))
    out.write(struct.pack('<II', len(json_bytes), 0x4E4F534A))
    out.write(json_bytes)
    out.write(struct.pack('<II', len(bin_buf), 0x004E4942))
    out.write(bin_buf)
print(f'Wrote {DST} ({total_len/1024/1024:.2f} MB)')
