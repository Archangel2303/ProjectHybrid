extends Control
class_name DebugPanel

@export var enabled: bool = true


func print_keepsake_metrics(unit) -> void:
	if not enabled or not unit:
		return
	print("[DebugPanel] %s | Stability=%d Trauma=%d Bond=%d BreakChance=%.3f" % [
		unit.nickname,
		unit.stability,
		unit.trauma,
		unit.bond,
		unit.get_break_chance(),
	])


func print_world_metrics() -> void:
	if not enabled:
		return
	var campaign_manager: Node = get_node_or_null("/root/CampaignManager")
	var resonance_manager: Node = get_node_or_null("/root/ResonanceManager")
	var biome_manager: Node = get_node_or_null("/root/BiomeManager")
	if not campaign_manager or not resonance_manager or not biome_manager:
		return
	var current_biome: String = campaign_manager.get("current_biome")
	print("[DebugPanel] Resonance=%d Biome=%s BiomeLevel=%d" % [
		int(resonance_manager.get("resonance")),
		current_biome,
		biome_manager.call("get_biome_level", current_biome),
	])


func print_campaign_metrics(campaign_manager: Node) -> void:
	if not enabled or not campaign_manager:
		return
	print("[DebugPanel] Roster=%d Party=%s" % [
		campaign_manager.roster.size(),
		str(campaign_manager.active_party_indices),
	])
	if campaign_manager.current_expedition.is_empty():
		print("[DebugPanel] Expedition: none")
		return
	var nodes: Array = campaign_manager.current_expedition.get("nodes", [])
	var idx: int = int(campaign_manager.current_expedition.get("index", 0))
	var summary: Array[String] = []
	for i in nodes.size():
		summary.append("%s%s" % ["*" if i == idx else "", String(nodes[i].type)])
	print("[DebugPanel] Expedition Nodes=%s" % str(summary))


func log_line(text: String) -> void:
	if enabled:
		print("[DebugPanel] %s" % text)
