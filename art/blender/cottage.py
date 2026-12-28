"""Models the cottage's detailed tiles, windows, door and flowers.

    blender -b -P art/blender/cottage.py -- OUTPUT_FOLDER [pictures]
It writes cottage.fbx, with one object for every colour, and cottage-centres.json, which tells
tools/take-model.luau where each object belongs. With "pictures" it also draws the house before
and after. Everything is measured like in the game: studs, Y up, the front faces +Z.

cottage.json holds the parts of the simple cottage the game had before. The details go exactly
where its simple tiles, frames and plants were.
"""

import json
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

SCALE = 1.4  # MODELLED_SCALE in HouseBuilder.luau; the numbers copied from there are multiplied by it
FRONT = 14.5
WINDOW_X, WINDOW_WIDTH, WINDOW_LOW, WINDOW_SPRING, WINDOW_HIGH = 11.6, 9, 2.8, 7.6, 9.8
DOOR_WIDTH, DOOR_SPRING = 10, 7.3

WHITE = (1, 0.985, 0.975)
LEAF = (0.36, 0.6, 0.36)
LEAF_LIGHT = (0.52, 0.74, 0.44)
PETALS = [(0.98, 0.6, 0.76), (1, 0.8, 0.88), (1, 0.97, 0.97), (0.93, 0.42, 0.62)]
CENTRE = (1, 0.82, 0.4)
GLOW = (1, 0.86, 0.6)

# Blender has Z up and looks along +Y.
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
random.seed(7)
materials = {}
triangles = {}


def linear(value):
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def material(color, glows=False, clear=0.0, roughness=0.6):
    key = (tuple(round(c, 3) for c in color), glows, round(clear, 2), roughness)
    if key not in materials:
        made = bpy.data.materials.new("Paint")
        made.use_nodes = True
        shader = made.node_tree.nodes["Principled BSDF"]
        rgba = (*(linear(c) for c in color), 1)
        shader.inputs["Base Color"].default_value = rgba
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Alpha"].default_value = 1 - clear
        if glows:
            shader.inputs["Emission Color"].default_value = rgba
            shader.inputs["Emission Strength"].default_value = 1.1
        materials[key] = made
    return materials[key]


