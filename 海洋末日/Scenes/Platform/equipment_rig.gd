extends Node3D

const CRANE_IDLE_REACH := 1.13
const CRANE_MAX_REACH := 6.10
const CRANE_MAX_DROP := 3.2
const CRANE_CABLE_HEIGHT := 0.08
const NET_HINGE := Vector3(0.0, 0.06, -0.32)


func set_crane_pose(yaw: float, pitch: float, cable_drop: float, reach: float = CRANE_IDLE_REACH) -> void:
	var extension := clampf(reach, 1.05, CRANE_MAX_REACH)
	var drop := clampf(cable_drop, 0.08, CRANE_MAX_DROP)
	var yaw_pivot: Node3D = $BoomYaw
	var pitch_pivot: Node3D = $BoomYaw/BoomPitch
	var extension_sections: Node3D = $BoomYaw/BoomPitch/Extensions
	var mount: Node3D = $BoomYaw/BoomPitch/Head
	var hook: Node3D = $BoomYaw/BoomPitch/Hook
	var wire: Node3D = $BoomYaw/BoomPitch/Hook/Wire
	yaw_pivot.rotation.y = yaw
	pitch_pivot.rotation.x = pitch
	# Overlapping sections stay attached at their roots through the full stroke.
	var stroke := extension - 0.74
	for section_index in extension_sections.get_child_count():
		var fraction := float(section_index + 1) / extension_sections.get_child_count()
		var start := 0.48 + stroke * (fraction - 0.25)
		var finish := 0.74 + stroke * fraction
		var section: Node3D = extension_sections.get_child(section_index)
		section.position.z = (start + finish) * 0.5
		section.scale.z = finish - start
	mount.position = Vector3(0.0, CRANE_CABLE_HEIGHT, extension)
	hook.position = mount.position + Vector3.DOWN.rotated(Vector3.RIGHT, -pitch) * drop
	hook.rotation.x = -pitch
	wire.position.y = drop * 0.5
	wire.scale.y = drop


func set_net_pose(lift: float, tilt: float) -> void:
	var frame: Node3D = $NetLift
	frame.position = NET_HINGE + Vector3.UP * lift
	frame.rotation.x = tilt


func set_pump_pose(angle: float) -> void:
	var crank: Node3D = $Crank
	var pushrod: Node3D = $Pushrod
	var wheel_pin := crank.position + Vector3(0.10, 0.153, 0.0).rotated(Vector3.RIGHT, angle)
	var guide := Vector3(0.36, 0.24, 0.012) + Vector3.UP * (sin(angle) * 0.034)
	var rod_axis := wheel_pin - guide
	crank.rotation.x = angle
	pushrod.position = (wheel_pin + guide) * 0.5
	pushrod.basis = Basis(Quaternion(Vector3.UP, rod_axis.normalized())).scaled_local(Vector3(1.0, rod_axis.length(), 1.0))
