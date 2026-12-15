import sys, re
p = sys.argv[1] + "/project.godot"
s = open(p, encoding="utf-8").read()
s = re.sub(r'run/main_scene="[^"]*"', 'run/main_scene="res://menu/menu.tscn"', s, count=1)
if "[autoload]" not in s:
    s = s.replace("\n[display]", '\n[autoload]\n\nGame="*res://game/game.gd"\n\n[display]', 1)
open(p, "w", encoding="utf-8").write(s)
print("patched project.godot")
