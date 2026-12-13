class_name TmwItemList
extends ItemList
## Uma lista de itens do jogo: a dica de cada linha é a [TmwItemTip] do item, o
## id no metadata dela.

## O último lugar do mouse na lista.
var _mouse := Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position


func _make_custom_tooltip(_text: String) -> Object:
	var index := get_item_at_position(_mouse, true)
	return TmwItemTip.create(get_item_metadata(index)) if index >= 0 else null
