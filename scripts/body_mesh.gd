class_name BodyMesh
extends RefCounted

## Builds one vertex-coloured mesh per bone out of lofted cross-sections, so
## limbs and clothing taper like a body instead of reading as stacked primitives.
## Grime is baked into the vertex colours; all bones can share one material.

## Which loft ends to close. Ends tucked inside another part stay open.
enum { NONE = 0, TOP = 1, BOTTOM = 2, BOTH = 3 }

## Scales all grime. Miners stay cleaner than the clutter so they stand out.
var grime := 1.0

## Applied to everything added after it is set, for merging many props.
var place := Transform3D.IDENTITY

var _st := SurfaceTool.new()
var _group: int = 0
var _seed: int = 0
var _triangles: int = 0


func _init(seed_value: int = 0) -> void:
	_seed = seed_value
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit() -> ArrayMesh:
	_st.generate_normals()
	return _st.commit()


func triangle_count() -> int:
	return _triangles


## rings: Array of [y, radius_x, radius_z, offset_x, offset_z], ordered top to bottom.
## squareness 0 is an ellipse, 1 is close to a box.
## dirt_top / dirt_bottom are 0..1 grime amounts blended along the length.
func loft(rings: Array, color: Color, dirt_top := 0.1, dirt_bottom := 0.3, segments := 8, squareness := 0.0, xform := Transform3D.IDENTITY, caps := NONE) -> void:
	_group += 1
	_st.set_smooth_group(_group)
	var y_top: float = rings[0][0]
	var y_span: float = maxf(absf(y_top - float(rings[rings.size() - 1][0])), 0.001)
	var loops: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for r in rings.size():
		var ring: Array = rings[r]
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		var along: float = absf(y_top - float(ring[0])) / y_span
		for s in segments:
			var angle := TAU * (float(s) + 0.5) / float(segments)
			var c := cos(angle)
			var n := sin(angle)
			var stretch := lerpf(1.0, 1.0 / maxf(absf(c), absf(n)), squareness)
			points.append(xform * Vector3(
				float(ring[3]) + c * stretch * float(ring[1]),
				float(ring[0]),
				float(ring[4]) + n * stretch * float(ring[2])))
			colors.append(_soil(color, lerpf(dirt_top, dirt_bottom, along), r * 31 + s))
		loops.append(points)
		tints.append(colors)
	for r in rings.size() - 1:
		for s in segments:
			var t := (s + 1) % segments
			_tri(loops[r][s], loops[r + 1][s], loops[r][t], tints[r][s], tints[r + 1][s], tints[r][t])
			_tri(loops[r][t], loops[r + 1][s], loops[r + 1][t], tints[r][t], tints[r + 1][s], tints[r + 1][t])
	if caps & TOP:
		_cap(loops[0], tints[0], false)
	if caps & BOTTOM:
		_cap(loops[loops.size() - 1], tints[tints.size() - 1], true)


func box(center: Vector3, size: Vector3, color: Color, dirt := 0.2, basis := Basis.IDENTITY) -> void:
	_group += 1
	_st.set_smooth_group(-1)
	var h := size * 0.5
	var corners := PackedVector3Array()
	var tints := PackedColorArray()
	for i in 8:
		var local := Vector3(
			h.x if i & 1 else -h.x,
			h.y if i & 2 else -h.y,
			h.z if i & 4 else -h.z)
		corners.append(center + basis * local)
		tints.append(_soil(color, dirt if i & 2 else minf(dirt + 0.15, 1.0), _group * 17 + i))
	for face in [[0, 2, 3, 1], [5, 7, 6, 4], [4, 6, 2, 0], [1, 3, 7, 5], [2, 6, 7, 3], [4, 0, 1, 5]]:
		_tri(corners[face[0]], corners[face[2]], corners[face[1]], tints[face[0]], tints[face[2]], tints[face[1]])
		_tri(corners[face[0]], corners[face[3]], corners[face[2]], tints[face[0]], tints[face[3]], tints[face[2]])


## Convex side profile extruded along X, with chamfered rims that catch the light.
## profile points are (z, y) in order around the shape. Faces are flat shaded.
func extrude(profile: PackedVector2Array, width: float, bevel: float, color: Color, dirt := 0.15, xform := Transform3D.IDENTITY) -> void:
	_group += 1
	_st.set_smooth_group(-1)
	var count := profile.size()
	var centre := Vector2.ZERO
	var low := INF
	var high := -INF
	for p in profile:
		centre += p / float(count)
		low = minf(low, p.y)
		high = maxf(high, p.y)
	var inner := PackedVector2Array()
	for i in count:
		var before := _edge_normal(profile[posmod(i - 1, count)], profile[i], centre)
		var after := _edge_normal(profile[i], profile[(i + 1) % count], centre)
		inner.append(profile[i] - (before + after) / (1.0 + before.dot(after)) * bevel)
	var half := width * 0.5
	var layers := [[inner, -half], [profile, -half + bevel], [profile, half - bevel], [inner, half]]
	var loops: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for l in layers.size():
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		# Chamfers wear to a paler edge than the flat panels.
		var tint := color.lightened(0.10) if l == 0 or l == 3 else color
		for i in count:
			var p: Vector2 = layers[l][0][i]
			points.append(xform * Vector3(layers[l][1], p.y, p.x))
			var foot := 1.0 - (profile[i].y - low) / maxf(high - low, 0.001)
			colors.append(_soil(tint, dirt + foot * 0.18, l * 37 + i))
		loops.append(points)
		tints.append(colors)
	var middle := xform * Vector3(0, centre.y, centre.x)
	for l in 3:
		for i in count:
			var j := (i + 1) % count
			_face(loops[l][i], loops[l][j], loops[l + 1][j], tints[l][i], tints[l][j], tints[l + 1][j], middle)
			_face(loops[l][i], loops[l + 1][j], loops[l + 1][i], tints[l][i], tints[l + 1][j], tints[l + 1][i], middle)
	for l in [0, 3]:
		for i in range(1, count - 1):
			_face(loops[l][0], loops[l][i], loops[l][i + 1], tints[l][0], tints[l][i], tints[l][i + 1], middle)


