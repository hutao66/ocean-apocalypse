extends RefCounted

const CRANE_REST_REACH := 1.15
const CRANE_WATER_PITCH := -0.045


static func rest(device: Node3D, kind: String) -> void:
	if kind == "net":
		device.set_net_pose(0.0, 0.0)
	else:
		device.set_crane_pose(0.0, -0.12, 0.26, CRANE_REST_REACH)


static func animate(device: Node3D, kind: String, progress: float, pickup: Vector3, cargo: Node3D) -> void:
	if kind == "net":
		_animate_net(device, progress, pickup, cargo)
	else:
		_animate_crane(device, progress, pickup, cargo)


static func _animate_net(device: Node3D, progress: float, pickup: Vector3, cargo: Node3D) -> void:
	var raise := _phase(progress, 0.31, 0.62)
	var tip := _phase(progress, 0.60, 0.81)
	var reset := _phase(progress, 0.86, 1.0)
	device.set_net_pose(0.50 * raise * (1.0 - reset), -0.73 * tip * (1.0 - reset))
	var basket := device.get_node("NetLift/GrabPoint") as Node3D
	var basket_position := basket.global_position + Vector3.UP * 0.13
	var deck_drop := device.to_global(Vector3(0.0, 0.39, -0.80))
	if progress < 0.31:
		cargo.global_position = pickup.lerp(basket_position, _phase(progress, 0.02, 0.31))
	else:
		cargo.global_position = basket_position.lerp(deck_drop, _phase(progress, 0.71, 0.89))


static func _animate_crane(device: Node3D, progress: float, pickup: Vector3, cargo: Node3D) -> void:
	var local_pickup := device.to_local(pickup)
	var horizontal_distance := Vector2(local_pickup.x, local_pickup.z).length()
	var pickup_heading := atan2(local_pickup.x, local_pickup.z)
	var reach := clampf(horizontal_distance / cos(CRANE_WATER_PITCH), 1.05, 6.09)
	var aim := _phase(progress, 0.0, 0.22)
	var lower := _phase(progress, 0.19, 0.36)
	var raise := _phase(progress, 0.36, 0.53)
	var swing := _phase(progress, 0.52, 0.78)
	var unload := _phase(progress, 0.78, 0.91)
	var reset := _phase(progress, 0.91, 1.0)

	var heading := lerp_angle(0.0, pickup_heading, aim)
	heading = lerp_angle(lerp_angle(heading, PI, swing), 0.0, reset)
	var extension := lerpf(lerpf(CRANE_REST_REACH, reach, aim), CRANE_REST_REACH, swing)
	var pitch := lerpf(lerpf(-0.12, CRANE_WATER_PITCH, aim), -0.12, swing)
	var drop_to_water := 1.06 - local_pickup.y + sin(-CRANE_WATER_PITCH) * reach
	var drop := lerpf(0.26, drop_to_water, lower * (1.0 - raise))
	drop = lerpf(drop, 0.90, unload * (1.0 - reset))
	device.set_crane_pose(heading, pitch, drop, extension)

	var grab := device.get_node("BoomYaw/BoomPitch/Hook/GrabPoint") as Node3D
	if progress >= 0.36 and progress < 0.91:
		cargo.global_position = grab.global_position
	elif progress >= 0.91:
		cargo.global_position = device.to_global(Vector3(0.0, 0.12, -CRANE_REST_REACH))
	else:
		cargo.global_position = pickup


static func _phase(progress: float, start: float, finish: float) -> float:
	return smoothstep(start, finish, progress)
