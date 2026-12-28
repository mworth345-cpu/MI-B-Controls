"""v56: Modelbench Community Build vertex offsets (vert1-vert8) with bend.

Ported from Simply Upscaled: model_file_load_shape parses vert1..vert8
into vertex_offsets/has_vertex_offsets, the default mesh and the bend
regeneration in model_part_fill_shape_vbuffer_map use the new
model_shape_generate_block_vertex / _plane_vertex generators only when
some offset is non-zero, so plain shapes keep the old fast paths.
Model below mirrors the parse (value_get_point3D swaps file Y/Z into
internal X/Z/Y, offsets scaled by shape scale) and the generators'
linear offset interpolation along the bend segment axis.
"""
import os, re, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

def src(rel):
    with open(os.path.join(ROOT, rel)) as f: return f.read()

# --- Parse model: value_get_point3D(val, vec3(0)) + vec3_mul(offset, scale)
def parse(shape, scale=(1, 1, 1)):
    offsets, has = [], False
    for i in range(8):
        v = shape.get("vert%d" % (i + 1))
        off = (v[0], v[2], v[1]) if v and len(v) >= 3 else (0, 0, 0)
        offsets.append(tuple(off[a] * scale[a] for a in range(3)))
        has = has or off != (0, 0, 0)
    return offsets, has

off, has = parse({})
check("no verts: 8 zero offsets, has=false (fast path)",
      off == [(0, 0, 0)] * 8 and not has)
off, has = parse({"vert%d" % i: [0, 0, 0] for i in range(1, 9)})
check("explicit all-zero verts: has=false", not has)
off, has = parse({"vert3": [1, 2, 3]}, scale=(2, 3, 4))
check("vert3 only: Y/Z swapped, scaled, others zero, has=true",
      has and off[2] == (2, 9, 8) and off[0] == (0, 0, 0) and off[7] == (0, 0, 0))
off, has = parse({"vert1": [5, 5]})
check("short vert array falls back to zero default", not has and off[0] == (0, 0, 0))

# --- Generator offset tables, extracted from the ported source.
def tables(gml):
    starts = [(int(a), int(b)) for a, b in
              re.findall(r"offset(\d) = point3D_copy\(vertex_offsets\[(\d)\]\)", gml)]
    ends = [(int(a), int(b)) for a, b in
            re.findall(r"delta(\d) = vec3_sub\(vertex_offsets\[(\d)\], offset\d\)", gml)]
    return starts, ends

block = src("GmProject/scripts/model_shape_generate_block_vertex/"
            "model_shape_generate_block_vertex.gml")
plane = src("GmProject/scripts/model_shape_generate_plane_vertex/"
            "model_shape_generate_plane_vertex.gml")
bs, be = tables(block)
check("block: 3 segaxis tables x 4 corners", len(bs) == 12 and len(be) == 12)
for axis in range(3):
    pairs = [(bs[axis*4+i][1], be[axis*4+i][1]) for i in range(4)]
    check("block segaxis %d pairs cover vert1-8 exactly once" % axis,
          sorted([p[0] for p in pairs] + [p[1] for p in pairs]) == list(range(8)))
check("block Z pairs are (0,4)(1,5)(2,6)(3,7)",
      [(bs[8+i][1], be[8+i][1]) for i in range(4)] == [(0,4),(1,5),(2,6),(3,7)])
ps, pe = tables(plane)
check("plane: X and Z tables x 2 corners, vert1-4 only",
      len(ps) == 4 and len(pe) == 4
      and sorted([s[1] for s in ps] + [e[1] for e in pe]) == [0,0,1,1,2,2,3,3])

# --- Interpolation model: np = corner + seg advance + offset + delta*amount,
# amount = segpos/segextent. Endpoints must land on the paired vert offset.
def interp(corner, advance, o_start, o_end, amount):
    return tuple(corner[a] + advance[a] * amount
                 + o_start[a] + (o_end[a] - o_start[a]) * amount for a in range(3))

offs, _ = parse({"vert1": [0,0,2], "vert5": [4,0,2]})  # internal (0,2,0)->(4,2,0)
p_start = interp((-4, 4, 0), (0, 0, 12), offs[0], offs[4], 0)
p_mid   = interp((-4, 4, 0), (0, 0, 12), offs[0], offs[4], 0.5)
p_end   = interp((-4, 4, 0), (0, 0, 12), offs[0], offs[4], 1)
check("block Z corner: start/mid/end offsets interpolated",
      p_start == (-4, 6, 0) and p_mid == (-2, 6, 6) and p_end == (0, 6, 12))
