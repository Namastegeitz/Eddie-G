"""Cuts one wing off the Meshy sailplane and exports it for the game.

  blender -b --factory-startup --python tools/blender/prep_wing.py -- assets/parts/wing/meshy/wing.glb assets/parts/wing/glide_wing.glb

Meshy made a whole glider (fuselage, wing, tail) even when asked for a lone
wing, so this keeps the right half of the main wing:
  1. joins the parts, welds the corners Meshy leaves separate, and cuts along
     the fuselage side (bisect + fill the root),
  2. keeps the biggest loose piece (the wing; drops fuselage and tail bits),
  3. turns it so the span runs along +X, the leading edge faces forward and the
     root sits at the origin, scaled to a span of 1 (the game sizes it),
  4. shrinks the textures to 512 px JPEG (GPU-compressed in the game) so the
     wing costs little memory on phones; it is small on screen.
The game mirrors it for the left side.
"""
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
CUT_Y = 0.05          # just outside the fuselage
TEX = 512

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in bpy.context.scene.objects:
    o.select_set(o in meshes)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
ob = bpy.context.view_layer.objects.active
# bake parent transforms into the mesh, then drop the empties
ob.data.transform(ob.matrix_world)
ob.matrix_world = Matrix.Identity(4)
ob.parent = None
for o in list(bpy.context.scene.objects):
    if o != ob:
        bpy.data.objects.remove(o)

bm = bmesh.new()
bm.from_mesh(ob.data)
# Meshy's triangles each have their own corners: weld them so the wing is
# one connected piece (texture coordinates are kept per corner)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, CUT_Y, 0), plane_no=(0, 1, 0), clear_inner=True)
cut_edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
if cut_edges:
    bmesh.ops.holes_fill(bm, edges=cut_edges, sides=0)
# keep the biggest connected piece
bm.verts.ensure_lookup_table()
seen, parts = set(), []
for v in bm.verts:
    if v.index in seen:
        continue
    stack, part = [v], []
    seen.add(v.index)
    while stack:
        c = stack.pop()
        part.append(c)
        for e in c.link_edges:
            w = e.other_vert(c)
            if w.index not in seen:
                seen.add(w.index)
                stack.append(w)
    parts.append(part)
def extent(part):
    xs = [p.co.x for p in part]; ys = [p.co.y for p in part]
    return (max(ys) - min(ys)) * (max(xs) - min(xs))
keep = max(parts, key=extent)
keep_set = set(v.index for v in keep)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep_set], context="VERTS")

# span +Y -> +X, leading edge (-X, the nose side) -> +Y (forward in the game)
bmesh.ops.rotate(bm, verts=bm.verts[:], cent=(0, 0, 0), matrix=Matrix.Rotation(-1.5707963, 4, "Z"))
xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
span = max(xs) - min(xs)
root = Vector((min(xs), (min(ys) + max(ys)) / 2, (min(zs) + max(zs)) / 2))
for v in bm.verts:
    v.co = (v.co - root) / span
bm.normal_update()
bm.to_mesh(ob.data)
tris = sum(len(f.verts) - 2 for f in bm.faces)
bm.free()
for p in ob.data.polygons:
    p.use_smooth = True

for img in bpy.data.images:
    if img.size[0] > TEX:
        img.scale(TEX, TEX)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_image_format="JPEG", export_jpeg_quality=85, export_apply=True)
print("WING span(before)=%.3f chord=%.3f tris=%d -> %s" % (span, (max(ys) - min(ys)) / span, tris, out))
