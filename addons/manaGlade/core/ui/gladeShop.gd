class_name GladeShop
extends PanelContainer
## A loja de NPC (as janelas de compra e venda do ManaVerse, numa só). Abre no
## shopOpened da sessão dada no [method setup], com duas abas: comprar (o que o
## NPC vende) e vender (o que o jogador tem e o NPC compra), e as da
## [GladeCategoryTabs], que filtram a lista. O clique escolhe o item, o - e o +
## mudam a quantidade (com o Shift, de 10 em 10), o Máx. vai ao máximo, e o botão
## faz o pedido. A resposta (shopDone) aparece embaixo. Fecha no shopClosed: o
## Fechar e o Esc (no TmwClient) pedem.
##
## Nada pega o foco: as teclas continuam com o jogo.

const SHIFT_STEP := 10
## O máximo de uma compra (o MAX_AMOUNT do TMW): quem decide de verdade é o
## servidor, que conhece o limite de cada item.
const MAX_BUY := 30000
## A altura da lista, em pixels, se a tela deixar.
const LIST_HEIGHT := 280.0

var _session: PlayerSession
## O NPC da loja mostrada.
var _npc := ''
var _selling := false
## O item escolhido (0 = nenhum) e a quantidade.
var _item := 0
var _amount := 1
var _noIcon := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))

@onready var _title: Label = %title
@onready var _tabs: TabBar = %tabs
@onready var _categories: GladeCategoryTabs = %categories
@onready var _list: GladeItemList = %list
@onready var _less: Button = %less
@onready var _amountLabel: Label = %amount
@onready var _more: Button = %more
@onready var _max: Button = %max
@onready var _total: Label = %total
@onready var _money: Label = %money
@onready var _action: Button = %action
@onready var _result: Label = %result


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.shopOpened.connect(_onOpened)
	session.shopClosed.connect(hide)
	session.shopDone.connect(_onDone)
	session.itemChanged.connect(_refresh.unbind(2))
	session.equipChanged.connect(_refresh.unbind(3))


func _ready() -> void:
	_tabs.tab_changed.connect(_onTab)
	_categories.tab_changed.connect(_refresh.unbind(1))
	_list.item_selected.connect(_onSelected)
	_list.fieldsOf = func(item: int) -> Dictionary: return _session.getItemFields(item) if _session else {}
	_less.pressed.connect(_step.bind(-1))
	_more.pressed.connect(_step.bind(1))
	_max.pressed.connect(_toMax)
	_action.pressed.connect(_onAction)
	(%close as Button).pressed.connect(close)


## Põe a janela na altura [param top] da tela, com a lista no tamanho
## [param factor] ou no que couber.
func setTop(top: float, factor: float) -> void:
	offset_top = top
	offset_bottom = top
	_categories.setContentScale(factor)
	_list.custom_minimum_size.y = minf(LIST_HEIGHT * factor, GladeItemList.roomOf(_list, self))


## Pede para fechar (e esconde sem esperar a resposta).
func close() -> void:
	hide()
	if _session and _session.isShopOpen():
		_session.closeShop()


## Escolhe a aba de vender (true) ou a de comprar.
func showSelling(selling: bool) -> void:
	_tabs.current_tab = 1 if selling else 0
	_onTab(_tabs.current_tab)


## Escolhe o [param item] da lista, com a [param amount].
func choose(item: int, amount := 1) -> void:
	_item = item
	_amount = amount
	_refresh()


## O pedido do item escolhido.
func confirm() -> void:
	_onAction()


## A mesma loja de novo (o servidor mandou a lista mudada) fica na aba e no item.
func _onOpened() -> void:
	var again := visible and _npc == _session.shopNpc
	_npc = _session.shopNpc
	_title.text = _session.shopName
	if again:
		_refresh()
	else:
		_categories.current_tab = 0
		showSelling(false)
	show()


func _onTab(tab: int) -> void:
	_selling = tab == 1
	_item = 0
	_amount = 1
	_result.text = ''
	_refresh()


## O preço de cada item da aba, de todas as categorias: na de comprar, o que o NPC vende; na de vender,
## o que o jogador tem e ele compra (sem o equipado).
func _rows() -> Dictionary[int, int]:
	if not _selling:
		return _session.shopBuy
	var out: Dictionary[int, int] = {}
	for item in _session.items:
		if item in _session.shopSell and _sellable(item) > 0:
			out[item] = _session.shopSell[item]
	return out


## O Shop.sellable do servidor: a pilha, menos o item equipado.
func _sellable(item: int) -> int:
	return _session.items.get(item, 0) - int(_session.isEquipped(item))


func _maxAmount() -> int:
	if not _item:
		return 0
	if _selling:
		return _sellable(_item)
	var price: int = _session.shopBuy.get(_item, 0)
	@warning_ignore("integer_division")
	return mini(_session.shopMoneyAmount() / price, MAX_BUY) if price > 0 else MAX_BUY


func _refresh() -> void:
	if not _session or not _session.isShopOpen():
		return
	var rows := _rows()
	_categories.disableEmpty(rows.keys())
	if _item not in rows or not _categories.shows(_item):
		_item = 0
	_list.clear()
	for item in rows:
		if not _categories.shows(item):
			continue
		var text := GladeContent.items.displayNameOf(item)
		if _selling:
			text += ' x' + GladeNumber.text(_sellable(item))
		var icon := GladeContent.items.iconOf(item)
		var i := _list.add_item('%s — %s' % [text, GladeNumber.text(rows[item])], icon if icon else _noIcon)
		_list.set_item_metadata(i, item)
		_list.set_item_tooltip(i, GladeContent.items.summaryOf(item))
		if item == _item:
			_list.select(i)
	var most := _maxAmount()
	_amount = clampi(_amount, 1, maxi(most, 1))
	_amountLabel.text = GladeNumber.text(_amount)
	_less.disabled = _amount <= 1
	_more.disabled = _amount >= most
	_max.disabled = _amount >= most
	_total.text = tr('Total: %s') % GladeNumber.text(rows[_item] * _amount) if _item else ''
	_money.text = '%s: %s' % [GladeContent.items.displayNameOf(_session.shopMoney), GladeNumber.text(_session.shopMoneyAmount())]
	_action.text = tr('Sell') if _selling else tr('Buy')
	_action.disabled = most < 1


func _onSelected(index: int) -> void:
	choose(_list.get_item_metadata(index))


func _step(direction: int) -> void:
	_amount += direction * (SHIFT_STEP if Input.is_key_pressed(KEY_SHIFT) else 1)
	_refresh()


func _toMax() -> void:
	_amount = _maxAmount()
	_refresh()


func _onAction() -> void:
	if not _item or _amount > _maxAmount():
		return
	var amounts: Dictionary[int, int] = {_item: _amount}
	if _selling:
		_session.sellItems(amounts)
	else:
		_session.buyItems(amounts)


func _onDone(selling: bool, fail: PlayerSession.ShopFail) -> void:
	match fail:
		PlayerSession.ShopFail.OKAY:
			_result.text = tr('Sold.') if selling else tr('Bought.')
			_amount = 1
		PlayerSession.ShopFail.NO_MONEY: _result.text = tr('Not enough money.')
		PlayerSession.ShopFail.TOO_HEAVY: _result.text = tr('Too heavy.')
		PlayerSession.ShopFail.INV_FULL: _result.text = tr('Inventory is full.')
		_: _result.text = tr('The shop refused.')
	_refresh()
