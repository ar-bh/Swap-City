"""Swaps the per-frame SurfaceTool dot lines in enemy.gd / player.gd for fx/dots.gd."""
import re, sys
root = sys.argv[1]
def sub(path, pattern, new):
    s = open(path, encoding="utf-8").read()
    if "_Dots." in s:
        print("already", path); return
    s2, n = re.subn(pattern, lambda m: new, s, count=1, flags=re.S)
    assert n == 1, (path, pattern[:40])
    s2 = s2.replace('const _WindScatter: GDScript = preload("res://fx/wind_scatter.gd")\n',
                    'const _WindScatter: GDScript = preload("res://fx/wind_scatter.gd")\nconst _Dots := preload("res://fx/dots.gd")\n', 1)
    assert "_Dots :=" in s2, path
    open(path, "w", encoding="utf-8").write(s2); print("patched", path)
sub(f"{root}/enemy/enemy.gd", r"\tvar tool := SurfaceTool\.new\(\).*?\tline\.global_transform = Transform3D\.IDENTITY\n",
    "\t_Dots.place(line, from, dir, count, spacing)\n")
sub(f"{root}/player/player.gd", r"\tvar tool := SurfaceTool\.new\(\).*?\t_tracer\.visible = true\n",
    "\tif length > 0.001:\n\t\tspacing = minf(spacing, length / float(count))\n\t_Dots.place(_tracer, _shot_from, dir, count, spacing)\n")
# (also applied: fast_tubes hookup in player/enemy _ready and wind_scatter visibility check)
