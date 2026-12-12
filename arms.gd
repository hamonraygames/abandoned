extends SkeletonModifier3D
## Bends the animated arms so a hand lands exactly on something, leaning in if it is far.

const HAND := Vector3(0, 0.33, 0)      # along the forearm bone
const SIDES := {"L": 1.0, "R": -1.0}

var target := {}                        # side -> Callable giving a world point
var lean := true                         # false keeps the body as animated
var weight := {"L": 0.0, "R": 0.0}      # 0 as animated, 1 on the target
var hand := {"L": Vector3.ZERO, "R": Vector3.ZERO}   # where they ended up, in the world
var animated := {"L": Vector3.ZERO, "R": Vector3.ZERO}   # where the clip alone puts them

func _process_modification_with_delta(_delta: float) -> void:
	var s := get_skeleton()
	var aims := {}
	for side: String in SIDES:
		animated[side] = s.global_transform * (s.get_bone_global_pose(s.find_bone("fore." + side)) * HAND)
		if weight[side] > 0.0:
			aims[side] = s.global_transform.affine_inverse() * (target[side].call() as Vector3)
	if lean:
		_lean(s, aims)
	for side: String in aims:
		_aim(s, side, aims[side])
	for side: String in SIDES:
		hand[side] = s.global_transform * (s.get_bone_global_pose(s.find_bone("fore." + side)) * HAND)

func _lean(s: Skeleton3D, aims: Dictionary) -> void:
	var chest := s.find_bone("chest")
	var turn := Vector3.ZERO           # axis times angle
	for side: String in aims:
		var at := s.get_bone_global_pose(chest).origin
		var shoulder := s.get_bone_global_pose(s.find_bone("arm." + side)).origin
		var short: float = shoulder.distance_to(aims[side]) - 0.54
		var axis := (shoulder - at).cross(aims[side] - at).normalized()
		turn += axis * clampf(short / shoulder.distance_to(at), 0.0, 1.0) * weight[side] / aims.size()
	if turn.length() > 0.001:
		var pose := s.get_bone_global_pose(chest)
		s.set_bone_global_pose(chest, Transform3D(Basis(turn.normalized(), turn.length()) * pose.basis, pose.origin))

func _aim(s: Skeleton3D, side: String, to: Vector3) -> void:
	var upper := s.find_bone("arm." + side)
	var lower := s.find_bone("fore." + side)
	var was_upper := s.get_bone_pose_rotation(upper)
	var was_lower := s.get_bone_pose_rotation(lower)

	var shoulder := s.get_bone_global_pose(upper)
	var elbow := s.get_bone_global_pose(lower)
	var long_upper := shoulder.origin.distance_to(elbow.origin)
	var long_lower := elbow.origin.distance_to(elbow * HAND)
	var way := (to - shoulder.origin).normalized()
	var far := clampf(shoulder.origin.distance_to(to), absf(long_upper - long_lower) + 0.01, long_upper + long_lower - 0.001)
	var along := (long_upper * long_upper - long_lower * long_lower + far * far) / (2.0 * far)
	var out := Vector3(SIDES[side] * 0.7, -0.4, -0.6)    # elbows go out and back
	out = (out - way * out.dot(way)).normalized()
	var bend := shoulder.origin + way * along + out * sqrt(maxf(0.0, long_upper * long_upper - along * along))

	var swing := Quaternion((elbow.origin - shoulder.origin).normalized(), (bend - shoulder.origin).normalized())
	s.set_bone_global_pose(upper, Transform3D(Basis(swing) * shoulder.basis, shoulder.origin))
	elbow = s.get_bone_global_pose(lower)
	swing = Quaternion((elbow * HAND - elbow.origin).normalized(), (shoulder.origin + way * far - elbow.origin).normalized())
	s.set_bone_global_pose(lower, Transform3D(Basis(swing) * elbow.basis, elbow.origin))

	s.set_bone_pose_rotation(upper, was_upper.slerp(s.get_bone_pose_rotation(upper), weight[side]))
	s.set_bone_pose_rotation(lower, was_lower.slerp(s.get_bone_pose_rotation(lower), weight[side]))
