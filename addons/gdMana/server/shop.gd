class_name Shop extends RefCounted
## Uma loja de NPC aberta para um jogador (o NPC shop do eAthena): vende os itens
## dela e compra os do jogador. Quem abre é o script, pelo ScriptRes.shop(); o
## jogador guarda a aberta (PlayerServer.shop) e compra e vende por ela. As
## listas de itens podem vir de uma tabela (setup). Ver docs/gdmana.md, "Lojas".

const Fail = PlayerSession.ShopFail

## O item que é o dinheiro (o Zeny do eAthena; no jogo, um item de tipo COIN,
## como o gold). 0 = não configurado: só abrem as lojas de outra moeda.
const SETTING_MONEY := 'gdmana/items/money'

## As linhas de cada loja da tabela, pela key: {item, price, coin, condition}.
static var _tables: Dictionary[StringName, Array] = {}

## O NPC da loja (o nome do nó) e o nome mostrado.
var npcId: String
var npcName: String
## O que a loja vende: o preço de cada item, pelo id, na ordem do script.
var prices: Dictionary[int, int] = {}
## A moeda das compras. A loja de outra moeda que não o money() não compra os
## itens do jogador (como o itemshop do Hercules).
var coin := 0

## [param items] já conferidos pelo ScriptRes.shop ({id: preço}, ver priceOf).
## [param coinItem] 0 = o money().
@warning_ignore("shadowed_variable")
func _init(npcId: String, npcName: String, items: Dictionary = {}, coinItem := 0) -> void:
	self.npcId = npcId
	self.npcName = npcName
	coin = coinItem if coinItem else money()
	for item: int in items:
		prices[item] = priceOf(item, items[item])

static func money() -> int:
	return int(ProjectSettings.get_setting(SETTING_MONEY, 0))

## Lê a tabela das lojas (coluna → texto; o shops.tsv do jogo): shop (a key),
## item (nome no Registry.items), price (vazio = -1, ver priceOf), coin (nome do
## item; vazio = o money()) e condition (texto livre, que só o script entende).
## Precisa do Registry.setup antes. A linha com erro fica de fora.
static func setup(rows: Array[Dictionary]) -> void:
	_tables.clear()
	for i in rows.size():
		var row := rows[i]
		var err := ''
		var key := StringName(_cell(row, 'shop'))
		var itemName := _cell(row, 'item')
		var priceText := _cell(row, 'price')
		var coinName := _cell(row, 'coin')
		if not key: err = 'falta a shop'
		elif itemName not in Registry.items: err = "item: '%s' não existe em Registry.items" % itemName
		elif priceText and not priceText.is_valid_int(): err = "price: '%s' não é inteiro" % priceText
		elif coinName and coinName not in Registry.items: err = "coin: '%s' não existe em Registry.items" % coinName
		if err:
			ManaLog.error('Shop.setup, linha %d: %s' % [i + 1, err])
			continue
		if key not in _tables: _tables[key] = []
		_tables[key].append({
			'item': Registry.items[itemName],
			'price': int(priceText) if priceText else -1,
			'coin': Registry.items[coinName] if coinName else 0,
			'condition': _cell(row, 'condition'),
		})

static func hasTable(key: StringName) -> bool:
	return key in _tables

## As condições que aparecem na loja [param key] da tabela, sem repetir.
static func conditionsOf(key: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in _tables.get(key, []):
		if row.condition and row.condition not in out: out.append(row.condition)
	return out

## Monta a loja pela [param key] da tabela: as linhas sem condição e as de uma
## das [param conditions]. Um item repetido fica no lugar da primeira linha dele,
## com o preço e a moeda da última. Devolve o erro ('' = ok).
func readTable(key: StringName, conditions: PackedStringArray) -> String:
	if key not in _tables: return "a loja '%s' não está na tabela" % key
	var coins: Dictionary[int, int] = {}
	for row: Dictionary in _tables[key]:
		if row.condition and row.condition not in conditions: continue
		prices[row.item] = priceOf(row.item, row.price)
		coins[row.item] = row.coin if row.coin else money()
	var used := coins.values()
	for c: int in used:
		if c != used[0]:
			return "a loja '%s' mistura moedas (%s e %s)" % [key, Registry.itemName(used[0]), Registry.itemName(c)]
	if used: coin = used[0]
	return ''

## O preço do item na lista do script: o negativo -N é N vezes o price do
## items.tsv (o -1 dos _shops.txt, como no npc_parse_shop).
static func priceOf(item: int, price: int) -> int:
	if price >= 0: return price
	var res := Registry.getItem(item)
	return res.price * -price if res else 0

## Quanto a loja paga por um [param item] (o sellPrice do ItemRes). 0 = não
## compra: o item sem preço, a moeda e tudo na loja de outra moeda.
func sellPriceOf(item: int) -> int:
	var res := Registry.getItem(item)
	if not res or coin != money() or res.type == ItemRes.Type.COIN or item == coin: return 0
	return res.sellPrice()

## Quanto a loja paga por cada item que [param p] tem e por cada um que ela
## vende (para vender de volta o que acabou de comprar): o clif_selllist.
func sellList(p: PlayerItems) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for item: int in p.items.keys() + prices.keys():
		var price := sellPriceOf(item)
		if price > 0: out[item] = price
	return out

## O npc_buylist do eAthena: [param p] compra [param amounts] (item →
## quantidade), tudo ou nada. Os itens que não cabem recusam a compra inteira.
func buy(p: PlayerItems, amounts: Dictionary[int, int]) -> Fail:
	if not _validAmounts(amounts): return Fail.REFUSED
	var total := 0
	for item in amounts:
		if item not in prices: return Fail.REFUSED
		total += prices[item] * amounts[item]
	var take := {coin: total} if total > 0 else {}
	if p.items.get(coin, 0) < total: return Fail.NO_MONEY
	if p.fitItems(amounts, take) != PlayerSession.PickupFail.OKAY: return Fail.INV_FULL
	p.changeItems(take, amounts)
	return Fail.OKAY

## O npc_selllist do eAthena: [param p] vende [param amounts], tudo ou nada.
## Como lá, o item equipado também se vende (e sai do corpo com o último). O
## dinheiro que passaria do máximo recusa a venda (lá, ele é cortado no MAX_ZENY).
func sell(p: PlayerItems, amounts: Dictionary[int, int]) -> Fail:
	if not _validAmounts(amounts): return Fail.REFUSED
	var total := 0
	for item in amounts:
		var price := sellPriceOf(item)
		if price <= 0 or p.items.get(item, 0) < amounts[item]: return Fail.REFUSED
		total += price * amounts[item]
	var give := {coin: total}
	if p.fitItems(give, amounts) != PlayerSession.PickupFail.OKAY: return Fail.INV_FULL
	p.changeItems(amounts, give)
	return Fail.OKAY

## O pedido do cliente: pelo menos um item, todos existentes, e as quantidades
## positivas.
static func _validAmounts(amounts: Dictionary[int, int]) -> bool:
	if amounts.is_empty(): return false
	for item in amounts:
		if not Registry.getItem(item) or amounts[item] <= 0: return false
	return true

static func _cell(row: Dictionary, column: String) -> String:
	return str(row.get(column, '')).strip_edges()
