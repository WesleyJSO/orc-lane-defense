"""What-ifs for the crowd question, never in the game: patch.py <variant> <battle_sim.gd>"""
import sys
v, p = sys.argv[1:]
s = open(p).read()
def rep(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
gap = {"gap10": "1.0", "gap13": "1.3", "both10": "1.0", "both13": "1.3"}.get(v)
if gap:
    rep("* (0.7 if same else 1.0)", "* (%s if same else 1.0)" % gap)
if v == "lanes" or v.startswith("both"):
    rep("	u.x += v.x * d\n	u.y += v.y * d\n\n\nfunc row(", """	if mode != "castle" and v.length() > 0.1:
		var side := v.normalized().orthogonal()
		var ends: Array = []
		for sg in [-1.0, 1.0]:
			var k := 0.0
			while k < 6.0 and not is_high(u.x + side.x * sg * (k + 0.5), u.y + side.y * sg * (k + 0.5)):
				k += 0.5
			ends.append(k)
		var f: float = 0.1 + 0.8 * fposmod(u.id * 0.618, 1.0)
		v = (v + side * clampf(lerpf(-ends[0], ends[1], f) * 0.4, -0.7, 0.7)).normalized()
	u.x += v.x * d
	u.y += v.y * d


func row(""")
open(p, "w").write(s)
