class_name Shop extends RefCounted
## Uma loja de NPC aberta para um jogador (o NPC shop do eAthena): vende os itens
## dela e compra os do jogador. Quem abre é o script, pelo ScriptRes.shop(); o
## jogador guarda a aberta (PlayerServer.shop) e compra e vende por ela. As
## listas de itens podem vir de tabelas, uma por moeda (addTable). Ver
## docs/gdmana.md, "Lojas".

const Fail = PlayerSession.ShopFail

## O item que é o dinheiro (o Zeny do eAthena; no jogo, um item de tipo COIN,
## como o gold). 0 = não configurado: só abrem as lojas de outra moeda.
const SETTING_MONEY := 'gdmana/items/money'

## As lojas das tabelas, pela key: {coin, rate, rows}. Cada linha: {item,
## price, sell, condition}, com os preços já convertidos (null = vazio).
static var _tables: Dictionary[StringName, Dictionary] = {}
## As moedas das tabelas (addTable): são moeda em todas as lojas.
static var _coins: Dictionary[int, bool] = {}

## O NPC da loja (o nome do nó) e o nome mostrado.
var npcId: String
var npcName: String
## O que a loja vende: o preço de cada item, pelo id, na ordem do script.
var prices: Dictionary[int, int] = {}
## O que a loja paga pelos itens da tabela com sell (0 = não compra aquele).
var sells: Dictionary[int, int] = {}
## A moeda das compras e das vendas.
var coin := 0
## Quanto do money() vale uma moeda, para comprar os itens sem sell numa loja de
## outra moeda. 0 = ela não compra esses (como o itemshop do Hercules).
var rate := 0
## A loja da tabela e as condições do shop(), para o refresh.
var _key: StringName
var _conditions: Array = []

## [param items] já conferidos pelo ScriptRes.shop ({id: preço}, ver priceOf).
@warning_ignore("shadowed_variable")
func _init(npcId: String, npcName: String, items: Dictionary = {}) -> void:
	self.npcId = npcId
	self.npcName = npcName
	coin = money()
	for item: int in items:
		prices[item] = priceOf(item, items[item])

static func money() -> int:
	return int(ProjectSettings.get_setting(SETTING_MONEY, 0))

static func clear() -> void:
	_tables.clear()
	_coins.clear()

## O item é dinheiro: o money(), a moeda de uma tabela ou o tipo COIN. A loja só
## o compra com o sell na tabela dela (a troca de moedas é sempre explícita).
static func isCoin(item: int) -> bool:
	if item == money() or item in _coins: return true
	var res := Registry.getItem(item)
	return res != null and res.type == ItemRes.Type.COIN

## Soma as lojas de uma tabela (coluna → texto; os shops*.tsv do jogo), todas na
## moeda [param coinItem] (0 = o money()), com a taxa [param coinRate] (ver
## rate). Colunas: shop (a key), item (nome no Registry.items), price e sell (o
## preço de venda e o de compra; vazio = não vende / a regra geral; -N = N vezes
## o price ou o sellPrice do item, convertido pela taxa) e condition (texto
## livre, que só o script entende). A linha com erro fica de fora, e a key que
## já está em outra tabela também.
static func addTable(rows: Array[Dictionary], coinItem := 0, coinRate := 0) -> void:
	var other := coinItem != 0 and coinItem != money()
	if other: _coins[coinItem] = true
	var added: Dictionary[StringName, Dictionary] = {}
	for i in rows.size():
		var row := rows[i]
		var key := StringName(_cell(row, 'shop'))
		var itemName := _cell(row, 'item')
		var line := {'item': Registry.items.get(itemName, 0), 'condition': _cell(row, 'condition')}
		var err := ''
		if not key: err = 'falta a shop'
		elif key in _tables: err = "a loja '%s' já está em outra tabela" % key
		elif not line.item: err = "item: '%s' não existe em Registry.items" % itemName
		else:
			for column in ['price', 'sell']:
				var text := _cell(row, column)
				if text and not text.is_valid_int(): err = "%s: '%s' não é inteiro" % [column, text]
				elif text.begins_with('-') and other and coinRate <= 0: err = '%s: -N numa moeda sem taxa' % column
				else: line[column] = _convert(line.item, int(text), column == 'sell', other, coinRate) if text else null
				if err: break
		if err:
			ManaLog.error('Shop.addTable, linha %d: %s' % [i + 1, err])
			continue
		if key not in added: added[key] = {'coin': coinItem if other else 0, 'rate': coinRate, 'rows': []}
		added[key].rows.append(line)
	_tables.merge(added)

## O preço [param value] da tabela: o -N vira N vezes o price (ou o sellPrice) do
## item, dividido pela taxa na outra moeda (para cima na venda, para baixo na compra).
static func _convert(item: int, value: int, selling: bool, other: bool, coinRate: int) -> int:
	if value >= 0: return value
	var res := Registry.getItem(item)
	var base := -value * ((res.sellPrice() if selling else res.price) if res else 0)
	if not other: return base
	@warning_ignore("integer_division")
	return base / coinRate if selling else ceili(float(base) / coinRate)

