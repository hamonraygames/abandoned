extends RefCounted
## A few split logs lying side by side, along x.

static func make(count: int, long: float) -> Node3D:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.36, 0.24, 0.18)
	bark.roughness = 1.0
	var bundle := Node3D.new()
	for i in count:
		var shape := CylinderMesh.new()
		shape.top_radius = 0.055
		shape.bottom_radius = 0.06
		shape.height = long
		shape.radial_segments = 7
		shape.material = bark
		var log := MeshInstance3D.new()
		log.mesh = shape
		log.rotation = Vector3(0, 0.12 * (i % 2 * 2 - 1), PI / 2)
		log.position = Vector3(0, 0.09 * int(i >= 3), 0.1 * (i % 3 - 1))
		bundle.add_child(log)
	return bundle

## An axe: the handle along +Y with the grip at the origin, the head near the far end, its edge towards +X.
static func axe() -> Node3D:
	var axe := Node3D.new()
	var haft := StandardMaterial3D.new()
	haft.albedo_color = Color(0.62, 0.45, 0.3)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.64, 0.72)
	var handle := BoxMesh.new()
	handle.size = Vector3(0.04, 0.8, 0.04)
	handle.material = haft
	var shaft := MeshInstance3D.new()
	shaft.mesh = handle
	shaft.position = Vector3(0, 0.3, 0)
	axe.add_child(shaft)
	axe.add_child(_axe_head(steel))
	return axe

## The head seen from the side: narrow at the haft, flaring to the edge (+X), a little thicker at the haft.
static func _axe_head(material: Material) -> MeshInstance3D:
	var outline := [Vector2(-0.03, 0.67), Vector2(0.06, 0.66), Vector2(0.20, 0.72), Vector2(0.20, 0.52),
			Vector2(0.06, 0.58), Vector2(-0.03, 0.57)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [1.0, -1.0]:
		for i in range(1, outline.size() - 1):
			var order := [0, i, i + 1] if side > 0 else [0, i + 1, i]
			for k: int in order:
				tool.add_vertex(Vector3(outline[k].x, outline[k].y, 0.028 * side * (1.0 - 0.8 * maxf(outline[k].x, 0.0) / 0.2)))
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var za := 0.028 * (1.0 - 0.8 * maxf(a.x, 0.0) / 0.2)
		var zb := 0.028 * (1.0 - 0.8 * maxf(b.x, 0.0) / 0.2)
		for v: Vector3 in [Vector3(a.x, a.y, za), Vector3(b.x, b.y, zb), Vector3(b.x, b.y, -zb),
				Vector3(a.x, a.y, za), Vector3(b.x, b.y, -zb), Vector3(a.x, a.y, -za)]:
			tool.add_vertex(v)
	tool.generate_normals()
	var head := MeshInstance3D.new()
	head.mesh = tool.commit()
	head.material_override = material
	return head

## A chunk of log with an axe sunk into its top, named "Axe": blade down in the wood, handle rising out of it.
static func chopping_block() -> Node3D:
	var block := Node3D.new()
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.36, 0.24, 0.18)
	bark.roughness = 1.0
	var chunk := CylinderMesh.new()
	chunk.top_radius = 0.22
	chunk.bottom_radius = 0.25
	chunk.height = 0.45
	chunk.radial_segments = 8
	chunk.material = bark
	var base := MeshInstance3D.new()
	base.mesh = chunk
	base.position.y = 0.225
	block.add_child(base)
	var top := MeshInstance3D.new()
	var face := CylinderMesh.new()
	face.top_radius = 0.21
	face.bottom_radius = 0.21
	face.height = 0.02
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.85, 0.68, 0.45)
	face.material = wood
	top.mesh = face
	top.position.y = 0.45
	block.add_child(top)
	# the edge points down and sideways into the wood; the handle rises 37 degrees away from it
	var along := Vector3(-0.8, -0.6, 0)
	var edge := Vector3(0.6, -0.8, 0)
	var scale := 1.25
	var stuck := axe()
	stuck.name = "Axe"
	stuck.basis = Basis(edge, along, Vector3(0, 0, -1)) * scale
	stuck.position = Vector3(0, 0.44, 0) - (edge * 0.19 + along * 0.62) * scale
	block.add_child(stuck)
	return block
