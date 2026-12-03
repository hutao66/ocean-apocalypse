extends RefCounted

const DEFAULT_PORT := 18123


static func disabled() -> bool:
	return OS.get_environment("OCEAN_DOOM_AI_PORT") == "0"


static func endpoint() -> String:
	var configured_port := OS.get_environment("OCEAN_DOOM_AI_PORT")
	var port := int(configured_port) if configured_port.is_valid_int() else DEFAULT_PORT
	if port < 1024 or port > 65535:
		port = DEFAULT_PORT
	return "http://127.0.0.1:%d/v1/chat/completions" % port


static func headers() -> PackedStringArray:
	var result := PackedStringArray(["Content-Type: application/json"])
	var token := OS.get_environment("OCEAN_DOOM_AI_KEY")
	if not token.is_empty() and token.is_valid_hex_number(false):
		result.append("Authorization: Bearer " + token)
	return result
