class_name TmwInventory
extends PanelContainer
## O inventário: um item por linha, com o ícone e o nome do [TmwItems] (o
## resto na dica, a [TmwItemTip]), e os equipados marcados. Segue a sessão dada
## no [method setup] e faz os pedidos a ela: o clique equipa, tira ou usa (ao
## soltar, porque arrastar leva o item à [TmwShortcuts]), e o botão direito
## larga um no chão (com o Shift, todos). O servidor recusa o que não pode.
## As abas filtram pela categoria do item (a [TmwCategoryTabs]), e o botão "..."
## abre o menu com a ordem da lista. Embaixo, o dinheiro, os espaços
## ocupados e a barra do peso, que são os do servidor.
##
## A lista não pega o foco: as teclas continuam com o jogo.

## O jogador escolheu outra ordem no menu (ou pelo [method setSort]).
signal sortChanged(sort: Sort)

## A ordem da lista. DEFAULT é a que vem do servidor. O número fica salvo: uma
## nova entra no fim.
enum Sort { DEFAULT, NAME, TYPE, AMOUNT, WEIGHT, TOTAL_WEIGHT }

const EQUIPPED_COLOR := Color.GOLD
## A cor da barra do peso: vazia, na metade (dali em diante, a vida e a mana não
## voltam sozinhas) e cheia, como no tema do ManaVerse.
const WEIGHT_COLORS: Array[Color] = [Color(0.196, 0.392, 0.863), Color(0.824, 0.706, 0.196), Color(0.784, 0.196, 0.196)]

## Se o jogador pode usar um item agora (o TmwClient troca; ex.: não, na
## troca de mapa). Equipar e largar, só o servidor decide.
var canUse := func() -> bool: return true

var _session: PlayerSession
## O item sem ícone leva um vazio do mesmo tamanho (os nomes ficam alinhados).
var _noIcon := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
## O item do clique esquerdo, que age ao soltar (0 = nenhum, ou virou arrastar).
var _pressed := 0
var _sort := Sort.DEFAULT

@onready var _tabs: TmwCategoryTabs = %tabs
@onready var _menu: MenuButton = %menu
@onready var _list: ItemList = %list
@onready var _money: Label = %money
@onready var _slots: Label = %slots
@onready var _weight: ProgressBar = %weight
@onready var _weightText: Label = %weightText


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_refresh)
	session.itemChanged.connect(_refresh.unbind(2))
	session.equipChanged.connect(_refresh.unbind(3))
	session.statusChanged.connect(_onStatusChanged)


func _ready() -> void:
	_tabs.tab_changed.connect(_refresh.unbind(1))
	_menu.about_to_popup.connect(_fillMenu)
	_menu.get_popup().id_pressed.connect(setSort)
	_list.item_clicked.connect(_onItemClicked)
	_list.gui_input.connect(_onListInput)
	_list.set_drag_forwarding(_dragItem, Callable(), Callable())


## Põe a janela na altura [param top] da tela, com os ícones das abas no tamanho
## [param factor]. A lista que não cabe nela rola.
func setTop(top: float, factor := 1.0) -> void:
	offset_top = top
	offset_bottom = top
	_tabs.setContentScale(factor)
	_list.custom_maximum_size.y = TmwItemList.roomOf(_list, self)


func _fillMenu() -> void:
	var popup := _menu.get_popup()
	popup.clear()
	popup.add_separator(tr('Sort by'))
	popup.add_radio_check_item(tr('Default order'), Sort.DEFAULT)
	popup.add_radio_check_item(tr('Name'), Sort.NAME)
	popup.add_radio_check_item(tr('Type'), Sort.TYPE)
	popup.add_radio_check_item(tr('Amount'), Sort.AMOUNT)
	popup.add_radio_check_item(tr('Weight'), Sort.WEIGHT)
	popup.add_radio_check_item(tr('Total weight'), Sort.TOTAL_WEIGHT)
	popup.set_item_checked(popup.get_item_index(_sort), true)