def new_mesh(name, verts, faces, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()
    return mesh


def place(name, mesh, at, paint, collection):
    made = bpy.data.objects.new(name, mesh)
    made.matrix_world = TO_BLENDER @ at
    if not mesh.materials:
        mesh.materials.append(None)
    made.material_slots[0].link = "OBJECT"
    made.material_slots[0].material = paint
    made["group"] = name
    collection.objects.link(made)
    mesh.calc_loop_triangles()
    triangles[name] = triangles.get(name, 0) + len(mesh.loop_triangles)
    return made


def shift(x, y, z):
    return Matrix.Translation((x * SCALE, y * SCALE, z * SCALE))


# --- The simple parts, as Roblox draws them ---


def simple_mesh(shape, size, rows=12, count=20):
    x, y, z = (s / 2 for s in size)
    if shape == "Wedge":
        verts = [(-x, -y, -z), (x, -y, -z), (-x, -y, z), (x, -y, z), (-x, y, z), (x, y, z)]
        return new_mesh("Wedge", verts, [(0, 1, 3, 2), (2, 3, 5, 4), (0, 4, 5, 1), (0, 2, 4), (1, 5, 3)])
    if shape == "Cylinder":
        count, verts = 32, []
        for side in (-x, x):
            for i in range(count):
                a = i / count * math.tau
                verts.append((side, y * math.cos(a), y * math.sin(a)))
        faces = [(i, (i + 1) % count, count + (i + 1) % count, count + i) for i in range(count)]
        return new_mesh("Disc", verts, faces + [tuple(range(count)), tuple(range(count, 2 * count))])
    if shape == "Ball":
        verts, faces = [], []
        for r in range(rows + 1):
            up = r / rows * math.pi
            for i in range(count):
                a = i / count * math.tau
                verts.append((x * math.sin(up) * math.cos(a), x * math.cos(up), x * math.sin(up) * math.sin(a)))
        for r in range(rows):
            for i in range(count):
                j = (i + 1) % count
                faces.append((r * count + i, r * count + j, (r + 1) * count + j, (r + 1) * count + i))
        return new_mesh("Ball", verts, faces, True)
    verts = [(sx, sy, sz) for sx in (-x, x) for sy in (-y, y) for sz in (-z, z)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return new_mesh("Block", verts, faces)


def frame_of(part):
    x, y, z, *r = part["at"]
    return Matrix(((r[0], r[1], r[2], x), (r[3], r[4], r[5], y), (r[6], r[7], r[8], z), (0, 0, 0, 1)))


def add_simple(part, collection):
    if part["clear"] < 0.99:
        paint = material(part["color"], part["glows"], part["clear"])
        place(part["name"], simple_mesh(part["shape"], part["size"]), frame_of(part), paint, collection)


# --- Roof ---


def tile_rows(part, collection):
    """Two rows of rounded tiles in place of one flat board, running down the slope."""
    at = frame_of(part)
    x, z = part["size"][0], part["size"][2]
    downhill = max((0, 2), key=lambda axis: abs(at[1][axis]))
    sign = -1 if at[1][downhill] > 0 else 1
    length, width = (x, z) if downhill == 0 else (z, x)

    def point(across, down, up):
        return (sign * down, up, across) if downhill == 0 else (across, up, sign * down)

    verts, faces = [], []
    step = length / 2
    count = max(2, round(width / 2.5))
    wide = width / count
    for row in range(2):
        top = -length / 2 + row * step - 0.35
        bottom = -length / 2 + (row + 1) * step + 0.22
        # Every other row starts with half a tile, like bricks.
        edges = [0.0]
        while edges[-1] < width - 0.01:
            first = wide / 2 if row and len(edges) == 1 else wide
            edges.append(min(width, edges[-1] + first))
        for left, right in zip(edges, edges[1:]):
            middle, half = (left + right) / 2 - width / 2, (right - left) / 2 - 0.035
            curve = min(half, step * 0.62)
            outline = [(-half, top), (-half, bottom - curve)]
            for i in range(1, 6):
                a = i / 6 * math.pi
                outline.append((-half * math.cos(a), bottom - curve + curve * math.sin(a)))
            outline += [(half, bottom - curve), (half, top)]
            start, n = len(verts), len(outline)
            for inset, thick in ((0, 0), (0.1, 0.2)):
                for across, down in outline:
                    lift = 0.3 * (down - top) / (bottom - top) - 0.12
                    pulled = across * (1 - inset / max(half, 0.2))
                    lower = down - inset if down > bottom - curve else down
                    verts.append(point(middle + pulled, lower, lift + thick))
            for i in range(n - 1):
                faces.append((start + i, start + i + 1, start + n + i + 1, start + n + i))
            faces.append(tuple(start + n + i for i in range(n)))
    mesh = new_mesh("RoofTiles", verts, faces)
    mesh.validate()
    name = "TilesLight" if part["color"][1] > 0.51 else "TilesDark"
    place(name, mesh, at, material(part["color"], roughness=0.5), collection)


def ridge(start, end, paint, collection):
    """Round caps along the top of a roof, each a bit over the next."""
    along = end - start
    count = max(3, round(along.length / 2))
    piece = along.length / count
    sides = 8
    verts, faces = [], []
    for i in range(count):
        first = len(verts)
        for z, radius in ((i * piece - 0.15, 0.68), ((i + 1) * piece, 0.85), ((i + 1) * piece, 0.6)):
            for k in range(sides + 1):
                a = -0.35 + k / sides * (math.pi + 0.7)
                verts.append((radius * math.cos(a), radius * math.sin(a) * 0.8, z))
        for ring in range(2):
            for k in range(sides):
                a = first + ring * (sides + 1) + k
                faces.append((a, a + 1, a + sides + 2, a + sides + 1))
    turned = along.to_track_quat("Z", "Y").to_matrix().to_4x4()
    # Keep "up" up, whichever way the ridge runs.
    if abs(along.normalized().x) > 0.9:
        turned = Matrix.Rotation(math.copysign(math.pi / 2, along.x), 4, "Y")
    elif abs(along.normalized().z) > 0.9:
        turned = Matrix.Identity(4) if along.z > 0 else Matrix.Rotation(math.pi, 4, "Y")
    mesh = new_mesh("Ridge", verts, faces, True)
    place("Ridge", mesh, Matrix.Translation(start) @ turned, paint, collection)


# --- Windows and door ---


def arch(width, low, spring, high, steps=16):
    """The outline of an arched opening, from its bottom left over the top."""
    half = width / 2
    points = [Vector((-half, low))]
    for i in range(steps + 1):
        a = math.pi - i / steps * math.pi
        points.append(Vector((half * math.cos(a), spring + (high - spring) * math.sin(a))))
    points.append(Vector((half, low)))
    return points


def arch_height(x, width, spring, high):
    return spring + (high - spring) * math.sqrt(max(0, 1 - (2 * x / width) ** 2))


def molding(name, outline, profile, closed, at, paint, collection):
    """Sweeps a profile of (outwards, forwards) points along an outline."""
    count, size = len(outline), len(profile)
    verts, faces = [], []
    for i, point in enumerate(outline):
        before = outline[i - 1] if closed or i else None
        after = outline[(i + 1) % count] if closed or i < count - 1 else None
        sides = []
        for a, b in ((before, point), (point, after)):
            if a is not None and b is not None and (b - a).length > 1e-6:
                way = (b - a).normalized()
                sides.append(Vector((-way.y, way.x)))
        out = sum(sides, Vector((0, 0))).normalized()
        stretch = 1 / max(0.5, out.dot(sides[0]))
        for away, forward in profile:
            spot = point + out * away * stretch
            verts.append((spot.x * SCALE, spot.y * SCALE, forward * SCALE))
    for i in range(count if closed else count - 1):
        j = (i + 1) % count
        for k in range(size):
            m = (k + 1) % size
            faces.append((i * size + k, i * size + m, j * size + m, j * size + k))
    if not closed:
        faces += [tuple(range(size)), tuple(range((count - 1) * size, count * size))]
    place(name, new_mesh(name, verts, faces), at, paint, collection)


def spandrels(width, spring, high, at, paint, collection):
    """The bits of wall that make a square opening round at the top."""
    verts, faces, steps = [], [], 12
    for side in (-1, 1):
        for depth in (-0.45, 0.45):
            start = len(verts)
            verts.append((side * width / 2 * SCALE, (high + 0.02) * SCALE, depth * SCALE))
            for i in range(steps + 1):
                x = side * width / 2 * math.cos(i / steps * math.pi / 2)
                verts.append((x * SCALE, arch_height(x, width, spring, high) * SCALE, depth * SCALE))
            faces += [(start, start + i + 1, start + i + 2) for i in range(steps)]
        back, front = len(verts) - 2 * (steps + 2), len(verts) - (steps + 2)
        faces += [(back + i, back + i + 1, front + i + 1, front + i) for i in range(1, steps + 1)]
    place("ArchWall", new_mesh("ArchWall", verts, faces), at, paint, collection)


def slab(name, size, at, paint, collection, bevel=0.12):
    """A block with soft edges."""
    verts, faces = [], []
    x, y, z = (s / 2 * SCALE for s in size)
    b = min(bevel * SCALE, x * 0.6, y * 0.6, z * 0.6)
    for sy, inset in ((-y, b), (-y + b, 0), (y - b, 0), (y, b)):
        w, d = x - inset, z - inset
        c = min(b, w * 0.5, d * 0.5)
        verts += [
            (px, sy, pz)
            for px, pz in (
                (w, d - c), (w - c, d), (-w + c, d), (-w, d - c),
                (-w, -d + c), (-w + c, -d), (w - c, -d), (w, -d + c),
            )
        ]
    for ring in range(3):
        for i in range(8):
            j = (i + 1) % 8
            faces.append((ring * 8 + i, ring * 8 + j, ring * 8 + 8 + j, ring * 8 + 8 + i))
    faces += [tuple(range(8)), tuple(range(24, 32))]
    place(name, new_mesh(name, verts, faces), at, paint, collection)


def window(x, wall, collection):
    white = material(WHITE, roughness=0.45)
    at = shift(x, 0, FRONT)
    outline = arch(WINDOW_WIDTH, WINDOW_LOW, WINDOW_SPRING, WINDOW_HIGH)
    profile = [(-0.28, -0.3), (-0.28, 0.5), (-0.12, 0.62), (0.08, 0.62), (0.16, 0.78), (0.44, 0.78), (0.56, 0.62), (0.56, 0.4)]
    molding("WindowFrame", outline, profile, True, at, white, collection)
    spandrels(WINDOW_WIDTH, WINDOW_SPRING, WINDOW_HIGH, at, wall, collection)
    for bar in (-1.5, 1.5):
        top = arch_height(bar, WINDOW_WIDTH, WINDOW_SPRING, WINDOW_HIGH)
        height = top - WINDOW_LOW
        slab("WindowBar", (0.2, height, 0.3), at @ shift(bar, WINDOW_LOW + height / 2, 0.2), white, collection, 0.05)
    for y in (5.1, WINDOW_SPRING):
        slab("WindowBar", (WINDOW_WIDTH, 0.2, 0.3), at @ shift(0, y, 0.22), white, collection, 0.05)
    slab("WindowSill", (WINDOW_WIDTH + 2, 0.45, 1.3), at @ shift(0, WINDOW_LOW - 0.35, 0.75), white, collection)
    for side in (-1, 1):
        slab("WindowBracket", (0.5, 0.8, 0.8), at @ shift(side * 4, WINDOW_LOW - 0.95, 0.65), white, collection)
    slab("Keystone", (0.9, 1.2, 0.5), at @ shift(0, WINDOW_HIGH + 0.3, 0.75), white, collection)


def doorway(wall, collection):
    at = shift(0, 0, FRONT)
    outline = arch(DOOR_WIDTH, 0, DOOR_SPRING, WINDOW_HIGH, 20)
    profile = [(-0.3, -0.45), (-0.3, 0.6), (-0.1, 0.8), (0.35, 0.8), (0.5, 0.95), (0.8, 0.95), (0.95, 0.75), (0.95, 0.4)]
    molding("DoorFrame", outline, profile, False, at, material(WHITE, roughness=0.45), collection)
    tube = [(0.12 + 0.11 * math.cos(a), 0.84 + 0.11 * math.sin(a)) for a in (i / 6 * math.tau for i in range(6))]
    molding("DoorGlow", outline, tube, False, at, material(GLOW, True), collection)
    spandrels(DOOR_WIDTH, DOOR_SPRING, WINDOW_HIGH, at, wall, collection)


def gable_cap(x, y, z, size, collection):
    """Hides the gap where the two white boards of a roof peak meet."""
    at = shift(x, y, z) @ Matrix.Rotation(math.pi / 4, 4, "Z")
    slab("GableCap", (size, size, 0.4), at, material(WHITE, roughness=0.45), collection)


# --- Plants ---


def around(count):
    """Directions spread evenly over a ball."""
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        a = i * 2.39996
        flat = math.sqrt(1 - y * y)
        yield Vector((flat * math.cos(a), y, flat * math.sin(a)))


def leafy_ball(name, count, size):
    """Leaves that point outwards and a little down, around a ball half a stud in radius."""
    verts, faces = [], []
    for way in around(count):
        way = (way + Vector([random.uniform(-0.2, 0.2) for _ in range(3)])).normalized()
        side = way.cross(Vector((0, 1, 0.01))).normalized()
        tip = side.cross(way).normalized()
        turned = random.uniform(-0.9, 0.9) + math.pi
        long = tip * math.cos(turned) + side * math.sin(turned)
        wide = way.cross(long)
        root = way * 0.4
        length, width = size * random.uniform(0.85, 1.2), size * 0.36
        start = len(verts)
        verts += [
            root,
            root + long * length * 0.45 + wide * width + way * 0.1,
            root + long * length + way * 0.12,
            root + long * length * 0.45 - wide * width + way * 0.1,
            root + long * length * 0.5 + way * 0.05,
        ]
        around_leaf = [(start + a, start + b, start + 4) for a, b in ((0, 1), (1, 2), (2, 3), (3, 0))]
        # The front of every leaf has to look away from the bush.
        p, q, r = (verts[i] for i in around_leaf[1])
        if (q - p).cross(r - p).dot(way) < 0:
            around_leaf = [face[::-1] for face in around_leaf]
        faces += around_leaf
    return new_mesh(name, verts, faces)


def blossom():
    """A flower half a stud in radius that faces +Z: two rings of cupped petals."""
    verts, faces = [], []
    for ring, count, length, cup in ((0, 6, 0.5, 0.12), (1, 5, 0.33, 0.2)):
        for i in range(count):
            a = (i + ring * 0.5) / count * math.tau
            out = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-math.sin(a), math.cos(a), 0))
            wide = length * (0.6 if ring == 0 else 0.62)
            up = Vector((0, 0, 1))
            base = up * ring * 0.09
            start = len(verts)
            verts += [
                base,
                base + out * length * 0.6 + side * wide + up * cup,
                base + out * length * 0.93 + side * wide * 0.6 + up * cup * 1.3,
                base + out * length + up * cup * 1.1,
                base + out * length * 0.93 - side * wide * 0.6 + up * cup * 1.3,
                base + out * length * 0.6 - side * wide + up * cup,
                base + out * length * 0.6 + up * cup * 0.45,
            ]
            faces += [(start + k, start + k % 6 + 1 if k < 6 else start, start + 6) for k in range(1, 6)]
            faces += [(start, start + 1, start + 6), (start + 5, start, start + 6)]
    faces = [face for face in faces if len(set(face)) == 3]
    return new_mesh("Petals", verts, faces, True)


