extends Node
class_name InventorySystem

signal inventory_changed(books: Array, max_capacity: int)
signal book_added(book_data: Dictionary, new_count: int)
signal pickup_rejected_full()
signal books_cleared(deposited_books: Array)

@export var max_capacity: int = 5

var _books: Array[Dictionary] = []


func can_pickup() -> bool:
	return _books.size() < max_capacity


func get_count() -> int:
	return _books.size()


func get_books() -> Array[Dictionary]:
	return _books.duplicate(true)


func is_full() -> bool:
	return _books.size() >= max_capacity


func add_book(book_data: Dictionary) -> bool:
	if not can_pickup():
		pickup_rejected_full.emit()
		return false
	var copy := book_data.duplicate(true)
	_books.append(copy)
	book_added.emit(copy, _books.size())
	inventory_changed.emit(get_books(), max_capacity)
	return true


func deposit_all() -> Array[Dictionary]:
	if _books.is_empty():
		return []
	var deposited := get_books()
	_books.clear()
	books_cleared.emit(deposited)
	inventory_changed.emit(get_books(), max_capacity)
	return deposited


func drop_books(count: int) -> Array[Dictionary]:
	var dropped: Array[Dictionary] = []
	var to_drop := mini(count, _books.size())
	for _i in to_drop:
		dropped.append(_books.pop_back())
	if not dropped.is_empty():
		inventory_changed.emit(get_books(), max_capacity)
	return dropped


func clear() -> void:
	_books.clear()
	inventory_changed.emit(get_books(), max_capacity)
