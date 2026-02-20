extends Resource
class_name ExpeditionTableDef

@export var biome_id: String = "Ashen Wilds"
@export var rows: Array[Resource] = []


func get_row_for_level(level: int) -> Resource:
	if rows.is_empty():
		return null
	var band: String = _band_for_level(level)
	for row in rows:
		var row_band: String = ""
		if row is Resource:
			row_band = str(row.get("band_name"))
		if row_band == band:
			return row
	return rows[0]


func _band_for_level(level: int) -> String:
	if level <= 2:
		return "A"
	if level <= 4:
		return "B"
	return "C"
