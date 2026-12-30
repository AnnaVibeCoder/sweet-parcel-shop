"""Models the girl who helps in the shop, her two arms, and the table she works at.

    blender -b --factory-startup -P art/blender/helpergirl.py -- OUTPUT_FOLDER PATH_TO_SCULTA [pictures]
It writes helpergirl.glb and helpergirl-centres.json for tools/take-model.luau. The arms are models
of their own, so that they can move; HelperModels.luau knows where the shoulders are. The table
comes from art/sculta/helper/helperdesk.sculta. The colours
of the hair, the sweater and the bows are changed there for every girl.
Measured like in the game: studs, Y up, the front faces +Z, the floor is at 0.
"""

import math
import subprocess
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
import pettower as soft  # noqa: E402
from pettower import drum, egg, line, melt, ring, slab, turned  # noqa: E402

SKIN, HAIR, KNIT = (255, 220, 196), (92, 62, 58), (190, 160, 230)
PINK, CREAM, INK = (250, 165, 190), (255, 248, 240), (80, 52, 62)
soft.COLORS = {
    "Girl_skin": (SKIN, 2600),
    "Girl_hair": (HAIR, 4600),
    "Girl_knit": (KNIT, 1600),
    "Girl_bow": (PINK, 1500),
    "Girl_skirt": (PINK, 900),
    "Girl_apron": (CREAM, 1200),
    "Girl_ink": (INK, None),
    "Girl_white": ((255, 255, 255), None),
    "Girl_blush": ((250, 165, 175), None),
    "Girl_shoes": ((236, 120, 156), 500),
    "GirlArmLeft_knit": (KNIT, 700),
    "GirlArmLeft_skin": (SKIN, 300),
    "GirlArmRight_knit": (KNIT, 700),
    "GirlArmRight_skin": (SKIN, 300),
    "HelperDesk_white": ((255, 250, 248), None),
    "HelperDesk_pink": (PINK, None),
    "HelperDesk_mint": ((190, 232, 214), None),
    "HelperDesk_kraft": ((214, 176, 132), None),
    "HelperDesk_gold": ((240, 196, 120), None),
}
soft.pieces = {name: [] for name in soft.COLORS}
HEAD, HALF = Vector((0, 4.3, 0)), Vector((1.04, 0.94, 0.92))
SHOULDER = (0.66, 3.12, 0)


def on_face(x, y, out=0.0):
    """A place on the front of the head, by its distance from the middle."""
    depth = math.sqrt(max(0, 1 - (x / HALF.x) ** 2 - (y / HALF.y) ** 2))
    return HEAD + Vector((x, y, HALF.z * depth + out))


def chain(points, sizes):
    """Eggs along a bent line, close enough to melt into one."""
    shapes, count = [], (len(points) - 1) * 5
    for step in range(count + 1):
        along = step / 5
        index = min(int(along), len(points) - 2)
        part = along - index
        at = Vector(points[index]).lerp(Vector(points[index + 1]), part)
        size = sizes[index] * (1 - part) + sizes[index + 1] * part
        shapes.append(egg(at, (size, size, size), detail=14))
    return shapes


def head():
    melt("Girl_skin", [egg(HEAD, HALF * 2, detail=40)], smooth=2, voxel=0.06)
    # The hair: a cap that sits further back, a fringe, and two pigtails.
    cap = [egg((0, 4.52, -0.26), (2.36, 2.1, 2.0), detail=40), egg((0, 3.95, -0.5), (1.95, 1.5, 1.2))]
    for x, y, tilt, long in ((-0.74, 0.42, 34, 0.86), (-0.4, 0.6, 18, 0.8), (0, 0.66, -4, 0.74), (0.4, 0.6, -20, 0.8), (0.74, 0.42, -34, 0.86)):
        cap.append(egg(on_face(x, y, -0.08), (0.52, long, 0.4), turned(z=tilt)))
    for side in (-1, 1):
        cap += chain([(side * 0.98, 4.55, 0.3), (side * 1.02, 4.1, 0.34), (side * 0.98, 3.68, 0.3)], [0.4, 0.34, 0.14])
        tail = [(side * 1.1, 4.7, -0.3), (side * 1.5, 4.66, -0.3), (side * 1.74, 4.2, -0.25), (side * 1.7, 3.66, -0.18), (side * 1.5, 3.2, -0.1), (side * 1.56, 2.96, -0.05)]
        cap += chain(tail, [0.36, 0.66, 0.8, 0.66, 0.36, 0.14])
        # A bow on each side.
        knot = Vector((side * 1.2, 4.9, 0.02))
        bow = [egg(knot, (0.26, 0.26, 0.3))]
        for wing in (-1, 1):
            turn = turned(z=wing * 14 - side * 28)
            bow.append(egg(knot + turn @ Vector((wing * 0.24, 0, 0.02)), (0.34, 0.26, 0.24), turn))
            bow.append(egg(knot + turn @ Vector((wing * 0.46, 0, 0.02)), (0.4, 0.54, 0.26), turn))
        melt("Girl_bow", bow, smooth=3, voxel=0.05)
    melt("Girl_hair", cap, smooth=5, voxel=0.06)
    for side in (-1, 1):
        eye = on_face(side * 0.38, -0.08, -0.02)
        egg(eye, (0.32, 0.44, 0.14), turned(y=side * 20), "Girl_ink", 20)
        egg(eye + Vector((0.06, 0.11, 0.07)), (0.12, 0.14, 0.05), None, "Girl_white", 12)
        egg(eye + Vector((-0.05, -0.11, 0.07)), (0.07, 0.07, 0.04), None, "Girl_white", 10)
        # Lashes: a round line over the eye that ends in a little flick outwards.
        lash = []
        for step in range(8):
            angle = math.radians(140 - step * 16)
            lash.append(on_face(side * (0.38 + 0.19 * math.cos(angle)), -0.08 + 0.25 * math.sin(angle), 0.03))
        lash.append(on_face(side * 0.66, 0.1, 0.03))
        line(lash, 0.05, "Girl_ink")
        egg(on_face(side * 0.62, -0.34, -0.02), (0.3, 0.19, 0.08), turned(y=side * 40), "Girl_blush", 14)
    mouth = [on_face(0.17 * math.cos(math.pi * (1 + step / 8)), -0.33 + 0.1 * math.sin(math.pi * (1 + step / 8)), 0.015) for step in range(9)]
    line(mouth, 0.045, "Girl_ink")


