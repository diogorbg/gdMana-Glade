class_name TmwItemList
extends ItemList
## Uma lista de itens do jogo: a dica de cada linha é a [TmwItemTip] do item, o
## id no metadata dela. A dica fica ao lado da janela (a raiz da cena da lista),
## na altura da linha.

## O último lugar do mouse na lista.
var _mouse := Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position


func _make_custom_tooltip(_text: String) -> Object:
	var index := get_item_at_position(_mouse, true)
	if index < 0:
		return null
	var tip := TmwItemTip.create(get_item_metadata(index))
	var panel := owner as Control
	# o get_item_rect não conta a rolagem
	var y := get_item_rect(index).position.y - get_v_scroll_bar().value
	tip.placeBeside(panel if panel else self, self, y)
	return tip
