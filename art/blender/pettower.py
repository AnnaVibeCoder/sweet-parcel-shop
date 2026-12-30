"""Models the pets' tower: puffy clouds, plush posts, a tunnel, and a sleepy cat and dog on top.

    blender -b --factory-startup -P art/blender/pettower.py -- OUTPUT_FOLDER [pictures]
It writes pettower.glb, with one object for every colour, and pettower-centres.json, which tells
tools/take-model.luau where each object belongs. With "pictures" it also draws the tower.
Everything is measured like in the game: studs, Y up, the front faces +Z, the floor is at 0.

Soft things are made of simple shapes that are melted together, smoothed and made lighter again.
"""

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

# Name: colour, roughness, and how many triangles it may have when it is melted.
COLORS = {
    "plush": ((246, 200, 206), 4600),
    "cloud": ((252, 249, 252), 4600),
    "cushion": ((255, 240, 222), 2600),
    "blanket": ((205, 190, 235), 2400),
    "rope": ((238, 224, 210), None),
    "ginger": ((250, 200, 148), 2000),
    "cream": ((255, 247, 236), 1800),
    "caramel": ((226, 172, 126), None),
    "cocoa": ((172, 120, 92), 900),
    "ink": ((95, 65, 80), None),
    "blush": ((250, 165, 185), None),
    "gold": ((245, 202, 125), 700),
}
VOXEL = 0.07
LOW, HIGH = 3, 7.7  # the middles of the two clouds
LOW_PUFFS = [(-3.2, -0.6, 2.7), (-2.9, 1.1, 2.5), (-1.3, 1.3, 3.1), (-1.3, -0.8, 3.2), (0.3, 1.0, 2.5), (0.6, -0.6, 2.5)]
HIGH_PUFFS = [(-3.1, -1.2, 2.5), (-1.6, -0.8, 3.0), (0, -1.2, 2.9), (1.5, -0.8, 2.9), (3, -1.2, 2.6)]
BED = (-0.6, 9.2, -1)
CAT, DOG = (-2.05, 10.35, 0.75), (0.85, 10.35, 0.7)
HEAD = (1.32, 1.16, 0.62)  # half the width, height and depth of both heads

# What the pictures show: from where, looking at what, the lens and the size.
VIEWS = {
    "pettower": ((-6, 8.5, 21), (0, 5.8, 0), 40, (760, 900)),
    "pettower-close": ((1.5, 10.5, 8), (-0.6, 9.9, 0), 40, (900, 600)),
}

# Blender has Z up and looks along +Y.
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
pieces = {name: [] for name in COLORS}  # finished objects by colour


def turned(x=0, y=0, z=0):
    return Euler(map(math.radians, (x, y, z))).to_matrix().to_4x4()


def take(color, where):
    """The shape just made, moved from the game's directions to Blender's."""
    made = bpy.context.object
    made.data.transform(TO_BLENDER @ where)
    made.matrix_world = Matrix()
    if color:
        pieces[color].append(made)
    return made