def body():
    drum((0, 3.35, 0), 0.5, 0.5, 0.05, color="Girl_skin")
    for side in (-1, 1):
        drum((side * 0.3, 0.8, 0), 0.42, 1.4, 0.1, color="Girl_skin")
        shoe = [egg((side * 0.3, 0.2, 0.1), (0.52, 0.42, 0.8)), drum((side * 0.3, 0.32, 0), 0.5, 0.4, 0.1)]
        melt("Girl_shoes", shoe, smooth=3, voxel=0.06)
    sweater = [egg((0, 2.72, 0), (1.5, 1.6, 1.15)), egg((0, 3.02, 0), (1.42, 0.7, 0.92))]
    melt("Girl_knit", sweater, smooth=5)
    ring((0, 3.38, 0.02), 0.64, 0.26, color="Girl_knit")
    skirt = [drum((0, 2.2 - step * 0.12, 0), 1.3 + step * 0.12, 0.3, 0.1) for step in range(7)]
    melt("Girl_skirt", skirt, smooth=5)
    # An apron with a heart on it.
    bib = [slab((0, 2.72, 0.42), (0.86, 0.9, 0.42), 0.14), slab((0, 1.95, 0.56), (1.15, 0.95, 0.5), 0.16)]
    melt("Girl_apron", bib, smooth=4, voxel=0.06)
    for side in (-1, 1):
        line([(side * 0.36, 3.05, 0.55), (side * 0.42, 3.3, 0.36), (side * 0.36, 3.42, 0.05)], 0.12, "Girl_apron")
    heart = [egg((side * 0.09, 2.84, 0.63), (0.24, 0.24, 0.12), detail=14) for side in (-1, 1)]
    heart += [egg((0, 2.76, 0.63), (0.26, 0.26, 0.12), turned(z=45), detail=14), egg((0, 2.68, 0.63), (0.12, 0.16, 0.12), detail=12)]
    melt("Girl_bow", heart, smooth=1, voxel=0.03)


def arms():
    for side, name in ((-1, "GirlArmLeft"), (1, "GirlArmRight")):
        # Seen from the front, her right arm is on the left; these names are by x.
        shoulder = (side * SHOULDER[0], SHOULDER[1], SHOULDER[2])
        elbow, wrist = (side * 0.84, 2.82, 0.5), (side * 0.52, 2.88, 1.02)
        melt(f"{name}_knit", chain([shoulder, elbow, wrist], [0.52, 0.46, 0.42]), smooth=4, voxel=0.06)
        hand = [egg((side * 0.45, 2.86, 1.24), (0.34, 0.28, 0.42)), egg((side * 0.3, 2.94, 1.2), (0.14, 0.16, 0.26))]
        melt(f"{name}_skin", hand, smooth=2, voxel=0.04)


def desk(folder, sculta):
    """The table is modelled in Sculta; its pieces are sorted by colour."""
    file = folder / "helperdesk.glb"
    source = Path(__file__).parent.parent / "sculta" / "helper" / "helperdesk.sculta"
    subprocess.run([sculta, "eval", "--strict", "--scene", "--out", str(file), str(source)], check=True)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(file))
    file.unlink()
    for made in [item for item in bpy.context.selected_objects if item.type == "MESH"]:
        made.data.transform(made.matrix_world)
        made.parent, made.matrix_world = None, Matrix()
        color = made.data.materials[0].name.split(".")[0]
        soft.pieces[f"HelperDesk_{color}"].append(made)


def main():
    options = sys.argv[sys.argv.index("--") + 1 :]
    folder = Path(options[0]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    head()
    body()
    arms()
    desk(folder, options[1])
    made = soft.finish("")
    soft.export(folder, made, "helpergirl")
    if "pictures" not in options:
        return
    # She stands behind her table.
    for name, whole in made.items():
        if name.startswith("HelperDesk"):
            whole.location = soft.TO_BLENDER @ Vector((0, 0, 2.1))
    views = {
        "helpergirl": ((-3.5, 6.2, 13), (0, 3.2, 0.5), 45, (800, 760)),
        "helpergirl-close": ((0.6, 4.7, 8), (0, 4.1, 0), 50, (800, 700)),
    }
    soft.pictures(folder, views)


main()
