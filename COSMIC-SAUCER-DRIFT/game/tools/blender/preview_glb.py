"""Renders a GLB from three angles (top, front, 3/4) into one contact sheet.

  blender -b --factory-startup --python tools/blender/preview_glb.py -- model.glb out.png
"""
import math
import sys

import bpy
from mathutils import Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
pts = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
center, size = (lo + hi) / 2, (hi - lo)
print("BOUNDS size x=%.3f y=%.3f z=%.3f center=%s tris=%d" % (size.x, size.y, size.z, tuple(round(c, 3) for c in center),
      sum(len(o.data.polygons) for o in obs)))
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
scene.cycles.device = "CPU"
scene.cycles.use_denoising = False
scene.render.resolution_x, scene.render.resolution_y = 480, 360
world = bpy.data.worlds.new("w"); scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[1].default_value = 1.2
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); scene.collection.objects.link(sun)
sun.rotation_euler = (0.7, 0.3, 0.8); sun.data.energy = 3.0
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(size) * 1.25
views = {"top": (0, 0, 1), "front": (0, -1, 0), "side": (1, 0, 0), "three_quarter": (1, -1, 0.8)}
paths = []
for name, d in views.items():
    v = Vector(d).normalized()
    cam.location = center + v * max(size) * 3
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = out.replace(".png", "_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    paths.append(scene.render.filepath)
print("RENDERED", " ".join(paths))