def plants(parts, collection):
    leaves, dark = leafy_ball("Leaves", 55, 0.4), leafy_ball("Leaves", 35, 0.42)
    trimmed = leafy_ball("TopiaryLeaves", 90, 0.27)
    petals, heart = blossom(), simple_mesh("Ball", (0.2, 0.2, 0.2), 4, 6)
    green, light = material(LEAF), material(LEAF_LIGHT)
    shade = material([c * 0.75 for c in LEAF])
    ball = simple_mesh("Ball", (0.84, 0.84, 0.84), 6, 10)

    def flower(spot, facing, size, index):
        at = Matrix.Translation(spot) @ facing.to_track_quat("Z", "Y").to_matrix().to_4x4()
        at = at @ Matrix.Rotation(random.uniform(0, 1), 4, "Z") @ Matrix.Scale(size, 4)
        place(f"Petals{index % 4 + 1}", petals, at, material(PETALS[index % 4], roughness=0.7), collection)
        place("FlowerHeart", heart, at @ Matrix.Translation((0, 0, 0.17)), material(CENTRE), collection)

    count = 0
    for part in parts:
        spot, size = Vector(part["at"][:3]), part["size"][0]
        if part["name"] in ("Bush", "Topiary"):
            is_bush = part["name"] == "Bush"
            base = Matrix.Translation(spot) @ Matrix.Rotation(random.uniform(0, 6), 4, "Y") @ Matrix.Scale(size * 1.06, 4)
            place("LeafCore", ball, base, shade, collection)
            place("Leaves", leaves if is_bush else trimmed, base, green, collection)
            place("LeavesLight", dark if is_bush else trimmed, base @ Matrix.Rotation(1, 4, "Y"), light, collection)
            if is_bush:
                for _ in range(2):
                    way = Vector((random.uniform(-0.8, 0.8), random.uniform(0.1, 0.9), 0.8)).normalized()
                    flower(spot + way * size * 0.56, way, 0.62, count)
                    count += 3
        elif part["name"] == "Bloom":
            way = Vector((random.uniform(-0.4, 0.4), random.uniform(0.2, 0.7), 1)).normalized()
            flower(spot + way * 0.25, way, 1.25, count)
            count += 1


