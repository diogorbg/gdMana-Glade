class_name PlayerItems extends PlayerStatus
## O inventário e o equipamento do jogador. Uma camada do PlayerServer (ver
## PlayerBase).

# --- Inventário (trazido de npc.txt) --------------------------------------

## Quantos `item` o jogador tem (countitem do eAthena).
func countItem(item: int) -> int:
	if not _validItem(item, 'countItem'): return 0
	var amount: int = items.get(item, 0)
	debugVar('%s -> %d' % [_itemKey(item), amount])
	return amount

## Se o jogador tem pelo menos `amount` (> 0) de `item`. Atalho nosso para
## countitem(x) >= amount.
func hasItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'hasItem'): return false
	if amount <= 0:
		_error('hasItem: a quantidade deve ser positiva (%s >= %d).' % [_itemKey(item), amount])
		return false
	var has: int = items.get(item, 0)
	debugVar('%s >= %d ... %s' % [_itemKey(item), amount, 'sim' if has >= amount else 'não (tem %d)' % has])
	return has >= amount

## Dá `amount` (> 0) de `item` ao jogador (getitem do eAthena). Como lá, o que
## não cabe (fitItems) cai no chão em volta dele (_dropGiven), e não se perde:
## para avisar antes de dar, confira com checkItems({}, {item: amount}).
## Devolve false só com item inexistente ou quantidade <= 0.
func addItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'addItem'): return false
	if amount <= 0:
		_error('addItem: a quantidade deve ser positiva (%s += %d).' % [_itemKey(item), amount])
		return false
	_giveItem(item, amount)
	return true

## Tira `amount` (> 0) de `item` do jogador (delitem do eAthena). Se ele não tem
## o bastante, não tira nada e devolve false: confira antes com countItem.
func delItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'delItem'): return false
	if amount <= 0:
		_error('delItem: a quantidade deve ser positiva (%s -= %d).' % [_itemKey(item), amount])
		return false
	var has: int = items.get(item, 0)
	if has < amount:
		_error('delItem: itens insuficientes (%s: tem %d, -= %d).' % [_itemKey(item), has, amount])
		return false
	_changeItem(item, -amount)
	return true

## Tira todos os `item` do jogador. Devolve quantos foram tirados. Atalho
## nosso: no eAthena são dois comandos, delitem(x, countitem(x)).
func delItemAll(item: int) -> int:
	if not _validItem(item, 'delItemAll'): return 0
	var has: int = items.get(item, 0)
	if has > 0: _changeItem(item, -has)
	else: debugVar('%s -> 0' % _itemKey(item))
	return has

## Confere se a troca de changeItems(take, give) pode ser feita: se o jogador
## tem os itens de `take` e se os de `give` cabem depois (fitItems). Não muda
## nada. Recebe os mesmos argumentos de changeItems.
## Formato inválido (item inexistente, quantidade não inteira ou <= 0) é erro.
func checkItems(take: Dictionary, give := {}) -> bool:
	return _checkItems(take, give, 'checkItems')

func _checkItems(take: Dictionary, give: Dictionary, caller: String) -> bool:
	return _hasItems(take, give, caller) and fitItems(give, take) == PlayerSession.PickupFail.OKAY

## Os itens são válidos e o jogador tem os de `take`.
func _hasItems(take: Dictionary, give: Dictionary, caller: String) -> bool:
	if not _validAmounts(take, caller, 'take') or not _validAmounts(give, caller, 'give'):
		return false
	var ok := true
	for item in take:
		var amount: int = take[item]
		var has: int = items.get(item, 0)
		debugVar('%s -= %d ... %s' % [_itemKey(item), amount, 'ok' if has >= amount else 'falha (tem %d)' % has])
		if has < amount: ok = false
	return ok

# --- Os números do item que mudam com o jogador ----------------------------
# Como as item options do Hercules na dica do ManaVerse, mas do jogador e não
# de cada item: docs/gdmana.md, "Números do item na dica".

## Os números de cada item que o jogador tem, pelo id: {nome: valor}. Não são
## salvos: saem do setupItemFields, no refreshItemFields.
var itemFields: Dictionary[int, Dictionary] = {}

static var _itemFieldsOf := Callable()

## O jogo: [param fieldsOf](player, item) devolve os números do item que mudam
## com o jogador ({nome: int}, {} = nenhum), e o cliente os mostra na dica.
## Sem ele (ou com Callable()), nenhum.
##   PlayerServer.setupItemFields(func(p, item): return {level = 5} if item == Item.ovo else {})
static func setupItemFields(fieldsOf: Callable) -> void:
	_itemFieldsOf = fieldsOf

