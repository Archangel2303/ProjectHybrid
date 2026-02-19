extends Node


func build_queue(allies: Array, enemies: Array) -> Array:
	var queue: Array = []
	for unit in allies:
		if unit and unit.is_alive():
			queue.append(unit)
	for unit in enemies:
		if unit and unit.is_alive():
			queue.append(unit)
	queue.sort_custom(func(a, b) -> bool:
		return a.effective_speed() > b.effective_speed()
	)
	return queue
