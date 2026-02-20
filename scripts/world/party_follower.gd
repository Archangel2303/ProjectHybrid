extends Node3D

@export var spacing: float = 1.8
@export var catchup_speed: float = 7.0
@export var max_followers: int = 3

var followers: Array[Node3D] = []


func rebuild_from_party(party: Array) -> void:
	for child in followers:
		child.queue_free()
	followers.clear()
	var count: int = mini(max_followers, party.size())
	for i in count:
		var body: Node3D = Node3D.new()
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.mesh = CapsuleMesh.new()
		mesh.scale = Vector3(0.6, 0.9, 0.6)
		mesh.position.y = 0.9
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color.from_hsv(float(i) / 3.0, 0.7, 0.9)
		mesh.material_override = mat
		body.add_child(mesh)
		add_child(body)
		followers.append(body)


func update_positions(leader_position: Vector3, leader_basis: Basis, delta: float) -> void:
	var prev_position: Vector3 = leader_position
	for follower in followers:
		var target: Vector3 = prev_position + leader_basis.z * spacing
		var pos: Vector3 = follower.global_position
		follower.global_position = pos.lerp(target, clampf(catchup_speed * delta, 0.0, 1.0))
		follower.look_at(prev_position, Vector3.UP)
		prev_position = follower.global_position