## Pede de novo os números do [param item] (0 = todos os do inventário) e avisa
## (itemFieldsChanged) os que mudaram. O item que chega ou sai já passa por aqui; o
## jogo chama quando muda o que os números dizem.
func refreshItemFields(item := 0) -> void:
	for id: int in [item] if item else items.keys():
		var fields: Dictionary = {}
		if items.has(id) and _itemFieldsOf.is_valid(): fields = _itemFieldsOf.call(self, id)
		if fields == itemFields.get(id, {}): continue
		if fields: itemFields[id] = fields
		else: itemFields.erase(id)
		itemFieldsChanged.emit(id, fields)

# --- Limite do inventário -------------------------------------------------
# Como o pc_checkadditem do eAthena, com o maxStack por item (o Stack do
# Hercules). O inventário tem inventorySlots() espaços: cada item empilhável
# ocupa um, cada equipamento, um por unidade, e a moeda (ItemRes.Type.COIN) e o
# item de quest (QUEST), nenhum. O peso (weight) vai até o maxWeight do PlayerStatus.

## Quantos espaços o inventário tem (o MAX_INVENTORY do TMW).
const SETTING_SLOTS := 'gdmana/items/inventory_slots'
const DEFAULT_SLOTS := 100

static func inventorySlots() -> int:
	return int(ProjectSettings.get_setting(SETTING_SLOTS, DEFAULT_SLOTS))

## Quantos espaços do inventário estão ocupados.
func usedSlots() -> int:
	var n := 0
	for item in items:
		var res := Registry.getItem(item)
		if res: n += res.slotsFor(items[item])
	return n

## O peso de tudo no inventário (o sd->weight do eAthena), com o equipado.
func weight() -> int:
	var total := 0
	for item in items:
		var res := Registry.getItem(item)
		if res: total += res.weight * items[item]
	return total

## Com metade do peso máximo, a vida e a mana não voltam sozinhas (o
## natural_heal_weight_rate do battle_athena.conf do TMW-BR, em %).
const NATURAL_HEAL_WEIGHT_RATE := 50

## O jogador carrega peso demais para se recuperar (ver _naturalHeal).
func isOverweight() -> bool:
	return weight() * 100 >= maxWeight * NATURAL_HEAL_WEIGHT_RATE

func statList() -> Dictionary[int, int]:
	var out := super()
	out[Stat.WEIGHT] = weight()
	out[Stat.USED_SLOTS] = usedSlots()
	out[Stat.MAX_SLOTS] = inventorySlots()
	return out

## Se os itens de [param give] ({Item.x: quantidade}, já conferidos) cabem
## depois de tirar os de [param take]: OKAY, TOO_HEAVY (passaria do maxWeight),
## STACK_FULL (passaria do maxStack do item) ou INV_FULL (faltam espaços). O
## inventário que já passou do limite (a configuração mudou, a força baixou) só
## não pode crescer.
func fitItems(give: Dictionary, take := {}) -> PlayerSession.PickupFail:
	var delta := 0
	for item in give: delta += Registry.getItem(item).weight * give[item]
	for item in take: delta -= Registry.getItem(item).weight * take[item]
	if delta > 0 and weight() + delta > maxWeight:
		debugVar('pesado demais: %d de %d' % [weight() + delta, maxWeight])
		return PlayerSession.PickupFail.TOO_HEAVY
	var before := usedSlots()
	var after := before
	for item in take:
		var has: int = items.get(item, 0)
		var res := Registry.getItem(item)
		after += res.slotsFor(maxi(has - take[item], 0)) - res.slotsFor(has)
	for item in give:
		var has: int = maxi(items.get(item, 0) - take.get(item, 0), 0)
		var res := Registry.getItem(item)
		var total: int = has + give[item]
		if total > res.maxStack():
			debugVar('%s += %d: passa do máximo (%d)' % [_itemKey(item), give[item], res.maxStack()])
			return PlayerSession.PickupFail.STACK_FULL
		after += res.slotsFor(total) - res.slotsFor(has)
	if after > inventorySlots() and after > before:
		debugVar('inventário cheio: %d de %d espaços' % [after, inventorySlots()])
		return PlayerSession.PickupFail.INV_FULL
	return PlayerSession.PickupFail.OKAY

