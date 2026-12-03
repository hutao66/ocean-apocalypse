extends RigidBody3D

## An inextensible distance constraint with slack. No render nodes represent it.
var rest := Vector3.ZERO
var shore_anchor := Vector3.ZERO
var surface_height := 0.0
var tether_length := 1.6


func rig_at(where: Vector3, attach_point: Vector3, kilograms: float) -> void:
	rest = where
	shore_anchor = attach_point
	tether_length = rest.distance_to(shore_anchor) + 0.055
	position = rest
	mass = maxf(kilograms, 1.0)
	custom_integrator = true
	can_sleep = false
	lock_rotation = true
	gravity_scale = 0.0
	collision_layer = 0
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var hull_shape := BoxShape3D.new()
	hull_shape.size = Vector3(1.4, 0.48, 1.3)
	shape.shape = hull_shape
	add_child(shape)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var pose := state.transform
	var equilibrium := Vector3(rest.x, surface_height, rest.z)
	var velocity := state.linear_velocity + ((equilibrium - pose.origin) * 11.0 - state.linear_velocity * 4.0) * state.step
	var predicted := pose.origin + velocity * state.step
	var from_shore := predicted - shore_anchor
	var distance := from_shore.length()
	if distance > tether_length:
		var outward := from_shore / distance
		pose.origin = shore_anchor + outward * tether_length
		state.transform = pose
		velocity -= outward * maxf(velocity.dot(outward), 0.0)
	state.linear_velocity = velocity