## Troca a ordem da lista (um [enum Sort]; o que não existe vira o DEFAULT).
func setSort(sort: int) -> void:
	var valid := (sort if sort in Sort.values() else Sort.DEFAULT) as Sort
	if valid == _sort:
		return
	_sort = valid
	_refresh()
	sortChanged.emit(_sort)


## Os itens da aba escolhida, na ordem escolhida. O empate fica pelo nome.
func _sortedIds() -> Array[int]:
	var ids: Array[int] = _session.items.keys().filter(_tabs.shows)
	if _sort == Sort.DEFAULT:
		return ids
	var keys: Dictionary[int, Array] = {}
	for id in ids:
		keys[id] = _sortKey(id)
	ids.sort_custom(func(a: int, b: int) -> bool: return keys[a] < keys[b])
	return ids


func _sortKey(id: int) -> Array:
	var info := TmwItems.infoOf(id)
	var weight := info.weight if info else 0
	var amount := _session.items[id]
	# sem os acentos, que iriam para depois do Z
	var itemName := TextServerManager.get_primary_interface().strip_diacritics(TmwItems.displayNameOf(id)).to_lower()
	match _sort:
		Sort.TYPE: return [TmwCategoryTabs.CATEGORIES.find(TmwItems.categoryOf(id)), info.type if info else '', itemName, id]
		Sort.AMOUNT: return [-amount, itemName, id]
		Sort.WEIGHT: return [-weight, itemName, id]
		Sort.TOTAL_WEIGHT: return [-weight * amount, itemName, id]
	return [itemName, id]


func _refresh() -> void:
	_list.clear()
	if not _session:
		return
	_refreshFooter()
	for id in _sortedIds():
		var amount := _session.items[id]
		var equipped := _session.isEquipped(id)
		var text := TmwItems.displayNameOf(id)
		if amount > 1:
			text += ' x' + GladeNumber.text(amount)
		if equipped:
			text = '[E] ' + text
		var icon := TmwItems.iconOf(id)
		var i := _list.add_item(text, icon if icon else _noIcon)
		_list.set_item_metadata(i, id)
		if equipped:
			_list.set_item_custom_fg_color(i, EQUIPPED_COLOR)
		_list.set_item_tooltip(i, TmwItems.summaryOf(id))


func _onStatusChanged(type: PlayerSession.Stat, _value: int) -> void:
	if type in [PlayerSession.Stat.WEIGHT, PlayerSession.Stat.MAX_WEIGHT,
			PlayerSession.Stat.USED_SLOTS, PlayerSession.Stat.MAX_SLOTS]:
		_refreshFooter()


func _refreshFooter() -> void:
	var money := _session.money
	_money.text = '%s: %s' % [TmwItems.displayNameOf(money), GladeNumber.text(_session.items.get(money, 0))] if money else ''
	_slots.text = tr('Slots: %d/%d') % [_session.getStat(PlayerSession.Stat.USED_SLOTS), _session.getStat(PlayerSession.Stat.MAX_SLOTS)]
	_refreshWeight(_session.getStat(PlayerSession.Stat.WEIGHT), _session.getStat(PlayerSession.Stat.MAX_WEIGHT))


func _refreshWeight(weight: int, maximum: int) -> void:
	# sem o máximo, o servidor ainda não o mandou
	var rate := clampf(float(weight) / maximum, 0.0, 1.0) if maximum > 0 else 0.0
	_weight.value = rate
	var fill: StyleBoxFlat = _weight.get_theme_stylebox('fill')
	fill.bg_color = WEIGHT_COLORS[0].lerp(WEIGHT_COLORS[1], rate * 2) if rate < 0.5 \
			else WEIGHT_COLORS[1].lerp(WEIGHT_COLORS[2], rate * 2 - 1)
	var text := TmwItems.weightText(weight)
	if maximum > 0:
		text += ' / ' + TmwItems.weightText(maximum)
	_weightText.text = tr('Weight: %s') % text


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