# --- Pictures ---


def write_text(words, spot, size, color, collection, width=0.0):
    curve = bpy.data.curves.new("Text", "FONT")
    curve.body, curve.size, curve.offset, curve.extrude = words, size, width, 0.05
    curve.align_x, curve.align_y, curve.space_line = "CENTER", "CENTER", 0.8
    curve.materials.append(material(color))
    made = bpy.data.objects.new("Text", curve)
    made.matrix_world = TO_BLENDER @ Matrix.Translation(spot)
    collection.objects.link(made)


def signs(house, collection):
    for part in house["parts"]:
        spot = Vector(part["at"][:3])
        if part["name"] == "Logo":
            write_text("Sweet\nParcel", spot, 3.4, WHITE, collection, 0.13)
            write_text("Sweet\nParcel", spot + Vector((0, 0, 0.1)), 3.4, (0.96, 0.55, 0.77), collection, 0.02)
        elif part["name"] == "Plate":
            write_text(house["name"], spot + Vector((0, 0, 0.4)), 2.2, WHITE, collection, 0.03)


def set_up_scene():
    scene = bpy.context.scene
    ground = simple_mesh("Block", (400, 0.4, 400))
    place("Ground", ground, Matrix.Translation((0, -0.35, 0)), material((0.62, 0.82, 0.56)), scene.collection)
    path = simple_mesh("Block", (9, 0.1, 60))
    place("Path", path, Matrix.Translation((0, -0.1, 51)), material((0.96, 0.9, 0.84)), scene.collection)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = 2.6, 0.15, (1, 0.95, 0.88)
    sun.rotation_euler = Vector((0.55, 0.75, -0.9)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(sun)
    # The lamps inside the shop.
    for x in (-13, 0, 13):
        lamp = bpy.data.objects.new("Lamp", bpy.data.lights.new("Lamp", "POINT"))
        lamp.data.energy, lamp.data.shadow_soft_size, lamp.data.color = 1900, 2, (1, 0.95, 0.86)
        lamp.matrix_world = TO_BLENDER @ Matrix.Translation((x, 13, 3))
        scene.collection.objects.link(lamp)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    sky = world.node_tree.nodes["Background"].inputs
    sky[0].default_value, sky[1].default_value = (0.6, 0.8, 1, 1), 0.75
    scene.world = world
    scene.camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(scene.camera)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = -0.12
    scene.render.resolution_x, scene.render.resolution_y = 1200, 860
    use_graphics_card(scene)


def use_graphics_card(scene):
    settings = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
        try:
            settings.compute_device_type = kind
        except TypeError:
            continue
        settings.get_devices()
        if any(device.type == kind for device in settings.devices):
            for device in settings.devices:
                device.use = device.type == kind
            scene.cycles.device = "GPU"
            print("drawing with", kind)
            return


def picture(path, camera_from, towards, lens):
    scene = bpy.context.scene
    turn = TO_BLENDER.to_3x3()
    spot, target = turn @ Vector(camera_from), turn @ Vector(towards)
    scene.camera.location = spot
    scene.camera.rotation_euler = (target - spot).to_track_quat("-Z", "Y").to_euler()
    scene.camera.data.lens = lens
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


# --- For Roblox ---

TRIM = {"WindowFrame", "WindowBar", "WindowSill", "WindowBracket", "Keystone", "DoorFrame", "GableCap"}
FACING = {"Leaves", "LeavesLight", "Petals1", "Petals2", "Petals3", "Petals4"}  # already right


def export(folder, collection):
    groups = {}
    for item in list(collection.objects):
        name = "Trim" if item["group"] in TRIM else item["group"]
        groups.setdefault(name, []).append(item)
        item.name = "Used"  # so the joined object can have the name to itself
    centres, joined = {}, []
    bpy.ops.object.select_all(action="DESELECT")
    for name, items in sorted(groups.items()):
        verts, faces, smooth = [], [], []
        for item in items:
            start = len(verts)
            verts += [item.matrix_world @ v.co for v in item.data.vertices]
            for face in item.data.polygons:
                faces.append(tuple(start + i for i in face.vertices))
                smooth.append(face.use_smooth)
        mesh = new_mesh(name, verts, faces)
        mesh.polygons.foreach_set("use_smooth", smooth)
        made = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(made)
        made.select_set(True)
        bpy.context.view_layer.objects.active = made
        if name not in FACING:
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.normals_make_consistent(inside=False)
            bpy.ops.object.mode_set(mode="OBJECT")
        made.select_set(False)
        joined.append(made)
        low = [min(v[i] for v in verts) for i in range(3)]
        high = [max(v[i] for v in verts) for i in range(3)]
        x, y, z = ((a + b) / 2 for a, b in zip(low, high))
        wide, deep, tall = (b - a for a, b in zip(low, high))
        centres[name] = {"at": [x, z, -y], "size": [wide, tall, deep]}
        mesh.calc_loop_triangles()
        print(f"{name}: {len(mesh.loop_triangles)} triangles")
    for made in joined:
        made.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=str(folder / "cottage.fbx"),
        use_selection=True,
        global_scale=0.01,  # studs, not centimetres: a mesh cannot be over 2048 studs wide
        object_types={"MESH"},
        mesh_smooth_type="FACE",
        bake_anim=False,
    )
    for made in joined:
        bpy.data.objects.remove(made)
    (folder / "cottage-centres.json").write_text(json.dumps(centres, indent=1))


