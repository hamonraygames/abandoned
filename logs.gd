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
