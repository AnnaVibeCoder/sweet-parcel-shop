"""Models the Mint Cupcake in Blender, from numbers only.

Run it with:  blender -b -P art/blender/cupcake.py -- OUTPUT_FOLDER
It writes cupcake.fbx (for Roblox) and cupcake.png (the simple cupcake beside this one).
One Blender unit is one stud. Every colour is its own object, so Roblox can recolour them.
"""

import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

CRUST = (222, 170, 110)
SPONGE = (240, 200, 140)
MINT = (130, 220, 180)
CHERRY = (225, 50, 75)
STEM = (105, 165, 105)
WHITE = (255, 255, 255)
PINK = (250, 130, 175)

TAU = math.tau
random.seed(4)


def linear(rgb):
    def channel(value):
        value /= 255
        return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4

    return (*map(channel, rgb), 1)


def material(name, rgb, roughness):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = linear(rgb)
    shader.inputs["Roughness"].default_value = roughness
    return made


def add(name, verts, faces, rgb, roughness=0.5, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.materials.append(material(name, rgb, roughness))
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    made = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(made)
    # Every side has to face out: Roblox does not draw the backs.
    bpy.context.view_layer.objects.active = made
    made.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    made.select_set(False)
    return made


def tube(rings):
    """Joins rings with the same number of points, and closes both ends."""
    count = len(rings[0])
    verts = [point for ring in rings for point in ring]
    faces = [tuple(reversed(range(count)))]
    for row in range(len(rings) - 1):
        for i in range(count):
            j = (i + 1) % count
            a, b = row * count, (row + 1) * count
            faces.append((a + i, a + j, b + j, b + i))
    faces.append(tuple(range(len(verts) - count, len(verts))))
    return verts, faces


def lathe(profile, sides):
    return tube(
        [
            [(r * math.cos(i / sides * TAU), r * math.sin(i / sides * TAU), z) for i in range(sides)]
            for r, z in profile
        ]
    )


def paper_cup():
    pleats = 24
    rings = []
    for r, z, depth in ((0.44, 0, 0.025), (0.46, 0.04, 0.03), (0.63, 0.78, 0.045)):
        ring = []
        for i in range(pleats * 2):
            angle = i / (pleats * 2) * TAU
            radius = r + (depth if i % 2 else -depth)
            ring.append((radius * math.cos(angle), radius * math.sin(angle), z))
        rings.append(ring)
    return tube(rings)


def piped_icing():
    """A star-shaped rope that winds up into a point."""
    turns, steps, points = 3.4, 68, 12
    rings = []
    for step in range(steps + 1):
        t = step / steps
        angle = t * turns * TAU
        # The first bit and the tip get thin, so the rope has no blunt ends.
        size = (0.3 - 0.19 * t) * min(1, 0.25 + t * 9) * min(1, 0.08 + (1 - t) * 7)
        around = 0.43 * (1 - t) ** 0.85
        middle = Vector((around * math.cos(angle), around * math.sin(angle), 0.93 + 0.92 * t))
        out = Vector((math.cos(angle), math.sin(angle), 0))
        ring = []
        for i in range(points):
            twist = i / points * TAU + t * 5
            radius = size * (1.12 if i % 2 else 0.8)
            ring.append(middle + out * radius * math.cos(twist) + Vector((0, 0, radius * math.sin(twist))))
        rings.append(ring)
    return tube(rings)


def sprinkles(target, amount):
    """Little rods that lie on the icing."""
    tree = BVHTree.FromPolygons(
        [v.co for v in target.data.vertices], [p.vertices for p in target.data.polygons]
    )
    verts, faces = [], []
    placed = 0
    while placed < amount:
        angle = random.uniform(0, TAU)
        out = Vector((math.cos(angle), math.sin(angle), 0.55)).normalized()
        spot, normal, _, _ = tree.ray_cast(
            out * 3 + Vector((0, 0, random.uniform(0.7, 1.25))), -out
        )
        if not spot or normal.dot(out) < 0.55:
            continue
        flat = normal.cross(Vector((random.random(), random.random(), random.random()))).normalized()
        place = Matrix.Translation(spot + normal * 0.012) @ flat.to_track_quat("Z", "Y").to_matrix().to_4x4()
        rod, sides = tube(
            [
                [(r * math.cos(i / 5 * TAU), r * math.sin(i / 5 * TAU), z) for i in range(5)]
                for r, z in ((0.018, -0.075), (0.028, -0.055), (0.028, 0.055), (0.018, 0.075))
            ]
        )
        start = len(verts)
        verts += [place @ Vector(point) for point in rod]
        faces += [tuple(start + i for i in side) for side in sides]
        placed += 1
    return verts, faces


def cherry():
    top = 1.93
    profile = []
    for i in range(9):
        a = -math.pi / 2 + i / 8 * math.pi
        profile.append((max(0.03, 0.19 * math.cos(a)), top + 0.18 * math.sin(a)))
    return lathe(profile, 14)


def stem():
    rings = []
    for step in range(6):
        t = step / 5
        middle = Vector((0.16 * t * t, 0, 2.05 + 0.32 * t))
        r = 0.018 + 0.014 * t**4
        rings.append(
            [middle + Vector((r * math.cos(i / 6 * TAU), r * math.sin(i / 6 * TAU), 0)) for i in range(6)]
        )
    return tube(rings)


def simple_cupcake(x):
    """The cupcake the game has now, for the picture. Copied from ItemModels.luau."""
    cup = add("OldCup", *lathe([(0.6, 0), (0.6, 0.8)], 32), CRUST, smooth=False)
    made = [cup]
    for name, size, z, rgb in (("OldIcing", 1.4, 1, MINT), ("OldTop", 0.4, 1.8, WHITE)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=size / 2, location=(0, 0, z))
        ball = bpy.context.object
        ball.name = name
        ball.data.materials.append(material(name, rgb, 0.5))
        bpy.ops.object.shade_smooth()
        ball.select_set(False)
        made.append(ball)
    for part in made:
        part.location.x += x


def take_picture(path):
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=300)
    bpy.context.object.data.materials.append(material("Table", (255, 226, 232), 0.8))
    for place, power, size in (((-4, -5, 6), 420, 4), ((5, -3, 4), 160, 5), ((1, 5, 5), 200, 3)):
        light = bpy.data.objects.new("Light", bpy.data.lights.new("Light", "AREA"))
        light.data.energy, light.data.size = power, size
        light.location = place
        light.rotation_euler = (Vector((0, 0, 0.9)) - light.location).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(light)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = linear((255, 240, 245))
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    scene.world = world
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.location = (0, -7, 3)
    camera.rotation_euler = (Vector((0, 0, 1.05)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 60
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1100, 750
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    folder = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    icing = add("Icing", *piped_icing(), MINT, 0.35)
    parts = [
        add("Cup", *paper_cup(), CRUST, 0.7, smooth=False),
        add("Sponge", *lathe([(0.5, 0.6), (0.565, 0.765), (0.66, 0.82), (0.63, 0.92), (0.3, 1.02)], 28), SPONGE, 0.8),
        icing,
        # Fills the hollow middle of the rope.
        add("IcingCore", *lathe([(0.45, 0.85), (0.4, 1.1), (0.2, 1.5), (0.03, 1.8)], 12), MINT, 0.35),
        add("SprinklesPink", *sprinkles(icing, 14), PINK, 0.4),
        add("SprinklesWhite", *sprinkles(icing, 14), WHITE, 0.4),
        add("Cherry", *cherry(), CHERRY, 0.15),
        add("Stem", *stem(), STEM, 0.6),
    ]
    total = 0
    for part in parts:
        part.data.calc_loop_triangles()
        count = len(part.data.loop_triangles)
        total += count
        print(f"{part.name}: {count} triangles")
    print(f"TOTAL: {total} triangles")

    for part in parts:
        part.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=str(folder / "cupcake.fbx"),
        use_selection=True,
        object_types={"MESH"},
        mesh_smooth_type="FACE",
        bake_anim=False,
    )
    for part in parts:
        part.select_set(False)
        part.location.x += 1.25
    simple_cupcake(-1.25)
    take_picture(folder / "cupcake.png")


main()
