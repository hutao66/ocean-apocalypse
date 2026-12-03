extends Node3D


func set_fill_ratio(ratio: float) -> void:
	var volume: Node3D = $WaterGauge
	volume.scale.y = maxf(clampf(ratio, 0.0, 1.0), 0.001)
	volume.visible = ratio > 0.0001
