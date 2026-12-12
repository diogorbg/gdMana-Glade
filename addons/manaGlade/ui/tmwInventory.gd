class_name TmwInventory
extends PanelContainer
## O inventário: um item por linha, com o ícone e o nome do [TmwItems] (a
## descrição e o efeito na dica), e os equipados marcados. Segue a sessão dada
## no [method setup] e faz os pedidos a ela: o clique equipa, tira ou usa (ao
## soltar, porque arrastar leva o item à [TmwShortcuts]), e o botão direito
## larga um no chão (com o Shift, todos). O servidor recusa o que não pode.
##
## A lista não pega o foco: as teclas continuam com o jogo.

const EQUIPPED_COLOR := Color.GOLD
## O que sobra embaixo, até a beirada da tela, em pixels.
const BOTTOM := 8.0

## Se o jogador pode usar um item agora (o TmwClient troca; ex.: não, na
## troca de mapa). Equipar e largar, só o servidor decide.
var canUse := func() -> bool: return true

var _session: PlayerSession
## O item sem ícone leva um vazio do mesmo tamanho (os nomes ficam alinhados).
var _noIcon := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
## O item do clique esquerdo, que age ao soltar (0 = nenhum, ou virou arrastar).
var _pressed := 0

@onready var _list: ItemList = %list


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_refresh)
	session.itemChanged.connect(_refresh.unbind(2))
	session.equipChanged.connect(_refresh.unbind(3))


func _ready() -> void:
	_list.item_clicked.connect(_onItemClicked)
	_list.gui_input.connect(_onListInput)
	_list.set_drag_forwarding(_dragItem, Callable(), Callable())
	get_viewport().size_changed.connect(_limitHeight)
	_limitHeight()


## Põe a janela na altura [param top] da tela.
func setTop(top: float) -> void:
	offset_top = top
	offset_bottom = top
	_limitHeight()


## A lista que não cabe na tela rola.
func _limitHeight() -> void:
	var box := _list.get_parent_control()
	var header := get_theme_stylebox('panel').get_minimum_size().y + box.get_theme_constant('separation') \
			+ (%title as Control).get_combined_minimum_size().y
	_list.custom_maximum_size.y = maxf(get_viewport_rect().size.y - offset_top - BOTTOM - header, 0)


func _refresh() -> void:
	_list.clear()
	for id in _session.items:
		var amount := _session.items[id]
		var equipped := _session.isEquipped(id)
		var text := TmwItems.displayNameOf(id)
		if amount > 1:
			text += ' x%d' % amount
		if equipped:
			text = '[E] ' + text
		var icon := TmwItems.iconOf(id)
		var i := _list.add_item(text, icon if icon else _noIcon)
		_list.set_item_metadata(i, id)
		if equipped:
			_list.set_item_custom_fg_color(i, EQUIPPED_COLOR)
		var info := TmwItems.infoOf(id)
		if info:
			_list.set_item_tooltip(i, tr(info.description) + ('\n' + info.effect if info.effect else ''))


func _onItemClicked(index: int, _at: Vector2, button: int) -> void:
	var id: int = _list.get_item_metadata(index)
	if button == MOUSE_BUTTON_RIGHT:
		_session.dropItem(id, _session.items.get(id, 0) if Input.is_key_pressed(KEY_SHIFT) else 1)
	elif button == MOUSE_BUTTON_LEFT:
		_pressed = id


func _onListInput(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _pressed:
		var id := _pressed
		_pressed = 0
		activate(id)


func _dragItem(at: Vector2) -> Variant:
	var index := _list.get_item_at_position(at, true)
	if index < 0:
		return null
	var id: int = _list.get_item_metadata(index)
	_pressed = 0
	_list.set_drag_preview(TmwShortcutSlot.dragPreview(TmwItems.iconOf(id), TmwItems.displayNameOf(id)))
	return TmwShortcutSlot.itemDrag(id)


## Equipa, tira ou usa o [param id], como o clique.
func activate(id: int) -> void:
	if not _session.items.has(id):
		return
	if _session.isEquipped(id):
		_session.unequip(id)
	elif TmwItems.isEquipment(id):
		_session.equip(id)
	elif canUse.call():
		_session.useItem(id)