def egg(at, size, turn=None, color=None, detail=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=detail, ring_count=detail // 2, radius=0.5)
    return take(color, Matrix.Translation(at) @ (turn or Matrix()) @ Matrix.Diagonal((*size, 1)))


def drum(at, width, height, round_by, turn=None, color=None):
    """An upright disc or post with round edges."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=width / 2, depth=height)
    made = bpy.context.object
    bend(made, "BEVEL", width=round_by, segments=5, limit_method="ANGLE")
    return take(color, Matrix.Translation(at) @ (turn or Matrix()) @ turned(x=90))


def slab(at, size, round_by):
    bpy.ops.mesh.primitive_cube_add(size=1)
    made = bpy.context.object
    made.data.transform(Matrix.Diagonal((*size, 1)))
    bend(made, "BEVEL", width=round_by, segments=6)
    return take(None, Matrix.Translation(at))


def ring(at, width, thick, turn=None, color=None, around=32, across=10):
    """A ring that lies flat; width is from the middle of one side to the other."""
    bpy.ops.mesh.primitive_torus_add(
        major_radius=width / 2, minor_radius=thick / 2, major_segments=around, minor_segments=across
    )
    return take(color, Matrix.Translation(at) @ (turn or Matrix()) @ turned(x=90))


def line(points, thick, color):
    """A soft string through these points, with round ends."""
    curve = bpy.data.curves.new("line", "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution = "3D", thick / 2, 2
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, place in zip(spline.points, points):
        point.co = (*place, 1)
    holder = bpy.data.objects.new("line", curve)
    mesh = bpy.data.meshes.new_from_object(holder)
    bpy.data.objects.remove(holder)
    made = bpy.data.objects.new("line", mesh)
    bpy.context.collection.objects.link(made)
    bpy.context.view_layer.objects.active = made
    take(color, Matrix())
    for end in (points[0], points[-1]):
        egg(end, (thick,) * 3, color=color, detail=8)


def bend(made, kind, **settings):
    """Adds a modifier and applies it at once."""
    modifier = made.modifiers.new(kind, kind)
    for name, value in settings.items():
        setattr(modifier, name, value)
    bpy.context.view_layer.objects.active = made
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def join(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for item in objects:
        item.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    return bpy.context.object


def count(made):
    made.data.calc_loop_triangles()
    return len(made.data.loop_triangles)


def melt(color, objects, smooth=8, lumps=0.0, voxel=VOXEL):
    """Joins closed shapes into one skin without seams, like something stuffed."""
    made = join(objects)
    bend(made, "REMESH", mode="VOXEL", voxel_size=voxel)
    bend(made, "SMOOTH", factor=0.5, iterations=smooth)
    if lumps:
        texture = bpy.data.textures.new("lumps", "CLOUDS")
        texture.noise_scale = 0.9
        bend(made, "DISPLACE", texture=texture, strength=lumps, mid_level=0.5)
    pieces[color].append(made)
    return made


def cloud(puffs, y):
    shapes = []
    for x, z, width in puffs:
        shapes.append(egg((x, y, z), (width * 1.08, 0.95, width * 1.08)))
        shapes.append(drum((x, y, z), width * 0.86, 0.74, 0.3))
    melt("cloud", shapes, smooth=10, lumps=0.07)


def tower():
    # The base, the posts and the half moon: thick and round, like stuffed fabric.
    melt("plush", [slab((0, 0.34, 0), (8, 0.68, 5.4), 0.32)], smooth=6, lumps=0.05)
    for x, z, low, high in ((-3.1, -1.4, 0.4, HIGH), (3.2, -1.4, 0.4, HIGH)):
        shapes = [drum((x, (low + high) / 2, z), 1.0, high - low, 0.1)]
        # A soft collar where a post meets something.
        for y in (0.72, LOW - 0.42, LOW + 0.42, HIGH - 0.42):
            shapes.append(ring((x, y, z), 0.95, 0.34))
        melt("plush", shapes, smooth=5, lumps=0.04)
    moon = [egg((2.5, LOW - 0.35, -0.5), (3.1, 0.85, 3.1)), egg((1.5, LOW - 0.35, 0.8), (2.1, 0.8, 2.1))]
    moon.append(drum((2.5, LOW - 0.35, -0.5), 2.5, 0.66, 0.3))
    melt("plush", moon, lumps=0.05)
    cloud(LOW_PUFFS, LOW)
    cloud(HIGH_PUFFS, HIGH)

    # Two posts wound with thick rope.
    for x, z, low, high in ((0.4, 0.6, 0.6, LOW - 0.2), (BED[0], BED[2], HIGH + 0.3, BED[1] - 0.2)):
        drum((x, (low + high) / 2, z), 0.92, high - low, 0.05, color="rope")
        steps = round((high - low) / 0.2)
        for index in range(steps):
            y = low + (index + 0.5) * (high - low) / steps
            ring((x, y, z), 0.94, 0.21, color="rope", around=22, across=6)

    # The tunnel: a stuffed roll with a fat rim on both ends, and a pillow inside.
    middle, forward = Vector((1.75, HIGH - 1.58, -0.8)), turned(x=90)
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=1.17, depth=2.2, end_fill_type="NOTHING")
    roll = bpy.context.object
    bend(roll, "SOLIDIFY", thickness=0.26, offset=0)
    take(None, Matrix.Translation(middle))
    rims = [ring(middle + Vector((0, 0, side * 1.1)), 2.34, 0.42, forward) for side in (-1, 1)]
    melt("plush", [roll, *rims], smooth=4, voxel=0.06)
    melt("cushion", [egg(middle + Vector((0, -0.78, 0.1)), (1.7, 0.6, 2.3))], smooth=4, lumps=0.05)

    # The bed on top: a fat round edge and a thick pillow.
    melt("plush", [ring(BED, 2.7, 0.95), drum(BED, 2.9, 0.6, 0.2)], smooth=8, lumps=0.05)
    melt("cushion", [egg((BED[0], BED[1] + 0.35, BED[2]), (2.5, 0.7, 2.5))], lumps=0.05)

    # Two pillows at the back of the lower cloud, leaning against each other.
    for x, z, lean, spin in ((-1.9, -1.05, -24, 12), (-0.45, -1.0, -20, -14)):
        turn = turned(y=spin) @ turned(x=lean)
        corners = [egg((0, 0, 0), (1.55, 1.3, 0.75))]
        for side in (-1, 1):
            for up in (-1, 1):
                corners.append(egg((side * 0.58, up * 0.46, 0), (0.55, 0.5, 0.34)))
        for corner in corners:
            corner.data.transform(TO_BLENDER @ Matrix.Translation((x, LOW + 0.98, z)) @ turn @ TO_BLENDER.inverted())
        melt("cushion", corners, smooth=7, voxel=0.06)
    blanket()


def blanket():
    """Hangs over the front edge of the lower cloud, with a fringe of little pompoms."""
    width, columns = 1.9, 16
    # From on top of the cloud, over the edge and down: height and depth.
    path = [(3.5, 0.5), (3.52, 0.95), (3.5, 1.4), (3.46, 1.9), (3.4, 2.4), (3.28, 2.78)]
    path += [(3.02, 3.0), (2.7, 3.03), (2.35, 3.0), (2.0, 2.98), (1.7, 3.0)]
    corners, faces = [], []
    for row, (y, z) in enumerate(path):
        for column in range(columns + 1):
            along = column / columns
            wave = math.sin(along * math.tau * 2.5) * 0.09 * (row / len(path)) ** 1.5
            corners.append((-1.35 + (along - 0.5) * width * (1 + 0.012 * row), y, z + wave))
            if row and column:
                here = row * (columns + 1) + column
                faces.append((here, here - 1, here - columns - 2, here - columns - 1))
    mesh = bpy.data.meshes.new("blanket")
    mesh.from_pydata(corners, [], faces)
    made = bpy.data.objects.new("blanket", mesh)
    bpy.context.collection.objects.link(made)
    bpy.context.view_layer.objects.active = made
    bend(made, "SUBSURF", levels=1)
    bend(made, "SOLIDIFY", thickness=0.17, offset=0)
    take(None, Matrix())
    melt("blanket", [made], smooth=3, voxel=0.05)
    for index in range(7):
        x = -1.35 + (index / 6 - 0.5) * width * 1.08
        egg((x, 1.58, 3.02), (0.27, 0.27, 0.27), color="cloud", detail=10)


def head_point(x, y, out=0.0):
    """A place on the front of a head, by its distance from the middle."""
    a, b, c = HEAD
    return Vector((x, y, c * math.sqrt(max(0, 1 - (x / a) ** 2 - (y / b) ** 2)) + out))


def face(at, tilt, build):
    """Runs build, then moves what it made to its place. It is made around 0, 0, 0."""
    before = {name: set(items) for name, items in pieces.items()}
    build()
    where = Matrix.Translation(at) @ turned(z=tilt)
    for name, items in pieces.items():
        for made in items:
            if made not in before[name]:
                made.data.transform(TO_BLENDER @ where @ TO_BLENDER.inverted())


def sleepy(cheek_y=-0.32):
    """Closed, smiling eyes and pink cheeks."""
    for side in (-1, 1):
        arc = []
        for step in range(9):
            angle = math.pi * (1.12 + 0.76 * step / 8)
            arc.append(head_point(side * 0.56 + 0.26 * math.cos(angle), 0.2 + 0.24 * math.sin(angle), 0.02))
        line(arc, 0.085, "ink")
        egg(head_point(side * 0.86, cheek_y, -0.02), (0.42, 0.28, 0.12), turned(y=side * 42), "blush", 14)


def smile(y, size):
    for side in (-1, 1):
        arc = []
        for step in range(7):
            angle = math.pi * (1 + step / 6)
            arc.append(head_point(side * size + size * math.cos(angle), y + size * 0.9 * math.sin(angle), 0.02))
        line(arc, 0.065, "ink")


def cat():
    shapes = [egg((0, 0, 0), [2 * half for half in HEAD], detail=40)]
    for side in (-1, 1):
        # Round-tipped ears, wide at the foot.
        for step in range(6):
            size = 0.86 - step * 0.115
            shapes.append(egg((side * (0.72 + step * 0.05), 0.72 + step * 0.13, -0.05), (size, size, 0.42)))
        egg((side * 0.84, 1.1, 0.13), (0.36, 0.5, 0.14), turned(z=side * -16), "blush", 14)
    melt("ginger", shapes, smooth=5, voxel=0.06)
    for x, long in ((-0.27, 0.36), (0, 0.5), (0.27, 0.36)):
        stripe = [head_point(x, 0.98 - long * step / 5, 0.0) for step in range(6)]
        line(stripe, 0.12, "caramel")
    sleepy()
    egg(head_point(0, -0.12, 0.02), (0.24, 0.17, 0.14), color="blush", detail=12)
    smile(-0.24, 0.13)
    for side in (-1, 1):
        for index in (0, 1):
            y = -0.14 - index * 0.2
            line([head_point(side * 1.08, y, 0.02), Vector((side * 1.62, y + 0.1 - index * 0.16, 0.34))], 0.045, "ink")


def dog():
    melt("cream", [egg((0, 0, 0), [2 * half for half in HEAD], detail=40)], smooth=3, voxel=0.06)
    # A patch around one eye: a little further out than the head.
    egg(head_point(0.54, 0.22, -0.13), (0.98, 0.95, 0.38), turned(y=24, x=-8), "caramel", 20)
    for side in (-1, 1):
        ear = [egg((side * (1.08 + 0.05 * step), 0.62 - step * 0.26, 0.14), (0.5 + 0.055 * step, 0.62, 0.42)) for step in range(6)]
        melt("cocoa", ear, smooth=5, voxel=0.06)
    muzzle = [egg(head_point(side * 0.21, -0.42, -0.02), (0.6, 0.5, 0.36)) for side in (-1, 1)]
    melt("cloud", muzzle, smooth=2, voxel=0.05)
    egg(head_point(0, -0.2, 0.16), (0.36, 0.25, 0.2), color="ink", detail=14)
    egg(head_point(0, -0.76, 0.06), (0.27, 0.32, 0.14), color="blush", detail=12)
    arcs = []
    for side in (-1, 1):
        for step in range(9):
            angle = math.pi * (1.12 + 0.76 * step / 8)
            place = head_point(side * 0.56 + 0.26 * math.cos(angle), 0.24 + 0.24 * math.sin(angle), 0.03)
            if side > 0:
                place.z += 0.08  # on top of the patch
            arcs.append(place)
        line(arcs[-9:], 0.085, "ink")
        egg(head_point(side * 0.84, -0.3, -0.02), (0.4, 0.27, 0.12), turned(y=side * 42), "blush", 14)


def toys():
    """A stuffed star and a pompom on strings below the heads."""
    star_at, ball_at = (-3.0, 8.35, 1.05), (1.85, 8.55, 1.05)
    line([(-3.0, 9.6, 0.75), (-3.0, star_at[1] + 0.3, 1.05)], 0.05, "rope")
    line([(1.85, 9.55, 0.7), (1.85, ball_at[1] + 0.2, 1.05)], 0.05, "rope")
    shapes = [egg(star_at, (0.42, 0.42, 0.3))]
    for index in range(5):
        angle = math.tau * index / 5
        for step in range(5):
            out, size = 0.08 + step * 0.065, 0.3 - step * 0.042
            place = Vector(star_at) + Vector((math.sin(angle) * out, math.cos(angle) * out, 0))
            shapes.append(egg(place, (size, size, size * 0.8), detail=12))
    melt("gold", shapes, smooth=3, voxel=0.035)
    egg(ball_at, (0.5, 0.5, 0.5), color="blush", detail=16)


def finish(prefix="PetTower_"):
    """One light mesh for every colour."""
    made = {}
    for name, (rgb, limit) in COLORS.items():
        whole = join(pieces[name])
        if limit and count(whole) > limit:
            bend(whole, "DECIMATE", ratio=limit / count(whole))
        bend(whole, "TRIANGULATE")
        whole.data.transform(whole.matrix_world)
        whole.matrix_world = Matrix()
        whole.name = whole.data.name = f"{prefix}{name}"
        for polygon in whole.data.polygons:
            polygon.use_smooth = True
        made[name] = whole
        look = bpy.data.materials.new(name)
        look.use_nodes = True
        shader = look.node_tree.nodes["Principled BSDF"]
        light = [((c / 255 + 0.055) / 1.055) ** 2.4 for c in rgb]
        shader.inputs["Base Color"].default_value = (*light, 1)
        shader.inputs["Roughness"].default_value = 0.95
        whole.data.materials.clear()
        whole.data.materials.append(look)
    return made


def export(folder, made, file="pettower"):
    centres, total = {}, 0
    back = TO_BLENDER.inverted()
    for name, whole in made.items():
        points = [back @ corner.co for corner in whole.data.vertices]
        low = Vector([min(point[axis] for point in points) for axis in range(3)])
        high = Vector([max(point[axis] for point in points) for axis in range(3)])
        middle = list((low + high) / 2)
        centres[whole.name] = {
            "at": middle,
            "inFile": middle,
            "size": list(high - low),
            "color": list(COLORS[name][0]),
        }
        total += count(whole)
        print(f"{whole.name}: {count(whole)} triangles")
    print(f"TOTAL: {total} triangles")
    bpy.ops.object.select_all(action="DESELECT")
    for whole in made.values():
        whole.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(folder / f"{file}.glb"), export_format="GLB", use_selection=True, export_yup=True
    )
    (folder / f"{file}-centres.json").write_text(json.dumps(centres, indent=1) + "\n")


def pictures(folder, views):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 40, True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("sky")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (1, 0.93, 0.92, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    bpy.ops.mesh.primitive_plane_add(size=200)
    lamp = bpy.data.lights.new("lamp", "AREA")
    lamp.energy, lamp.size = 1500, 8
    holder = bpy.data.objects.new("lamp", lamp)
    scene.collection.objects.link(holder)

    def aim(item, eye, look):
        item.location = TO_BLENDER @ Vector(eye)
        way = TO_BLENDER @ Vector(look) - item.location
        item.rotation_euler = way.to_track_quat("-Z", "Y").to_euler()

    aim(holder, (-7, 15, 11), (0, 5, 0))
    for name, (eye, look, lens, size) in views.items():
        camera = bpy.data.cameras.new(name)
        camera.lens = lens
        holder = bpy.data.objects.new(name, camera)
        scene.collection.objects.link(holder)
        aim(holder, eye, look)
        scene.camera = holder
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = str(folder / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def main():
    options = sys.argv[sys.argv.index("--") + 1 :]
    folder = Path(options[0]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    tower()
    face(CAT, 5, cat)
    face(DOG, -5, dog)
    toys()
    made = finish()
    export(folder, made)
    # How high a pet sits: the top of the lower cloud under it.
    hit, place, _, _ = made["cloud"].ray_cast(TO_BLENDER @ Vector((-1.3, 5, 1.1)), Vector((0, 0, -1)))
    print(f"SEAT: {place.z if hit else None}")
    if "pictures" in options:
        pictures(folder, VIEWS)


if __name__ == "__main__":  # helpergirl.py uses the tools in here too
    main()
