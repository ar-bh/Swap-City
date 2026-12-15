"""Writes the prop scenes and the seven Superhot-style levels for swapcity.

Usage: python3 gen_levels.py <project_root>
Re-running overwrites props/*.tscn and levels/level_0*.tscn.
"""
import math
import os
import sys

ROOT = sys.argv[1]
TEX = "res://assets/kenney_prototype-textures/PNG"


def f(v):
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def vec(v):
    return f"Vector3({f(v[0])}, {f(v[1])}, {f(v[2])})"


def xform(pos, yaw_deg=0.0):
    c = math.cos(math.radians(yaw_deg))
    s = math.sin(math.radians(yaw_deg))
    vals = [c, 0, s, 0, 1, 0, -s, 0, c, pos[0], pos[1], pos[2]]
    return "Transform3D(" + ", ".join(f(v) for v in vals) + ")"


def write(rel, text):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)
    print("wrote", rel)


# --------------------------------------------------------------------- props

write("props/crate.tscn", f'''[gd_scene format=3]

[ext_resource type="Script" path="res://props/crate.gd" id="1_crate"]
[ext_resource type="Texture2D" uid="uid://fokaftbgjfs7" path="{TEX}/Orange/texture_05.png" id="2_tex"]

[sub_resource type="BoxShape3D" id="BoxShape3D_crate"]
size = Vector3(2.5, 2.5, 2.5)

[sub_resource type="StandardMaterial3D" id="Mat_Crate"]
albedo_color = Color(1.15, 1.1, 1.05, 1)
albedo_texture = ExtResource("2_tex")
uv1_scale = Vector3(0.4, 0.4, 0.4)
uv1_offset = Vector3(0.5, 0.5, 0.5)
uv1_triplanar = true
texture_filter = 5

[sub_resource type="BoxMesh" id="BoxMesh_crate"]
material = SubResource("Mat_Crate")
size = Vector3(2.5, 2.5, 2.5)

[sub_resource type="StandardMaterial3D" id="Mat_Outline"]
cull_mode = 1
shading_mode = 0
albedo_color = Color(0.25, 0.65, 1, 1)

[sub_resource type="BoxMesh" id="BoxMesh_outline"]
material = SubResource("Mat_Outline")
size = Vector3(2.7, 2.7, 2.7)

[node name="Crate" type="RigidBody3D" groups=["crate"]]
mass = 30.0
angular_damp = 2.0
script = ExtResource("1_crate")

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
shape = SubResource("BoxShape3D_crate")

[node name="Mesh" type="MeshInstance3D" parent="."]
mesh = SubResource("BoxMesh_crate")

[node name="Outline" type="MeshInstance3D" parent="."]
cast_shadow = 0
mesh = SubResource("BoxMesh_outline")
''')

write("props/barrel.tscn", f'''[gd_scene format=3]

[ext_resource type="Script" path="res://props/barrel.gd" id="1_barrel"]
[ext_resource type="Texture2D" uid="uid://kt7oii8mfhoc" path="{TEX}/Red/texture_08.png" id="2_tex"]

[sub_resource type="CylinderShape3D" id="CylinderShape3D_barrel"]
height = 2.2
radius = 0.85

[sub_resource type="StandardMaterial3D" id="Mat_Barrel"]
albedo_texture = ExtResource("2_tex")
uv1_scale = Vector3(0.5, 0.5, 0.5)
uv1_triplanar = true
texture_filter = 5

[sub_resource type="CylinderMesh" id="CylinderMesh_barrel"]
material = SubResource("Mat_Barrel")
top_radius = 0.85
bottom_radius = 0.85
height = 2.2

[sub_resource type="StandardMaterial3D" id="Mat_Stripe"]
shading_mode = 0
albedo_color = Color(1, 0.86, 0.25, 1)

[sub_resource type="CylinderMesh" id="CylinderMesh_stripe"]
material = SubResource("Mat_Stripe")
top_radius = 0.88
bottom_radius = 0.88
height = 0.28

[node name="Barrel" type="StaticBody3D" groups=["barrel"]]
script = ExtResource("1_barrel")

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.1, 0)
shape = SubResource("CylinderShape3D_barrel")

[node name="Mesh" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.1, 0)
mesh = SubResource("CylinderMesh_barrel")

[node name="StripeTop" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.6, 0)
mesh = SubResource("CylinderMesh_stripe")

[node name="StripeLow" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.6, 0)
mesh = SubResource("CylinderMesh_stripe")
''')

