class_name GladeItemList
extends ItemList
## Uma lista de itens do jogo: a dica de cada linha é a [GladeItemTip] do item, o
## id no metadata dela. A dica fica ao lado da janela (a raiz da cena da lista),
## na altura da linha.

## O que sobra embaixo da janela, até a beirada da tela, em pixels.
const BOTTOM := 8.0

## Os números do item que mudam com o jogador, para a dica (a janela da lista
## troca; ver [method PlayerSession.getItemFields]).
var fieldsOf := func(_item: int) -> Dictionary: return {}

## O último lugar do mouse na lista.
var _mouse := Vector2.ZERO


## A altura que a [param list], numa VBoxContainer, pode ter para a
## [param panel], a janela dela, caber na tela.
static func roomOf(list: ItemList, panel: PanelContainer) -> float:
	# somando os outros: a altura da lista só se atualiza no desenho
	var box := list.get_parent_control()
	var others := panel.get_theme_stylebox('panel').get_minimum_size().y
	for other: Control in box.get_children():
		if other != list and other.visible:
			others += other.get_combined_minimum_size().y + box.get_theme_constant('separation')
	return maxf(panel.get_viewport_rect().size.y - panel.offset_top - BOTTOM - others, 0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position


func _make_custom_tooltip(_text: String) -> Object:
	var index := get_item_at_position(_mouse, true)
	if index < 0:
		return null
	var item: int = get_item_metadata(index)
	var tip := GladeItemTip.create(item, '', fieldsOf.call(item))
	var panel := owner as Control
	# o get_item_rect não conta a rolagem
	var y := get_item_rect(index).position.y - get_v_scroll_bar().value
	tip.placeBeside(panel if panel else self, self, y)
	return tip
