extends RefCounted

const SIZE := 10
const STACK_LIMIT := 9


static func empty(size: int = SIZE) -> Array:
	var slots: Array = []
	for i in size:
		slots.append({"material": "", "count": 0})
	return slots


static func gain(slots: Array, id: String, amount: int, limit: int = STACK_LIMIT) -> int:
	if amount <= 0:
		return 0
	var remaining := amount
	for slot: Dictionary in slots:
		if slot.material != id:
			continue
		var added := mini(remaining, maxi(0, limit - slot.count))
		slot.count += added
		remaining -= added
		if remaining == 0:
			return amount
	for slot: Dictionary in slots:
		if not slot.material.is_empty():
			continue
		slot.material = id
		slot.count = mini(remaining, limit)
		remaining -= int(slot.count)
		if remaining == 0:
			break
	return amount - remaining


static func take(slots: Array, index: int, amount: int) -> bool:
	if index < 0 or index >= slots.size() or amount < 1 or slots[index].count < amount:
		return false
	var slot: Dictionary = slots[index]
	slot.count -= amount
	if slot.count == 0:
		slot.material = ""
	return true


static func roll(pool: Array, count: int, low: int, high: int) -> Array:
	var kinds := pool.duplicate()
	kinds.shuffle()
	return kinds.slice(0, count).map(func(id: String) -> Dictionary:
		return {"id": id, "amount": randi_range(low, high)})