offs, _ = parse({"vert1": [0,0,0], "vert3": [0,0,6]})  # plane Z: off0 -> off2
check("plane Z corner ends at vert3 offset",
      interp((-4, 0, 0), (0, 0, 12), offs[0], offs[2], 1) == (-4, 6, 12))

# --- Source wiring.
load = src("GmProject/scripts/model_file_load_shape/model_file_load_shape.gml")
check("load parses vert1-8 scaled, sets has_vertex_offsets",
      'value_get_point3D(map[?"vert" + string(i + 1)], vec3(0))' in load
      and "vertex_offsets[i] = vec3_mul(offset, scale)" in load
      and "has_vertex_offsets = has_vertex_offsets || !vec3_equals(offset, vec3(0))" in load
      and load.index("vertex_offsets = array_create(8)")
          < load.index("vbuffer_default = model_shape_generate_block_vertex"))
check("load default mesh: vertex gen only when offsets, plain gen otherwise",
      "if (!has_vertex_offsets)\n\t\t\t\tvbuffer_default = model_shape_generate_block(vec3(0))"
      in load
      and "vbuffer_default = model_shape_generate_block_vertex(vec3(0))" in load
      and "if (!has_vertex_offsets)\n\t\t\t\tvbuffer_default = model_shape_generate_plane(vec3(0))"
      in load
      and "vbuffer_default = model_shape_generate_plane_vertex(vec3(0))" in load)

fill = src("GmProject/scripts/model_part_fill_shape_vbuffer_map/"
           "model_part_fill_shape_vbuffer_map.gml")
check("bend regen uses vertex generators when offsets present",
      "vbufmap[? id] = model_shape_generate_block_vertex(bend)" in fill
      and "vbufmap[? id] = model_shape_generate_plane_vertex(bend)" in fill)
check("bend regen keeps non-vertex fast paths and 3D plane path",
      "vbufmap[? id] = model_shape_generate_block(bend)" in fill
      and "vbufmap[? id] = model_shape_generate_plane(bend)" in fill
      and "model_shape_generate_plane_3d(bend, alphamap[? id])" in fill
      and fill.count("if (!has_vertex_offsets)") == 2)

check("block vertex: offsets applied before bend matrix, amount along segaxis",
      block.index("p1 = vec3_add(p1, offset1)")
      < block.index("mat = model_part_get_bend_matrix")
      and "var offsetamount = segpos / segextent;" in block
      and block.index("offsetamount") < block.rindex("model_part_get_bend_matrix"))
check("block vertex bend: eased X/Y, linear Z, sharp pinch, flat normals",
      'ease("easeinoutquint", startp)' in block
      and 'ease("easeinoutquint", segp)' in block
      and "blockbend[Z] * segp" in block
      and "pinchfactor" in block and "flatnormals = true" in block)
check("plane vertex: offsets applied, stock bend easing kept",
      "p1 = vec3_add(p1, offset1)" in plane
      and "var offsetamount = segpos / segextent;" in plane
      and "model_shape_get_bend(bend, segp)" in plane)
check("no MISU-only fields leaked (texture_mirror_y/scroll)",
      all("texture_mirror_y" not in s and "texture_scroll" not in s
          for s in (load, fill, block, plane)))

yyp = src("GmProject/Mine-imator.yyp")
for name in ("model_shape_generate_block_vertex", "model_shape_generate_plane_vertex"):
    yy = src("GmProject/scripts/%s/%s.yy" % (name, name))
    check(name + " registered in .yyp and .yy",
          ('"name":"%s","path":"scripts/%s/%s.yy"' % (name, name, name)) in yyp
          and ('"name": "%s"' % name) in yy
          and "folders/Scripts/Minecraft/Models.yy" in yy
          and ("function %s(" % name) in src(
              "GmProject/scripts/%s/%s.gml" % (name, name)))

for name, s in (("load_shape", load), ("fill_vbuffer_map", fill),
                ("block_vertex", block), ("plane_vertex", plane)):
    check("brace balance " + name, s.count("{") == s.count("}"))

print("ALL PASS" if not fails else "%d FAILURES" % len(fails))
sys.exit(1 if fails else 0)
