class_name TmwInventory
extends PanelContainer
## O inventário: um item por linha, com o ícone e o nome do [TmwItems] (o
## resto na dica, a [TmwItemTip]), e os equipados marcados. Segue a sessão dada
## no [method setup] e faz os pedidos a ela: o clique equipa, tira ou usa (ao
## soltar, porque arrastar leva o item à [TmwShortcuts]), e o botão direito
## larga um no chão (com o Shift, todos). O servidor recusa o que não pode.
## As abas filtram pela categoria do item ([method TmwItems.categoryOf]). Embaixo,
## o dinheiro, os espaços ocupados e o peso, que são os do servidor.
##
## A lista não pega o foco: as teclas continuam com o jogo.

const EQUIPPED_COLOR := Color.GOLD
## A categoria de cada aba, depois da primeira (a de todos os itens).
const TABS: Array[TmwItems.Category] = [TmwItems.Category.USABLE, TmwItems.Category.EQUIPMENT,
		TmwItems.Category.GENERIC, TmwItems.Category.COIN]
## O ícone de cada uma, nos dados do cliente. Sem o arquivo, a aba fica com o nome.
const TAB_ICONS: Array[String] = ['use-potion-b.png', 'armor-shield-steelshield.png',
		'generic-bone.png', 'generic-casinocoins.png']
const ICONS_DIR := 'graphics/items'

## Se o jogador pode usar um item agora (o TmwClient troca; ex.: não, na
## troca de mapa). Equipar e largar, só o servidor decide.
var canUse := func() -> bool: return true

var _session: PlayerSession
## O item sem ícone leva um vazio do mesmo tamanho (os nomes ficam alinhados).
var _noIcon := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
## O item do clique esquerdo, que age ao soltar (0 = nenhum, ou virou arrastar).
var _pressed := 0

@onready var _tabs: TabBar = %tabs
@onready var _list: ItemList = %list
@onready var _money: Label = %money
@onready var _slots: Label = %slots
@onready var _weight: Label = %weight


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_refresh)
	session.itemChanged.connect(_refresh.unbind(2))
	session.equipChanged.connect(_refresh.unbind(3))
	session.statusChanged.connect(_onStatusChanged)


func _ready() -> void:
	_setTabIcons()
	_tabs.tab_changed.connect(_refresh.unbind(1))
	_list.item_clicked.connect(_onItemClicked)
	_list.gui_input.connect(_onListInput)
	_list.set_drag_forwarding(_dragItem, Callable(), Callable())


## Troca o nome das abas pelo ícone, e o nome vai para a dica.
func _setTabIcons() -> void:
	for i in TAB_ICONS.size():
		var texture := TmwData.texture(TmwData.path(ICONS_DIR.path_join(TAB_ICONS[i])))
		if not texture:
			continue
		# uma cópia: o setTop muda o tamanho dela
		_tabs.set_tab_icon(i + 1, ImageTexture.create_from_image(texture.get_image()))
		_tabs.set_tab_tooltip(i + 1, _tabs.get_tab_title(i + 1))
		_tabs.set_tab_title(i + 1, '')


## Põe a janela na altura [param top] da tela, com os ícones das abas no tamanho
## [param factor]. A lista que não cabe nela rola.
func setTop(top: float, factor := 1.0) -> void:
	offset_top = top
	offset_bottom = top
	for i in _tabs.tab_count:
		var icon := _tabs.get_tab_icon(i) as ImageTexture
		if icon:
			icon.set_size_override(Vector2i((Vector2(icon.get_image().get_size()) * factor).round()))
			# a aba só se mede de novo com outro ícone
			_tabs.set_tab_icon(i, null)
			_tabs.set_tab_icon(i, icon)
	_list.custom_maximum_size.y = TmwItemList.roomOf(_list, self)


## Se a aba escolhida mostra o item [param id].
func _inTab(id: int) -> bool:
	var tab := _tabs.current_tab
	return tab <= 0 or TmwItems.categoryOf(id) == TABS[tab - 1]


func _refresh() -> void:
	_list.clear()
	if not _session:
		return
	_refreshFooter()
	for id in _session.items:
		if not _inTab(id):
			continue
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
		_list.set_item_tooltip(i, TmwItems.summaryOf(id))


func _onStatusChanged(type: PlayerSession.Stat, _value: int) -> void:
	if type in [PlayerSession.Stat.WEIGHT, PlayerSession.Stat.USED_SLOTS, PlayerSession.Stat.MAX_SLOTS]:
		_refreshFooter()


func _refreshFooter() -> void:
	var money := _session.money
	_money.text = '%s: %d' % [TmwItems.displayNameOf(money), _session.items.get(money, 0)] if money else ''
	_slots.text = tr('Slots: %d/%d') % [_session.getStat(PlayerSession.Stat.USED_SLOTS), _session.getStat(PlayerSession.Stat.MAX_SLOTS)]
	_weight.text = tr('Weight: %s') % TmwItems.weightText(_session.getStat(PlayerSession.Stat.WEIGHT))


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