## Troca: tira os itens de `take` e dá os de `give` ({Item.x: quantidade},
## sempre positiva), ou não faz nada se o jogador não tem os de `take`. Como no
## addItem, o item de `give` que não cabe cai no chão: para avisar antes,
## confira a troca com checkItems.
## Como em addItem/delItem, o sentido vem do parâmetro e não do sinal: uma
## quantidade negativa numa variável não inverte a troca, é erro.
##   changeItems({Item.gold: 50}, {Item.croconut: 1})
func changeItems(take: Dictionary, give := {}) -> bool:
	if not _hasItems(take, give, 'changeItems'): return false
	for item in take: _changeItem(item, -take[item])
	for item in give: _giveItem(item, give[item])
	return true

## Dá o item (já conferido): no inventário, se cabe; senão, no chão. Sem chão
## (fora de um mapa, sem tile livre), entra mesmo assim, passando do limite. O de
## quest também: no chão, outro o pegaria.
func _giveItem(item: int, amount: int) -> void:
	var fail := fitItems({item: amount})
	if fail != PlayerSession.PickupFail.OKAY and Registry.getItem(item).type != ItemRes.Type.QUEST \
			and _dropGiven(item, amount, fail): return
	_changeItem(item, amount)

## O item dado que não coube vai para o chão: o PlayerLife (que sabe onde o
## jogador está) sobrescreve. Devolve se caiu.
func _dropGiven(_item: int, _amount: int, _reason: PlayerSession.PickupFail) -> bool:
	return false

## Itens existem e quantidades são inteiras e positivas.
func _validAmounts(amounts: Dictionary, caller: String, param: String) -> bool:
	for item in amounts:
		if not _validItem(item, caller): return false
		var amount: Variant = amounts[item]
		if amount is not int or amount <= 0:
			_error('%s: quantidade de %s em %s deve ser um inteiro positivo (veio %s).' % [caller, _itemKey(item), param, amount])
			return false
	return true

func _changeItem(item: int, delta: int) -> void:
	var before: int = items.get(item, 0)
	var after := before + delta
	if after > 0: items[item] = after
	else:
		items.erase(item)
		# como o pc_delitem: o último item sai do corpo antes de sair do inventário
		if isEquipped(item): _unequip(item)
	debugVar('%s %s= %d -> %d' % [_itemKey(item), '+' if delta > 0 else '-', absi(delta), after])
	itemChanged.emit(item, before, after)
	if (before > 0) != (after > 0): refreshItemFields(item)
	var res := Registry.getItem(item)
	if not res: return
	if res.weight: statusChanged.emit(Stat.WEIGHT, weight())
	if res.slotsFor(before) != res.slotsFor(after): statusChanged.emit(Stat.USED_SLOTS, usedSlots())

## O jogador pode usar `item` agora? Não ter o item ou estar conversando não
## é erro do script (o cliente pode pedir qualquer coisa a qualquer hora).
func _canUseItem(item: int) -> bool:
	if not _validItem(item, 'useItem'): return false
	if not ItemUse.canUse(item):
		_error('useItem: %s não se usa (não tem script no ItemUse.setup nem ItemRes.useScript).' % _itemKey(item))
		return false
	if items.get(item, 0) <= 0:
		debugVar('%s não tem %s: uso ignorado.' % [playerName, _itemKey(item)])
		return false
	if isDead():
		debugVar('%s está morto: uso de %s ignorado.' % [playerName, _itemKey(item)])
		return false
	if currentNpc:
		debugVar("%s está conversando com '%s': uso de %s ignorado." % [playerName, currentNpc.name, _itemKey(item)])
		return false
	return true

## Listagem de depuração (como db.listItems e map.listNpcs).
func listItems() -> void:
	print('=== Itens de %s ===' % playerName)
	if items.is_empty(): print('(nenhum)')
	for id in items:
		var item := Registry.getItem(id)
		print_rich('[color=#a1ffe0][%d.%s][/color] x%d: %s%s' % [id, Registry.itemName(id),
			items[id], tr(item.name) if item else '?', ' (equipado)' if isEquipped(id) else ''])

# --- Equipamento ----------------------------------------------------------
# Como no eAthena, o pedido do cliente (equipar, tirar) é ignorado durante a
# conversa e com o jogador morto (o clif_parse_EquipItem). O NPC tira o
# equipamento pelo nude(), que não confere nada.