## Box with every edge chamfered, like moulded plastic or a pressed equipment case.
func case(center: Vector3, size: Vector3, bevel: float, color: Color, dirt := 0.15, basis := Basis.IDENTITY) -> void:
	var z := size.z * 0.5
	var y := size.y * 0.5
	extrude(PackedVector2Array([
		Vector2(-z + bevel, -y), Vector2(-z, -y + bevel), Vector2(-z, y - bevel), Vector2(-z + bevel, y),
		Vector2(z - bevel, y), Vector2(z, y - bevel), Vector2(z, -y + bevel), Vector2(z - bevel, -y),
	]), size.x, bevel, color, dirt, Transform3D(basis, center))


static func _edge_normal(a: Vector2, b: Vector2, centre: Vector2) -> Vector2:
	var normal := (b - a).orthogonal().normalized()
	return normal if normal.dot((a + b) * 0.5 - centre) > 0.0 else -normal


## Triangle wound to face away from a point inside a convex shape.
func _face(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, inside: Vector3) -> void:
	if (b - a).cross(c - a).dot((a + b + c) / 3.0 - inside) > 0.0:
		_tri(a, c, b, ca, cc, cb)
	else:
		_tri(a, b, c, ca, cb, cc)


## Webbing or cable as a flat ribbon. It faces along cross(+X, direction), so
## order points bottom to top on the back and top to bottom on the front.
func strap(points: Array, width: float, color: Color, dirt := 0.25) -> void:
	_group += 1
	_st.set_smooth_group(_group)
	var half := Vector3.RIGHT * width * 0.5
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var ca := _soil(color, dirt, i)
		var cb := _soil(color, dirt, i + 1)
		_tri(a - half, b - half, b + half, ca, cb, cb)
		_tri(a - half, b + half, a + half, ca, cb, ca)


## Four-sided pipe, cable or handle through a list of points.
func tube(points: Array, radius: float, color: Color, dirt := 0.2) -> void:
	_group += 1
	_st.set_smooth_group(_group)
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var along := (b - a).normalized()
		var side := (Vector3.RIGHT if absf(along.y) > 0.8 else Vector3.UP).cross(along).normalized()
		var up := along.cross(side)
		var ring := [side * radius, up * radius, -side * radius, -up * radius]
		var ca := _soil(color, dirt, i)
		var cb := _soil(color, dirt, i + 1)
		for k in 4:
			var p: Vector3 = ring[k]
			var q: Vector3 = ring[(k + 1) % 4]
			_tri(a + p, b + p, a + q, ca, cb, ca)
			_tri(a + q, b + p, b + q, ca, cb, cb)


## Ragged flat patch facing up, for spills.
func disc(center: Vector3, radius: float, color: Color) -> void:
	_group += 1
	_st.set_smooth_group(-1)
	for i in 9:
		var a := TAU * i / 9.0
		var b := TAU * (i + 1) / 9.0
		var ra := radius * (0.86 + 0.14 * sin(a * 3.0 + center.x * 9.0))
		var rb := radius * (0.86 + 0.14 * sin(b * 3.0 + center.x * 9.0))
		_tri(center, center + Vector3(cos(a) * ra, 0, sin(a) * ra), center + Vector3(cos(b) * rb, 0, sin(b) * rb), color, color, color)


func _cap(points: PackedVector3Array, tints: PackedColorArray, bottom: bool) -> void:
	_st.set_smooth_group(-1)
	for s in range(1, points.size() - 1):
		if not bottom:
			_tri(points[0], points[s], points[s + 1], tints[0], tints[s], tints[s + 1])
		else:
			_tri(points[0], points[s + 1], points[s], tints[0], tints[s + 1], tints[s])


func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_triangles += 1
	_st.set_color(ca)
	_st.add_vertex(place * a)
	_st.set_color(cb)
	_st.add_vertex(place * b)
	_st.set_color(cc)
	_st.add_vertex(place * c)


func _soil(color: Color, amount: float, salt: int) -> Color:
	var n := float(absi(hash(Vector2i(salt + _group * 131, _seed))) % 1000) / 999.0
	var dust := Palette.SLATE.lerp(Palette.GRAY, 0.25)
	return color.lerp(dust, clampf(amount * grime * lerpf(0.55, 1.35, n), 0.0, 0.92)).darkened(n * 0.10)