def is_window_bar(part):
    return part["name"] == "Bar" and part["at"][1] < 11 * SCALE and part["at"][2] < 25


def main():
    options = sys.argv[sys.argv.index("--") + 1 :]
    folder = Path(options[0]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    house = json.loads((Path(__file__).parent / "cottage.json").read_text())
    parts = house["parts"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    set_up_scene()
    groups = {}
    for name in ("Same", "Before", "After"):
        groups[name] = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(groups[name])

    replaced = {"Tiles", "RidgeCap", "Frame", "Arch", "DoorFrame", "DoorGlow", "Bush", "Bloom", "Topiary"}
    for part in parts:
        is_old = part["name"] in replaced or is_window_bar(part)
        add_simple(part, groups["Before" if is_old else "Same"])
    signs(house, groups["Same"])

    after = groups["After"]
    triangles.clear()
    wall = material([c / 255 for c in house["wall"]])
    roof = material([c / 255 * 0.93 for c in house["roof"]], roughness=0.5)
    for part in parts:
        if part["name"] == "Tiles":
            tile_rows(part, after)
    ridge(Vector((-20.7, 24.45, 0)) * SCALE, Vector((20.7, 24.45, 0)) * SCALE, roof, after)
    ridge(Vector((0, 25.75, 3.5)) * SCALE, Vector((0, 25.75, 19)) * SCALE, roof, after)
    for side in (-1, 1):
        ridge(Vector((side * 15.2, 21.35, 7.6)) * SCALE, Vector((side * 15.2, 21.35, 15.5)) * SCALE, roof, after)
        window(side * WINDOW_X, wall, after)
        gable_cap(side * 15.2, 20.3, 15.5, 0.95, after)
    gable_cap(0, 24.4, 18.95, 1.7, after)
    doorway(wall, after)
    plants(parts, after)
    print(f"TOTAL: {sum(triangles.values())} triangles")
    bpy.context.view_layer.update()
    export(folder, after)
    if "pictures" not in options:
        return

    far = ((-46, 27, 96), (0, 15, 4), 50)
    groups["After"].hide_render = True
    picture(folder / "cottage-before.png", *far)
    groups["After"].hide_render, groups["Before"].hide_render = False, True
    picture(folder / "cottage-after.png", *far)
    picture(folder / "cottage-close.png", (-25, 13, 48), (-14.5, 7.5, 20), 42)


main()