## pc_equipitem do eAthena: equipa `item`, que o jogador precisa ter, nas
## posições do ItemRes.loc dele. O que estava nelas sai antes (a arma de duas
## mãos tira o escudo, e o escudo tira a arma de duas mãos). Devolve se o item
## ficou equipado (já estar equipado conta). Não equipa, sem erro: sem o item,
## com o gênero do item diferente do jogador, abaixo do nível mínimo dele
## (ItemRes.lvl, como o pc_isequip), conversando ou morto. O item que não se
## equipa (loc 0) é erro. Depois, recalcula o status (calcStatus).
## Ainda não roda o equipScript.
func equip(item: int) -> bool:
	if not _validItem(item, 'equip'): return false
	var res := Registry.getItem(item)
	if not res.loc:
		_error('equip: %s não se equipa (loc 0).' % _itemKey(item))
		return false
	if not _canChangeEquip(item, 'equip'): return false
	if items.get(item, 0) <= 0:
		debugVar('%s não tem %s: equip ignorado.' % [playerName, _itemKey(item)])
		return false
	# 2 = os dois (os outros são os valores de Sex)
	if res.gender != 2 and res.gender != sex:
		debugVar('%s não é para %s (gênero %d): equip ignorado.' % [_itemKey(item), playerName, res.gender])
		return false
	if res.lvl > 0 and baseLevel < res.lvl:
		debugVar('%s pede o nível %d (%s tem %d): equip ignorado.' % [_itemKey(item), res.lvl, playerName, baseLevel])
		return false
	if isEquipped(item):
		debugVar('%s já está equipado.' % _itemKey(item))
		return true
	for bit in _locBits(res.loc):
		if bit in equipment: _unequip(equipment[bit])
	for bit in _locBits(res.loc):
		equipment[bit] = item
	debugVar('%s equipou %s (loc %d)' % [playerName, _itemKey(item), res.loc])
	calcStatus()
	equipChanged.emit(item, res.loc, true)
	return true

## pc_unequipitem do eAthena (pelo item, e não pela posição no inventário):
## tira `item` do corpo, que continua no inventário. Devolve false se não
## tirou: não estava equipado, ou o jogador está conversando ou morto.
func unequip(item: int) -> bool:
	if not _validItem(item, 'unequip'): return false
	if not isEquipped(item):
		debugVar('%s não está equipado: unequip ignorado.' % _itemKey(item))
		return false
	if not _canChangeEquip(item, 'unequip'): return false
	_unequip(item)
	return true

## nude do eAthena: tira todo o equipamento. Para o NPC: não confere a
## conversa nem a vida.
func nude() -> void:
	for item in _equippedItems():
		_unequip(item)

## getequipid do eAthena: o item equipado na posição `loc` (um valor de
## ItemRes.Loc), ou 0 se ela está vazia (o eAthena devolve -1). O equip_hand1
## de lá é Loc.WEAPON, e o equip_hand2, Loc.SHIELD.
##   if player.getEquipId(Loc.WEAPON) == Item.setzer: ...
func getEquipId(loc: int) -> int:
	if loc not in ItemRes.Loc.values():
		_error('getEquipId: %d não é uma posição de ItemRes.Loc.' % loc)
		return 0
	var item: int = equipment.get(loc, 0)
	debugVar('equip %s -> %s' % [ItemRes.Loc.find_key(loc), _itemKey(item) if item else 'nada'])
	return item

func _unequip(item: int) -> void:
	var pos := 0
	for bit in equipment.keys():
		if equipment[bit] == item:
			pos |= bit
			equipment.erase(bit)
	debugVar('%s tirou %s (loc %d)' % [playerName, _itemKey(item), pos])
	calcStatus()
	equipChanged.emit(item, pos, false)

## O pedido de equipar ou tirar pode ser atendido agora? Não é erro do script.
func _canChangeEquip(item: int, caller: String) -> bool:
	if currentNpc:
		debugVar("%s está conversando com '%s': %s de %s ignorado." % [playerName, currentNpc.name, caller, _itemKey(item)])
		return false
	if isDead():
		debugVar('%s está morto: %s de %s ignorado.' % [playerName, caller, _itemKey(item)])
		return false
	return true

## Os bits de ItemRes.Loc ligados em `loc`.
static func _locBits(loc: int) -> Array[int]:
	var out: Array[int] = []
	for bit: int in ItemRes.Loc.values():
		if loc & bit: out.append(bit)
	return out
