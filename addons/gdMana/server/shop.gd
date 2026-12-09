class_name Shop extends RefCounted
## Uma loja de NPC aberta para um jogador (o NPC shop do eAthena): vende os itens
## dela e compra os do jogador. Quem abre é o script, pelo ScriptRes.shop(); o
## jogador guarda a aberta (PlayerServer.shop) e compra e vende por ela. Ver
## docs/gdmana.md, "Lojas".

const Fail = PlayerSession.ShopFail

## O item que é o dinheiro (o Zeny do eAthena; no jogo, um item de tipo COIN,
## como o gold). 0 = não configurado: as lojas não abrem.
const SETTING_MONEY := 'gdmana/items/money'

## O NPC da loja (o nome do nó) e o nome mostrado.
var npcId: String
var npcName: String
## O que a loja vende: o preço de cada item, pelo id, na ordem do script.
var prices: Dictionary[int, int] = {}

## [param items] já conferidos pelo ScriptRes.shop ({id: preço}, ver priceOf).
@warning_ignore("shadowed_variable")
func _init(npcId: String, npcName: String, items: Dictionary) -> void:
	self.npcId = npcId
	self.npcName = npcName
	for item: int in items:
		prices[item] = priceOf(item, items[item])

static func money() -> int:
	return int(ProjectSettings.get_setting(SETTING_MONEY, 0))

## O preço do item na lista do script: o negativo -N é N vezes o price do
## items.tsv (o -1 dos _shops.txt, como no npc_parse_shop).
static func priceOf(item: int, price: int) -> int:
	if price >= 0: return price
	var res := Registry.getItem(item)
	return res.price * -price if res else 0

## Quanto a loja paga por um [param item] (o sellPrice do ItemRes). 0 = não
## compra: o item sem preço e a moeda.
static func sellPriceOf(item: int) -> int:
	var res := Registry.getItem(item)
	if not res or res.type == ItemRes.Type.COIN or item == money(): return 0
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
	var take := {money(): total} if total > 0 else {}
	if p.items.get(money(), 0) < total: return Fail.NO_MONEY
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
	var give := {money(): total}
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