write("props/lava.tscn", '''[gd_scene format=3]

[ext_resource type="Script" path="res://props/lava.gd" id="1_lava"]

[node name="Lava" type="Area3D"]
collision_layer = 0
monitorable = false
script = ExtResource("1_lava")
''')

write("props/jump_pad.tscn", f'''[gd_scene format=3]

[ext_resource type="Script" path="res://props/jump_pad.gd" id="1_pad"]
[ext_resource type="Texture2D" uid="uid://b3dicymk4tnfk" path="{TEX}/Green/texture_13.png" id="2_tex"]

[sub_resource type="CylinderShape3D" id="CylinderShape3D_pad"]
height = 0.8
radius = 1.6

[sub_resource type="StandardMaterial3D" id="Mat_Pad"]
albedo_texture = ExtResource("2_tex")
uv1_scale = Vector3(0.3, 0.3, 0.3)
uv1_triplanar = true
texture_filter = 5

[sub_resource type="CylinderMesh" id="CylinderMesh_pad"]
material = SubResource("Mat_Pad")
top_radius = 1.7
bottom_radius = 1.8
height = 0.25

[sub_resource type="StandardMaterial3D" id="Mat_Glow"]
shading_mode = 0
albedo_color = Color(0.3647, 0.9059, 0.6196, 1)

[sub_resource type="TorusMesh" id="TorusMesh_glow"]
material = SubResource("Mat_Glow")
inner_radius = 1.05
outer_radius = 1.4
rings = 32
ring_segments = 8

[node name="JumpPad" type="Area3D"]
collision_layer = 0
monitorable = false
script = ExtResource("1_pad")

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.4, 0)
shape = SubResource("CylinderShape3D_pad")

[node name="Base" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.125, 0)
mesh = SubResource("CylinderMesh_pad")

[node name="Glow" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.35, 0, 0, 0, 1, 0, 0.3, 0)
mesh = SubResource("TorusMesh_glow")
''')

write("props/moving_platform.tscn", '''[gd_scene format=3]

[ext_resource type="Script" path="res://props/moving_platform.gd" id="1_platform"]

[node name="MovingPlatform" type="AnimatableBody3D"]
script = ExtResource("1_platform")
''')


# --------------------------------------------------------------------- levels
# Materials: clean panel shader (shaders/panel.gdshader).
#   name: (base colour, seam colour, panel size, floor_shade, roughness)
# Kenney prototype textures, world-space triplanar so tiles line up across boxes.
#   name: (colour/texture, uid, tint, metres per tile)
MATS = {
    "Wall": ("Light/texture_02.png", "uid://d2yq3j7d3qh48", (1.12, 1.12, 1.14), 4.0),
    "Ceiling": ("Light/texture_02.png", "uid://d2yq3j7d3qh48", (1.2, 1.2, 1.22), 4.0),
    "Floor": ("Dark/texture_08.png", "uid://cjv4moqrrkm5", (1.25, 1.27, 1.32), 4.0),
    "Block": ("Dark/texture_02.png", "uid://73h1vdyddpt6", (0.75, 0.75, 0.8), 2.0),
    "Cover": ("Light/texture_08.png", "uid://b6b2l4pnw1156", (1.15, 1.15, 1.18), 2.0),
    "Roof": ("Light/texture_08.png", "uid://b6b2l4pnw1156", (0.95, 0.95, 0.98), 4.0),
    "Facade": ("Light/texture_12.png", "uid://cwikwoe0altdv", (1.05, 1.05, 1.1), 4.0),
}
# Rooms are laid out below at a compact scale and stretched by these factors when
# written, so the spaces are roomier. Furniture-sized pieces keep their size.
SPREAD = 1.35
HEIGHT_SPREAD = 1.2
KEEP_SIZE = {"Table", "Sofa", "Pillar", "Bench", "Vent", "Cabinet", "Kiosk", "PoolTable",
             "Partition", "Booth", "LiftDoor", "CraneHook", "Barrier"}


def spread(pos):
    return (pos[0] * SPREAD, pos[1], pos[2] * SPREAD)