static func hasTable(key: StringName) -> bool:
	return key in _tables

## As condições que aparecem na loja [param key] da tabela, sem repetir.
static func conditionsOf(key: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if key not in _tables: return out
	for row: Dictionary in _tables[key].rows:
		if row.condition and row.condition not in out: out.append(row.condition)
	return out

## As condições que valem agora: os textos de [param values], entrando nos
## arrays e rodando as funções (sem await); os vazios ficam de fora.
static func activeConditions(values: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for v: Variant in values:
		if v is Callable: v = (v as Callable).call() if (v as Callable).is_valid() else ''
		if v is Array or v is PackedStringArray: out.append_array(activeConditions(Array(v)))
		elif v != null and str(v): out.append(str(v))
	return out

## Monta a loja pela [param key] da tabela: as linhas sem condição e as de uma
## das [param conditions] (ver activeConditions). Um item repetido fica no lugar
## da primeira linha dele, com a última que entrou. Devolve o erro ('' = ok).
func readTable(key: StringName, conditions: Array) -> String:
	if key not in _tables: return "a loja '%s' não está na tabela" % key
	_key = key
	_conditions = conditions
	_build()
	return ''

## Refaz a loja da tabela com as condições de agora, se alguma é uma função.
## Devolve se a lista mudou (o PlayerServer recusa o pedido e manda a nova).
func refresh() -> bool:
	if not _key or not _conditions.any(func(c: Variant) -> bool: return c is Callable): return false
	var before := [prices.duplicate(), sells.duplicate()]
	_build()
	return before != [prices, sells]

func _build() -> void:
	var table := _tables[_key]
	coin = table.coin if table.coin else money()
	rate = table.rate
	var active := activeConditions(_conditions)
	var lines := {}
	for row: Dictionary in table.rows:
		if not row.condition or row.condition in active: lines[row.item] = row
	prices.clear()
	sells.clear()
	for item: int in lines:
		if lines[item].price != null: prices[item] = lines[item].price
		if lines[item].sell != null: sells[item] = lines[item].sell

## O preço do item na lista do script: o negativo -N é N vezes o price do
## items.tsv (o -1 dos _shops.txt, como no npc_parse_shop).
static func priceOf(item: int, price: int) -> int:
	if price >= 0: return price
	var res := Registry.getItem(item)
	return res.price * -price if res else 0

## Quanto a loja paga por um [param item]: o sell da tabela ou, sem ele, o
## sellPrice do ItemRes (dividido pela taxa, na outra moeda). 0 = não compra: o
## item sem preço, o com a trava Lock.SELL (mesmo com sell), a própria moeda e as outras moedas
## sem sell (isCoin).
func sellPriceOf(item: int) -> int:
	var res := Registry.getItem(item)
	if not res or item == coin or res.isLocked(ItemRes.Lock.SELL): return 0
	if item in sells: return sells[item]
	if isCoin(item): return 0
	if coin == money(): return res.sellPrice()
	@warning_ignore("integer_division")
	return res.sellPrice() / rate if rate > 0 else 0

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
	var fail := _failOf(p.fitItems(amounts, take))
	if fail == Fail.OKAY: p.changeItems(take, amounts)
	return fail

## O npc_selllist do eAthena: [param p] vende [param amounts], tudo ou nada.
## O item equipado não se vende, e o resto da pilha dele sim (sellable). O
## dinheiro que passaria do máximo recusa a venda (lá, ele é cortado no MAX_ZENY).
func sell(p: PlayerItems, amounts: Dictionary[int, int]) -> Fail:
	if not _validAmounts(amounts): return Fail.REFUSED
	var total := 0
	for item in amounts:
		var price := sellPriceOf(item)
		if price <= 0 or sellable(p, item) < amounts[item]: return Fail.REFUSED
		total += price * amounts[item]
	var give := {coin: total}
	var fail := _failOf(p.fitItems(give, amounts))
	if fail == Fail.OKAY: p.changeItems(amounts, give)
	return fail

## A resposta da loja para o que o fitItems disse.
static func _failOf(reason: PlayerSession.PickupFail) -> Fail:
	match reason:
		PlayerSession.PickupFail.OKAY: return Fail.OKAY
		PlayerSession.PickupFail.TOO_HEAVY: return Fail.TOO_HEAVY
	return Fail.INV_FULL

## Quantos [param item] o jogador pode vender: a pilha, menos o equipado.
static func sellable(p: PlayerItems, item: int) -> int:
	return p.items.get(item, 0) - int(p.isEquipped(item))

## O pedido do cliente: pelo menos um item, todos existentes, e as quantidades
## positivas.
static func _validAmounts(amounts: Dictionary[int, int]) -> bool:
	if amounts.is_empty(): return false
	for item in amounts:
		if not Registry.getItem(item) or amounts[item] <= 0: return false
	return true

static func _cell(row: Dictionary, column: String) -> String:
	return str(row.get(column, '')).strip_edges()
