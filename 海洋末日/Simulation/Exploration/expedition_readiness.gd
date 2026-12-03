extends RefCounted

const DOCK := "expedition_dock"
const BOAT := "survey_boat"
const CUTTER := "survey_cutter"
const RIG := "dive_rig"
const SUBMARINE := "survey_submarine"


static func level(construction) -> Dictionary:
	var boat_quality := 0
	if construction.has_equipment(CUTTER):
		boat_quality = 2
	elif construction.has_equipment(BOAT):
		boat_quality = 1
	return {
		"dock": construction.has_equipment(DOCK),
		"boat_quality": boat_quality,
		"underwater_rig": construction.has_equipment(RIG),
		"upgraded_submarine": construction.has_equipment(SUBMARINE),
	}
