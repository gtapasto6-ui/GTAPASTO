class_name RoadNet
extends RefCounted
## Grafo de calles (para que el trafico y los peatones sigan las calles reales).

var nodes: Dictionary = {}     # Vector2i -> {"p": Vector2, "n": Array[Vector2i]}
var edge_hw: Dictionary = {}   # Vector4i(a,b) -> semiancho (negativo = sendero peatonal)

static func key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))

func _node(p: Vector2) -> Vector2i:
	var k := key(p)
	if not nodes.has(k):
		nodes[k] = {"p": p, "n": []}
	return k

func add_polyline(pts: Array, hw: float) -> void:
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if a.distance_to(b) < 0.2:
			continue
		var ka := _node(a)
		var kb := _node(b)
		if not (nodes[ka]["n"] as Array).has(kb):
			(nodes[ka]["n"] as Array).append(kb)
		if not (nodes[kb]["n"] as Array).has(ka):
			(nodes[kb]["n"] as Array).append(ka)
		edge_hw[Vector4i(ka.x, ka.y, kb.x, kb.y)] = hw
		edge_hw[Vector4i(kb.x, kb.y, ka.x, ka.y)] = hw

func pos(k: Vector2i) -> Vector2:
	return nodes[k]["p"]

func hw_of(a: Vector2i, b: Vector2i) -> float:
	return edge_hw.get(Vector4i(a.x, a.y, b.x, b.y), 3.0)

func random_key(rng: RandomNumberGenerator) -> Vector2i:
	var keys := nodes.keys()
	return keys[rng.randi() % keys.size()]

func next_node(prev: Vector2i, cur: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	var opts: Array = []
	for k in nodes[cur]["n"]:
		if k != prev:
			opts.append(k)
	if opts.is_empty():
		return prev
	var dir_in: Vector2 = (pos(cur) - pos(prev)).normalized()
	var weights: Array = []
	var total := 0.0
	for k in opts:
		var d: Vector2 = (pos(k) - pos(cur)).normalized()
		var w := 1.0 + maxf(0.0, d.dot(dir_in)) * 3.0
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			return opts[i]
	return opts[0]
