"""Builds the Mars dust devil in Blender and exports assets/hazards/dust_devil.glb.

  blender -b --factory-startup --python tools/blender/make_dust_devil.py

A real dust devil is a column of dust spun up by a rising whirlwind: a thin
neck at the ground, a skirt of dust kicked up around it, and a funnel that
widens and leans with height. Here that's three nested shells (Core, Mid,
Outer) that twist as they rise, plus a low Skirt. The dust itself is drawn by
shaders/dust_devil.gdshader. UV is for the swirling noise (u around, v up);
UV2.x is height 0..1 and UV2.y the fade (soft at the ground and the top).
Origin at ground level, height 1 = 5 game units at scale 1 (the hazard is
scaled by its size, like the old cone).
"""
import math
import os

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "hazards", "dust_devil.glb"))
HEIGHT = 5.0

bpy.ops.wm.read_factory_settings(use_empty=True)


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def funnel(name, scale, twist, seg=28, rings=30, base=0.30, top=0.95, lean=0.32, wobble=0.05, phase=0.0, u_rep=2.0, v_rep=3.0):
    """A twisted surface of revolution, open at both ends."""
    verts, uv, uv2 = [], [], []
    for i in range(rings + 1):
        t = i / rings
        r = (base + (top - base) * t ** 1.3) * scale
        r *= 1.0 + wobble * math.sin(t * math.pi * 3.0 + phase)
        cx = lean * t * t                      # the column leans as it rises
        cz = 0.08 * math.sin(t * math.pi * 2.0 + phase)
        rot = twist * t * math.tau + phase
        fade = smooth(0.0, 0.10, t) * (1.0 - smooth(0.72, 1.0, t))
        for j in range(seg + 1):
            a = j / seg * math.tau + rot
            verts.append((cx + r * math.cos(a), cz + r * math.sin(a), t * HEIGHT))
            uv.append((j / seg * u_rep, t * v_rep))
            uv2.append((t, fade))
    faces = []
    w = seg + 1
    for i in range(rings):
        for j in range(seg):
            a, b = i * w + j, i * w + j + 1
            c, d = (i + 1) * w + j + 1, (i + 1) * w + j
            faces.append((a, b, c, d))
    return build(name, verts, faces, uv, uv2)


def skirt(name, r_in=0.25, r_out=1.35, h_in=0.8, seg=32, rings=12):
    """The dust kicked up around the base: a low flared dome."""
    verts, uv, uv2 = [], [], []
    for i in range(rings + 1):
        t = i / rings                          # 0 at the neck, 1 at the rim
        r = r_in + (r_out - r_in) * t
        z = h_in * (1.0 - t) ** 1.6 + 0.05
        fade = smooth(0.0, 0.25, t) * (1.0 - smooth(0.6, 1.0, t))
        for j in range(seg + 1):
            a = j / seg * math.tau
            verts.append((r * math.cos(a), r * math.sin(a), z))
            uv.append((j / seg * 3.0, t * 1.5))
            uv2.append((0.02 + 0.1 * (1.0 - t), fade))
    faces = []
    w = seg + 1
    for i in range(rings):
        for j in range(seg):
            a, b = i * w + j, i * w + j + 1
            c, d = (i + 1) * w + j + 1, (i + 1) * w + j
            faces.append((a, b, c, d))
    return build(name, verts, faces, uv, uv2)


def build(name, verts, faces, uv, uv2):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    l1 = me.uv_layers.new(name="UVMap")
    l2 = me.uv_layers.new(name="UV2")
    for poly in me.polygons:
        for li, vi in zip(poly.loop_indices, poly.vertices):
            l1.data[li].uv = uv[vi]
            l2.data[li].uv = uv2[vi]
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    # its own material slot, so the game can give each layer its own settings
    mat = bpy.data.materials.new(name + "Dust")
    me.materials.append(mat)
    return ob


funnel("Core", 0.55, 1.35, phase=0.0, u_rep=2.0, v_rep=4.0)
funnel("Mid", 0.80, 1.05, phase=1.7, u_rep=3.0, v_rep=3.0)
funnel("Outer", 1.00, 0.80, phase=3.1, wobble=0.09, u_rep=3.0, v_rep=2.0)
skirt("Skirt")

# glTF is Y-up: turn Blender's Z-up into it on export (the exporter does that).
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_texcoords=True,
                          export_normals=True, export_materials="PLACEHOLDER", export_yup=True)
tris = sum(len(o.data.polygons) * 2 for o in bpy.data.objects)
print("wrote %s (%d triangles)" % (OUT, tris))