def rot(yaw=0.0, pitch=0.0):
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rx = [[1, 0, 0], [0, cp, -sp], [0, sp, cp]]
    return [[sum(ry[i][k] * rx[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def xform2(pos, yaw=0.0, pitch=0.0):
    m = rot(yaw, pitch)
    vals = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2], pos[0], pos[1], pos[2]]
    return "Transform3D(" + ", ".join(f(v) for v in vals) + ")"


PAINT = {"white": (1.0, 1.0, 0.97, 1.0), "dark": (0.1, 0.1, 0.13, 1.0),
         "blue": (0.25, 0.65, 1.0, 1.0), "yellow": (1.0, 0.82, 0.2, 1.0)}


def xform_roll(pos, yaw=0.0, pitch=0.0, roll=0.0):
    m = rot(yaw, pitch)
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    rz = [[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]]
    m = [[sum(m[i][k] * rz[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    vals = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2], pos[0], pos[1], pos[2]]
    return "Transform3D(" + ", ".join(f(v) for v in vals) + ")"


class Level:
    def __init__(self, node_name, title, hint, size, height, indoor=True, sky=(0.9, 0.91, 0.93), shots=-1):
        self.node_name, self.title, self.hint = node_name, title, hint
        self.shots = shots
        self.w, self.d = size
        self.h = height
        self.indoor = indoor
        self.sky = sky
        self.geo, self.pits, self.items = [], [], []
        self.player = (0, 0, 0)
        self.signs = []
        self.used = set()
        self.counts = {}

    def _name(self, base):
        self.counts[base] = self.counts.get(base, 0) + 1
        return f"{base}{self.counts[base]}"

    def box(self, pos, size, mat="Block", yaw=0.0, pitch=0.0, base="Block", shadow=True):
        if base not in KEEP_SIZE:
            size = (size[0] * SPREAD, size[1], size[2] * SPREAD)
        self.geo.append((self._name(base), spread(pos), size, mat, shadow, yaw, pitch))

    def ramp(self, x, z_low, z_high, y_low, y_high, width, base="Ramp"):
        z_low, z_high = z_low * SPREAD, z_high * SPREAD
        run = z_low - z_high
        rise = y_high - y_low
        length = math.hypot(run, rise)
        angle = math.degrees(math.atan2(rise, run))
        mid = (x, (y_low + y_high) / 2 - 0.3, (z_low + z_high) / 2 / SPREAD)
        self.geo.append((self._name(base), spread(mid), (width * SPREAD, 0.6, length + 0.4), "Floor", True, 0.0, angle))

    def wall_x(self, z, x0, x1, height, mat="Wall", doors=(), thick=0.6, base="Wall"):
        """Wall running along X at depth z, with door gaps [(centre_x, width)]."""
        if height >= self.h:
            height = self.h * HEIGHT_SPREAD
        cuts = sorted((c - w / 2, c + w / 2) for c, w in doors)
        start = x0
        for a, b in cuts + [(x1, x1)]:
            if a - start > 0.05:
                self.box(((start + a) / 2, height / 2, z), (a - start, height, thick), mat, base=base)
            start = b
        for c, w in doors:
            if height > 5.2:
                self.box((c, (height + 5) / 2, z), (w, height - 5, thick), mat, base=base)

    def wall_z(self, x, z0, z1, height, mat="Wall", doors=(), thick=0.6, base="Wall"):
        if height >= self.h:
            height = self.h * HEIGHT_SPREAD
        cuts = sorted((c - w / 2, c + w / 2) for c, w in doors)
        start = z0
        for a, b in cuts + [(z1, z1)]:
            if a - start > 0.05:
                self.box((x, height / 2, (start + a) / 2), (thick, height, a - start), mat, base=base)
            start = b
        for c, w in doors:
            if height > 5.2:
                self.box((x, (height + 5) / 2, c), (thick, height - 5, w), mat, base=base)

    def pillar(self, x, z, height=None, size=1.6, mat="Block"):
        h = height if height is not None else self.h * HEIGHT_SPREAD
        self.box((x, h / 2, z), (size, h, size), mat, base="Pillar")

    def paint(self, text, pos, height=0.8, color="white", wall_yaw=None, roll=0.0):
        """Text painted on the floor (default) or on a wall facing `wall_yaw` degrees
        (0 = facing the player's start, toward +Z). `height` is letter height in metres."""
        if wall_yaw is None:
            t = xform_roll(spread(pos), 0.0, -90.0, roll)
        else:
            t = xform_roll(spread(pos), wall_yaw, 0.0, roll)
        c = PAINT[color]
        self.signs.append(f'''[node name="{self._name("Paint")}" type="Label3D" parent="Paint"]
transform = {t}
pixel_size = {f(height / 96.0)}
modulate = Color({f(c[0])}, {f(c[1])}, {f(c[2])}, {f(c[3])})
text = "{text}"
font_size = 96
outline_size = 0
shaded = false
alpha_cut = 1
texture_filter = 4
''')

    def pit(self, center, size):
        center = (center[0] * SPREAD, center[1] * SPREAD)
        size = (size[0] * SPREAD, size[1] * SPREAD)
        self.pits.append((center, size))
        self.items.append(f'[node name="{self._name("Lava")}" parent="Hazards" instance=ExtResource("6_lava")]\n'
                          f'transform = {xform((center[0], -1.8, center[1]))}\nsize = {vec((size[0], 2.4, size[1]))}\n')
        self.used.add("lava")

    def lava(self, pos, size):
        self.used.add("lava")
        self.items.append(f'[node name="{self._name("Lava")}" parent="Hazards" instance=ExtResource("6_lava")]\n'
                          f'transform = {xform(pos)}\nsize = {vec(size)}\n')

    def crate(self, pos, yaw=0.0):
        self.used.add("crate")
        self.items.append(f'[node name="{self._name("Crate")}" parent="Props" instance=ExtResource("4_crate")]\n'
                          f'transform = {xform(spread(pos), yaw)}\n')

    def barrel(self, pos):
        self.used.add("barrel")
        self.items.append(f'[node name="{self._name("Keg")}" parent="Props" instance=ExtResource("5_barrel")]\n'
                          f'transform = {xform(spread(pos))}\n')

    def pad(self, pos, speed=26.0):
        self.used.add("pad")
        self.items.append(f'[node name="{self._name("JumpPad")}" parent="Props" instance=ExtResource("7_pad")]\n'
                          f'transform = {xform(spread(pos))}\nlaunch_speed = {f(speed)}\n')

    def platform(self, pos, travel, period, phase=0.0, size=(7, 0.6, 7)):
        """Returns where the platform's top centre is when the level starts."""
        self.used.add("platform")
        pos = spread(pos)
        travel = (travel[0] * SPREAD, travel[1], travel[2] * SPREAD)
        size = (size[0] * SPREAD, size[1], size[2] * SPREAD)
        self.items.append(f'[node name="{self._name("Platform")}" parent="Props" instance=ExtResource("8_platform")]\n'
                          f'transform = {xform(pos)}\nsize = {vec(size)}\ntravel = {vec(travel)}\n'
                          f'period = {f(period)}\nphase = {f(phase)}\n')
        k = 0.5 - 0.5 * math.cos(2 * math.pi * phase)
        top = (pos[0] + travel[0] * k, pos[1] + size[1] / 2 + travel[1] * k, pos[2] + travel[2] * k)
        return (top[0] / SPREAD, top[1], top[2] / SPREAD)

    def enemy(self, pos, anchored=False):
        extra = "swappable = false\n" if anchored else ""
        self.items.append(f'[node name="{self._name("Anchored" if anchored else "Enemy")}" parent="Enemies" instance=ExtResource("3_enemy")]\n'
                          f'transform = {xform(spread(pos))}\n{extra}')

    def render(self):
        ext = [
            '[ext_resource type="Script" path="res://levels/level.gd" id="1_level"]',
            '[ext_resource type="PackedScene" uid="uid://uhemq6uhi44u" path="res://player/player.tscn" id="2_player"]',
            '[ext_resource type="PackedScene" uid="uid://bf65gvjfnlskn" path="res://enemy/enemy.tscn" id="3_enemy"]',
        ]
        for key, line in [("crate", '[ext_resource type="PackedScene" path="res://props/crate.tscn" id="4_crate"]'),
                          ("barrel", '[ext_resource type="PackedScene" path="res://props/barrel.tscn" id="5_barrel"]'),
                          ("lava", '[ext_resource type="PackedScene" path="res://props/lava.tscn" id="6_lava"]'),
                          ("pad", '[ext_resource type="PackedScene" path="res://props/jump_pad.tscn" id="7_pad"]'),
                          ("platform", '[ext_resource type="PackedScene" path="res://props/moving_platform.tscn" id="8_platform"]')]:
            if key in self.used:
                ext.append(line)
        for i, (name, (tex, uid, _t, _s)) in enumerate(MATS.items()):
            ext.append(f'[ext_resource type="Texture2D" uid="{uid}" path="{TEX}/{tex}" id="t{i}_{name}"]')
        sky = self.sky
        out = ["[gd_scene format=3]", "", "\n".join(ext), ""]
        out.append(f'''[sub_resource type="Environment" id="Environment_level"]
background_mode = 1
background_color = Color({f(sky[0])}, {f(sky[1])}, {f(sky[2])}, 1)
ambient_light_source = 2
ambient_light_color = Color(0.92, 0.95, 1, 1)
ambient_light_energy = 0.6
tonemap_mode = 2
''')
        for i, (name, (tex, uid, tint, tile)) in enumerate(MATS.items()):
            uv = 1.0 / tile
            out.append(f'''[sub_resource type="StandardMaterial3D" id="Mat_{name}"]
albedo_color = Color({f(tint[0])}, {f(tint[1])}, {f(tint[2])}, 1)
albedo_texture = ExtResource("t{i}_{name}")
uv1_scale = Vector3({f(uv)}, {f(uv)}, {f(uv)})
uv1_triplanar = true
uv1_world_triplanar = true
texture_filter = 5
''')
        out.append(f'''[node name="{self.node_name}" type="Node3D"]
script = ExtResource("1_level")
level_name = "{self.title}"
hint = "{self.hint}"
shots = {self.shots}

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_level")

[node name="Sun" type="DirectionalLight3D" parent="."]
transform = Transform3D(0.8660254, -0.4698463, 0.1710101, 0, 0.3420201, 0.9396926, -0.5, -0.8137977, 0.2961981, 0, 12, 0)
light_energy = 0.35
shadow_enabled = true
shadow_blur = 1.5
directional_shadow_max_distance = 90.0

[node name="Geometry" type="Node3D" parent="."]
''')
        w, d, h = self.w * SPREAD, self.d * SPREAD, self.h * HEIGHT_SPREAD
        if self.indoor:
            out.append(f'''[node name="Floor" type="CSGBox3D" parent="Geometry"]
transform = {xform((0, -0.5, 0))}
use_collision = true
size = {vec((w, 1, d))}
material = SubResource("Mat_Floor")
''')
            for i, (center, size) in enumerate(self.pits):
                out.append(f'''[node name="Pit{i + 1}" type="CSGBox3D" parent="Geometry/Floor"]
transform = {xform((center[0], 0, center[1]))}
operation = 2
size = {vec((size[0], 3, size[1]))}
''')
            shell = [("Ceiling", (0, h + 0.5, 0), (w, 1, d), "Ceiling"),
                     ("NorthWall", (0, h / 2, -d / 2 - 0.5), (w + 2, h, 1), "Wall"),
                     ("SouthWall", (0, h / 2, d / 2 + 0.5), (w + 2, h, 1), "Wall"),
                     ("WestWall", (-w / 2 - 0.5, h / 2, 0), (1, h, d), "Wall"),
                     ("EastWall", (w / 2 + 0.5, h / 2, 0), (1, h, d), "Wall")]
            for name, pos, size, mat in shell:
                out.append(f'''[node name="{name}" type="CSGBox3D" parent="Geometry"]
transform = {xform(pos)}
cast_shadow = 0
use_collision = true
size = {vec(size)}
material = SubResource("Mat_{mat}")
''')
        for name, pos, size, mat, shadow, yaw, pitch in self.geo:
            cast = "" if shadow else "cast_shadow = 0\n"
            out.append(f'''[node name="{name}" type="CSGBox3D" parent="Geometry"]
transform = {xform2(pos, yaw, pitch)}
{cast}use_collision = true
size = {vec(size)}
material = SubResource("Mat_{mat}")
''')
        out.append('[node name="Paint" type="Node3D" parent="."]\n')
        out.extend(self.signs)
        out.append('[node name="Hazards" type="Node3D" parent="."]\n')
        out.append('[node name="Props" type="Node3D" parent="."]\n')
        out.append('[node name="Enemies" type="Node3D" parent="."]\n')
        out.extend(self.items)
        out.append(f'''[node name="Player" parent="." instance=ExtResource("2_player")]
transform = {xform(spread(self.player))}
''')
        return "\n".join(out)


def island(lv, x, z, sx=8.0, sz=8.0, top=0.0):
    lv.box((x, top - 2, z), (sx, 4, sz), "Floor", base="Island")


levels = []

# 1 ---------------------------------------------------------------- ELEVATOR
# The doors open on a hotel lobby: reception desk, pillars, three guards.
lv = Level("Level01", "ELEVATOR", "wait for them to shoot, then swap", (34, 44), 9, shots=3)
lv.player = (0, 0, 17)
lv.box((-4.8, 4.5, 16.5), (0.6, 9, 11), "Cover", base="CarWall")          # elevator car
lv.box((4.8, 4.5, 16.5), (0.6, 9, 11), "Cover", base="CarWall")
lv.box((0, 6.75, 16.5), (10.2, 0.4, 11), "Ceiling", base="CarRoof")
lv.box((0, 7.9, 11.2), (10.2, 2.2, 0.6), "Block", base="CarLintel")
lv.box((-12, 3.5, 21.7), (6, 7, 0.4), "Block", base="LiftDoor")         # the other lift
lv.box((13, 0.6, 19.5), (5, 1.2, 2.4), "Cover", base="Bench")
lv.wall_x(11, -17, -4.5, 3.2, "Cover", base="LobbyRail")
lv.wall_x(11, 4.5, 17, 3.2, "Cover", base="LobbyRail")
lv.box((0, 1.1, -2), (12, 2.2, 2.4), base="Desk")                     # reception
lv.box((-6.6, 1.1, -4.6), (1.2, 2.2, 6.4), base="Desk")
lv.box((6.6, 1.1, -4.6), (1.2, 2.2, 6.4), base="Desk")
for x, z in [(-10, -12), (11, -9), (-9, 4), (12, 5)]:
    lv.pillar(x, z, size=2)
lv.box((-12, 0.5, -16), (6, 1, 2.2), "Cover", base="Sofa")
lv.box((12, 0.5, 6), (2.2, 1, 6), "Cover", base="Sofa")
lv.box((0, 4.5, -21.6), (14, 9, 0.6), "Block", base="BackPanel")
lv.enemy((-3, 0, -8))
lv.enemy((7, 0, -15))
lv.enemy((-13, 0, -6))
levels.append(("level_01_elevator.tscn", lv))

# 2 ------------------------------------------------------------------ OFFICE
# Open-plan floor: cubicles, a glass-walled meeting room and a corner office.
lv = Level("Level02", "OFFICE", "swap someone into another one's shot", (46, 50), 8, shots=4)
lv.player = (0, 0, 20)
lv.wall_z(-7, -25, -9, 8, "Wall", doors=[(-13, 5)])                    # meeting room
lv.wall_x(-9, -23, -7, 1.4, "Cover", base="GlassSill")
lv.box((-15, 0.6, -17), (8, 1.2, 3.2), base="Table")
lv.wall_z(9, -25, -11, 8, "Wall", doors=[(-15, 5)])                    # corner office
lv.wall_x(-11, 9, 23, 8, "Wall", doors=[(16, 5)])
lv.box((16, 0.6, -19), (5, 1.2, 2.4), base="Desk")
for cx, cz in [(-13, 7), (1, -1), (11, 5)]:                            # cubicle pods
    lv.box((cx, 1.1, cz), (9, 2.2, 0.4), "Cover", base="Partition")
    lv.box((cx, 1.1, cz), (0.4, 2.2, 7), "Cover", base="Partition")
    lv.box((cx + 2.4, 0.55, cz + 1.8), (3.2, 1.1, 1.6), base="Desk")
    lv.box((cx - 2.4, 0.55, cz - 1.8), (3.2, 1.1, 1.6), base="Desk")
lv.pillar(-5, -8)
lv.pillar(6, -10)
lv.box((-22.4, 1.6, 15), (1.2, 3.2, 8), base="Cabinet")
lv.crate((7, 1.25, 15), 8)
lv.crate((-7, 1.25, 14), -20)
lv.enemy((-15, 0, -21))
lv.enemy((16, 0, -15))
lv.enemy((0, 0, -9))
lv.enemy((-19, 0, -3))
levels.append(("level_02_office.tscn", lv))

# 3 --------------------------------------------------------------- WAREHOUSE
# Tall shelving aisles with crates on top, a loading dock with a ramp.
lv = Level("Level03", "WAREHOUSE", "walking up the ramp is free, crates cost a shot", (54, 66), 14, shots=5)
lv.player = (0, 0, 27)
lv.box((0, 3, -27), (54, 6, 12), "Floor", base="Dock")
lv.box((0, 6.2, -21.2), (54, 0.4, 0.4), "Block", base="DockEdge")
lv.ramp(21.5, -5, -21, 0, 6, 6)
for x in (-18, -9, 9):
    lv.box((x, 3.5, 3), (2.2, 7, 18), base="Rack")
lv.pad((-4, 0, -17.5), 24)
for p, yaw in [((-18, 8.25, -2), 0), ((-9, 8.25, 8), 15), ((9, 8.25, 0), -10),
               ((0, 1.25, 10), 0), ((2.7, 1.25, 10.4), 12), ((-4, 1.25, 20), 20),
               ((15, 1.25, 16), -15), ((14, 1.25, -6), 5), ((14, 3.75, -6), -8),
               ((-20, 7.25, -26), 10), ((6, 7.25, -30), 25)]:
    lv.crate(p, yaw)
lv.enemy((-9, 6, -26))
lv.enemy((12, 6, -28))
lv.enemy((-13.5, 0, -2))
lv.enemy((4, 0, 4))
lv.enemy((22, 0, 6))
levels.append(("level_03_warehouse.tscn", lv))

# 4 ----------------------------------------------------------------- FOUNDRY
# A lava pit crossed by narrow catwalks; one island you can only reach by swapping.
lv = Level("Level04", "FOUNDRY", "jump over the lava and swap in the air", (54, 70), 16, shots=5)
lv.player = (0, 0, 28)
lv.pit((0, -2), (46, 38))
island(lv, -13, -1)
island(lv, 13, -7)
island(lv, 0, -14, 9, 8)
lv.box((-13, -0.25, 10.25), (3, 0.5, 13.5), "Block", base="Catwalk")   # start -> west island
lv.box((-6.5, -0.25, -10), (5, 0.5, 3), "Block", base="Catwalk")       # west -> centre (gap)
lv.box((0, -0.25, -19.5), (3, 0.5, 3), "Block", base="Catwalk")        # centre -> back
lv.pillar(-20, -29, size=2.2)
lv.pillar(18, -26, size=2.2)
lv.box((0, 13.5, -6), (54, 1, 1.4), "Block", base="Crane")
lv.box((0, 12.6, -6), (4, 1, 3), "Block", base="CraneHook")
lv.box((0, 1.1, -26), (10, 2.2, 1), "Cover", base="Barrier")
lv.crate((15, 1.25, 23), 20)
lv.crate((-17, 1.25, 25), -10)
lv.crate((16, 1.25, -9), 0)
lv.crate((-21, 1.25, -29), 0)
lv.enemy((-13, 0, -3))
lv.enemy((12, 0, -6))
lv.enemy((1, 0, -15))
lv.enemy((-12, 0, -30))
lv.enemy((12, 0, -29))
levels.append(("level_04_foundry.tscn", lv))

# 5 ------------------------------------------------------------------ SUBWAY
# Two platforms either side of a live track; train cars slide through.
lv = Level("Level05", "SUBWAY", "the cars keep moving, time it", (74, 44), 10, shots=5)
lv.player = (0, 0, 16)
lv.pit((0, 0), (70, 14))
car_a = lv.platform((-24, -0.3, 3.5), (48, 0, 0), 11.0, 0.0, (14, 0.6, 6.4))
car_b = lv.platform((24, -0.3, -3.5), (-48, 0, 0), 13.0, 0.3, (14, 0.6, 6.4))
for x, z in [(-27, 11), (-13, 11), (27, 11), (-27, -11), (13, -11), (27, -11), (-4, -11)]:
    lv.pillar(x, z, size=1.8)
for x in (-21, -7, 19):
    lv.box((x, 0.5, -17.5), (5, 1, 1.4), "Cover", base="Bench")
lv.box((-20, 0.5, 18), (5, 1, 1.4), "Cover", base="Bench")
lv.box((20, 0.5, 18), (5, 1, 1.4), "Cover", base="Bench")
lv.box((0, 1.6, -13), (8, 3.2, 1.2), "Block", base="Kiosk")
lv.box((-33, 3.5, -19), (6, 7, 5), "Block", base="Stairwell")
lv.box((33, 3.5, 19), (6, 7, 5), "Block", base="Stairwell")
lv.crate((-27, 1.25, 17), 10)
lv.crate((5, 1.25, -19), 0)
lv.enemy(car_a)
lv.enemy(car_b)
lv.enemy((-16, 0, -15))
lv.enemy((11, 0, -17))
lv.enemy((26, 0, -14))
levels.append(("level_05_subway.tscn", lv))

# 6 --------------------------------------------------------------------- BAR
# Bar counter, booths, a stage at the back. Kegs everywhere.
lv = Level("Level06", "BAR", "grey ones won't swap, use the kegs", (50, 58), 9, shots=5)
lv.player = (0, 0, 23)
lv.box((0, 0.6, -24), (24, 1.2, 8), "Floor", base="Stage")
lv.box((0, 4.5, -28.4), (24, 9, 0.6), "Block", base="StageBack")
lv.box((0, 1.1, -11), (22, 2.2, 2.4), base="Bar")
lv.box((0, 2.5, -15.8), (22, 5, 1.2), base="BackBar")
for z in (-1, 7, 15):
    lv.box((-21, 0.8, z - 2.6), (6, 1.6, 0.5), "Cover", base="Booth")
    lv.box((-21, 0.8, z + 2.6), (6, 1.6, 0.5), "Cover", base="Booth")
    lv.box((-21, 0.6, z), (3, 1.2, 2), base="Table")
lv.box((15, 0.6, 4), (6.5, 1.2, 3.6), base="PoolTable")
for x, z in [(-8, 2), (6, -2), (0, 9)]:
    lv.box((x, 0.6, z), (2.2, 1.2, 2.2), base="Table")
lv.pillar(-13, -5)
lv.pillar(12, -8)
lv.barrel((-8.5, 1.2, -22))
lv.barrel((-4, 1.2, -21))
lv.barrel((8, 1.2, -21.5))
lv.barrel((2, 0, -13.8))
lv.barrel((-11, 0, -3))
lv.enemy((-6, 1.2, -24.5), anchored=True)
lv.enemy((6, 1.2, -24.5), anchored=True)
lv.enemy((-2, 0, -13.6), anchored=True)
lv.enemy((10, 0, -5))
lv.enemy((-8, 0, -1.5))
lv.enemy((11, 1.2, -24))
lv.crate((11, 1.25, 17), 10)
levels.append(("level_06_bar.tscn", lv))

# 7 ---------------------------------------------------------------- ROOFTOPS
# Separate rooftops over a long drop. Window-washer lifts and pads link them.
lv = Level("Level07", "ROOFTOPS", "one keg can get two of them", (0, 0), 0, indoor=False, sky=(0.97, 0.9, 0.88), shots=6)
lv.player = (0, 0, 33)


def roof(x0, x1, z0, z1, top=0.0, name="Roof"):
    lv.box(((x0 + x1) / 2, top - 0.5, (z0 + z1) / 2), (x1 - x0, 1, z1 - z0), "Roof", base=name)
    lv.box(((x0 + x1) / 2, top - 21, (z0 + z1) / 2), (x1 - x0 - 0.4, 40, z1 - z0 - 0.4), "Facade", base=name + "Body", shadow=False)


roof(-15, 15, 22, 42, name="Start")
roof(-32, -8, -8, 8, name="West")
roof(6, 32, -12, 6, name="East")
roof(-26, 26, -42, -22, top=6, name="Tower")
lv.box((0, 0.6, 41.7), (30, 1.2, 0.6), "Cover", base="Parapet")
lv.box((0, 6.6, -41.7), (52, 1.2, 0.6), "Cover", base="Parapet")
lv.platform((-11.5, -0.3, 18), (0, 0, -7), 5.0, 0.0, (6, 0.6, 6))          # start -> west
lv.platform((11, -0.3, 18.5), (0, 0, -9.5), 6.0, 0.5, (6, 0.6, 6))          # start -> east
lv.platform((19, -0.3, -15), (0, 6, -3), 5.0, 0.0, (6, 0.6, 6))            # east -> tower
lv.pad((-20, 0, -6), 46)
for p, s in [((-8, 1.2, 30), (4, 2.4, 3)), ((-26, 1.5, 2), (4, 3, 4)), ((24, 1.2, -4), (5, 2.4, 3)),
             ((0, 9, -36), (6, 6, 6))]:
    lv.box(p, s, base="Vent")
lv.barrel((14.5, 0, 4))
lv.barrel((9.5, 6, -30))
lv.crate((9, 1.25, 35), -20)
lv.crate((-27, 1.25, -5), 0)
lv.crate((28, 1.25, -9), 0)
lv.crate((-20, 7.25, -36), 0)
lv.crate((20, 7.25, -26), 15)
lv.enemy((-24, 0, -1))
lv.enemy((-13, 0, 4))
lv.enemy((24, 0, -8))
lv.enemy((12, 0, 2), anchored=True)
lv.enemy((-10, 6, -30))
lv.enemy((12, 6, -32), anchored=True)
lv.enemy((6, 6, -29))
levels.append(("level_07_rooftops.tscn", lv))

for filename, lv in levels:
    write(f"levels/{filename}", lv.render())
