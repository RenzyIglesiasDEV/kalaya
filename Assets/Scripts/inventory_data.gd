extends RefCounted

signal changed

const CAPACITY := 20
const STACK_LIMIT := 99
const HP_POTION := "hp_potion"
const HEAL_AMOUNT := 10

var slots: Array[Dictionary] = []

func _init() -> void:
	for index in range(CAPACITY):
		slots.append({})

func add_item(item_id: String, quantity: int = 1) -> bool:
	if item_id != HP_POTION or quantity <= 0:
		return false
	var available := 0
	for slot in slots:
		available += STACK_LIMIT if slot.is_empty() else STACK_LIMIT - int(slot.get("quantity", 0))
	if available < quantity:
		return false
	var remaining := quantity
	# Fill existing stacks first, then empty slots.
	for fill_empty in [false, true]:
		for index in range(CAPACITY):
			var slot := slots[index]
			if slot.is_empty() != fill_empty:
				continue
			var count := int(slot.get("quantity", 0))
			var added := mini(STACK_LIMIT - count, remaining)
			if added <= 0:
				continue
			slots[index] = {"item_id": item_id, "quantity": count + added}
			remaining -= added
			if remaining == 0:
				changed.emit()
				return true
	return false

func remove_one(index: int) -> bool:
	if index < 0 or index >= CAPACITY or slots[index].is_empty():
		return false
	var count := int(slots[index]["quantity"]) - 1
	if count == 0:
		slots[index] = {}
	else:
		slots[index]["quantity"] = count
	changed.emit()
	return true

func to_save_data() -> Array:
	return slots.duplicate(true)

func restore(data: Variant) -> void:
	for index in range(CAPACITY):
		slots[index] = {}
	if data is Array:
		for index in range(mini(data.size(), CAPACITY)):
			var entry: Variant = data[index]
			if not (entry is Dictionary) or entry.get("item_id", "") != HP_POTION:
				continue
			var quantity: Variant = entry.get("quantity", 0)
			if typeof(quantity) not in [TYPE_INT, TYPE_FLOAT] or int(quantity) <= 0:
				continue
			slots[index] = {"item_id": HP_POTION, "quantity": mini(int(quantity), STACK_LIMIT)}
	changed.emit()
