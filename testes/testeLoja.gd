extends Node

## A loja de NPC: o Nestor do 007 aberto pela LocalSession, comprar (sem
## dinheiro, com, o que ele não vende, sem espaço), vender (o que tem, o que não
## tem, o equipado e o resto da pilha dele, a moeda) e o fechar (pedido, longe, warp, morte, NPC
## desligado). E as três lojas do 007-4: cada uma abre e vende, e cada item à
## venda tem o que o cliente mostra (o items.xml, o ícone e o sprite). Termina com "N verificação(ões) ok" ou as falhas, e sai sozinha.
## Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeLoja.tscn

const I := Enums.Item
const Fail := PlayerSession.ShopFail
## Perto do Nestor (70, 36).
const BALCAO := Vector2i(70, 38)

var map: Map
var p1: PlayerServer
var sessao: LocalSession
var falhas := PackedStringArray()
var verificacoes := 0
var respostas: Array[Fail] = []
var fechou := 0

func _ready() -> void:
	TmwClient.setupContent()
	map = load('res://server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn').instantiate()
	map.name = '007'
	p1 = PlayerServer.new()
	p1.name = 'p1'
	p1.playerName = 'p1'
	p1.cell = BALCAO
	map.add_child(p1)
	add_child(map)
	await get_tree().process_frame
	sessao = LocalSession.new(p1)
	sessao.shopDone.connect(func(_vendendo: bool, fail: Fail) -> void: respostas.append(fail))
	sessao.shopClosed.connect(func() -> void: fechou += 1)
	sessao.enter(WorldChannel.new(), ConsoleChannel.new(), '')
	await _abrir()
	_comprar()
	_vender()
	await _fechar()
	var originais := TsvTable.rowsOf('res://server-data/db/shops.tsv')
	_tabela(originais)
	_numerosDoCliente()
	await _vilaPescadores()
	Shop.clear()
	Shop.addTable(originais)
	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)

## A última resposta do shopDone.
func ultima() -> Fail:
	return respostas.back() if respostas else -1 as Fail

func _conversar() -> void:
	sessao.talk('nestor')
	await get_tree().process_frame

func _abrir() -> void:
	print('--- abrir')
	checa(p1.cell == BALCAO, 'o p1 está no balcão %s' % p1.cell)
	checa(not sessao.isShopOpen(), 'a loja começa fechada')
	sessao.buyItems({I.bebidaCactus: 1})
	checa(ultima() == Fail.REFUSED, 'comprar sem loja é recusado')
	p1.addItem(I.maca, 2)
	await _conversar()
	checa(sessao.isShopOpen() and sessao.shopNpc == 'nestor' and sessao.shopName == 'Nestor', 'falar com o Nestor abre a loja dele')
	checa(not sessao.isTalking(), 'e a conversa acaba')
	for item: int in sessao.shopBuy:
		_confereCliente(item)
	checa(sessao.shopMoney == I.gold, 'a moeda é o gold (gdmana/items/money)')
	checa(sessao.shopBuy.size() == 13 and sessao.shopBuy[I.bebidaCactus] == 50, 'vende 13 itens, a Bebida de Cactus por 50')
	checa(sessao.shopBuy[I.elixirSabedoria] == 3000 and sessao.shopBuy[I.botasAlgodao] == 2000,
		'o preço -1 é o do items.tsv (Elixir 3000, Botas 2000)')
	checa(sessao.shopBuy.keys()[0] == I.bebidaCactus and sessao.shopBuy.keys()[-1] == I.elixirSabedoria, 'na ordem do script')
	checa(sessao.shopSell.get(I.maca) == 5, 'paga 5 pela maçã do jogador (metade do price)')
	checa(sessao.shopSell.get(I.adaga) == 500, 'e 500 pela adaga que ele vende (o sell)')
	checa(I.gold not in sessao.shopSell, 'a moeda não se vende')

func _comprar() -> void:
	print('--- comprar')
	sessao.buyItems({I.bebidaCactus: 3})
	checa(ultima() == Fail.NO_MONEY and not p1.items.has(I.bebidaCactus), 'sem dinheiro: NO_MONEY, e nada muda')
	p1.addItem(I.gold, 10000)
	sessao.buyItems({I.bebidaCactus: 3, I.elixirSabedoria: 1})
	checa(ultima() == Fail.OKAY, 'com dinheiro: OKAY')
	checa(sessao.items.get(I.bebidaCactus) == 3 and sessao.items.get(I.elixirSabedoria) == 1, 'os itens chegam à sessão')
	checa(sessao.shopMoneyAmount() == 10000 - 150 - 3000, 'e o dinheiro sai: %d' % sessao.shopMoneyAmount())
	sessao.buyItems({I.maca: 1})
	checa(ultima() == Fail.REFUSED, 'o que ele não vende é recusado')
	sessao.buyItems({I.bebidaCactus: 0})
	checa(ultima() == Fail.REFUSED, 'quantidade 0 é recusada')
	sessao.buyItems({})
	checa(ultima() == Fail.REFUSED, 'pedido vazio é recusado')
	sessao.buyItems({I.bebidaCactus: 1, I.camisaCouro: 1})
	checa(ultima() == Fail.NO_MONEY and sessao.items.get(I.bebidaCactus) == 3, 'tudo ou nada: sem dinheiro para a camisa, a bebida também não vem')
	var antes := sessao.shopMoneyAmount()
	ProjectSettings.set_setting(PlayerItems.SETTING_SLOTS, p1.usedSlots())
	sessao.buyItems({I.adaga: 1})
	checa(ultima() == Fail.INV_FULL and sessao.shopMoneyAmount() == antes, 'sem espaço: INV_FULL, e o dinheiro fica')
	var maximo := p1.maxWeight
	p1.maxWeight = p1.weight()
	sessao.buyItems({I.bebidaCactus: 1})
	checa(ultima() == Fail.TOO_HEAVY and sessao.shopMoneyAmount() == antes, 'pesado demais: TOO_HEAVY, e o dinheiro fica')
	p1.maxWeight = maximo
	sessao.buyItems({I.bebidaCactus: 1})
	checa(ultima() == Fail.OKAY, 'mas o que empilha entra')
	ProjectSettings.set_setting(PlayerItems.SETTING_SLOTS, PlayerItems.DEFAULT_SLOTS)

func _vender() -> void:
	print('--- vender')
	var antes := sessao.shopMoneyAmount()
	sessao.sellItems({I.bebidaCactus: 2})
	checa(ultima() == Fail.OKAY and sessao.items.get(I.bebidaCactus) == 2, 'vende 2 bebidas')
	checa(sessao.shopMoneyAmount() == antes + 50, 'por 25 cada')
	sessao.sellItems({I.bebidaCactus: 5})
	checa(ultima() == Fail.REFUSED and sessao.items.get(I.bebidaCactus) == 2, 'mais do que tem é recusado')
	sessao.sellItems({I.gold: 10})
	checa(ultima() == Fail.REFUSED, 'a moeda não se vende')
	sessao.sellItems({I.croconut: 1})
	checa(ultima() == Fail.REFUSED, 'o que não tem não se vende')
	p1.addItem(I.adaga)
	p1.equip(I.adaga)
	antes = sessao.shopMoneyAmount()
	sessao.sellItems({I.adaga: 1})
	checa(ultima() == Fail.REFUSED and sessao.isEquipped(I.adaga) and sessao.shopMoneyAmount() == antes,
		'a adaga equipada não se vende')
	p1.addItem(I.adaga, 2)
	sessao.sellItems({I.adaga: 3})
	checa(ultima() == Fail.REFUSED and sessao.items.get(I.adaga) == 3, 'com 3 adagas, uma equipada, vender as 3 é recusado')
	sessao.sellItems({I.adaga: 2})
	checa(ultima() == Fail.OKAY and sessao.items.get(I.adaga) == 1 and sessao.isEquipped(I.adaga),
		'e as 2 de fora se vendem, e a equipada fica no corpo')
	checa(sessao.shopMoneyAmount() == antes + 1000, 'por 500 cada')
	antes = sessao.shopMoneyAmount()
	p1.unequip(I.adaga)
	sessao.sellItems({I.adaga: 1})
	checa(ultima() == Fail.OKAY and not sessao.items.has(I.adaga), 'tirada do corpo, ela se vende')
	sessao.sellItems({I.maca: 2, I.elixirSabedoria: 1})
	checa(ultima() == Fail.OKAY and sessao.shopMoneyAmount() == antes + 500 + 10 + 1500, 'vende vários de uma vez')
	p1.addItem(I.moedasCassino)
	sessao.sellItems({I.moedasCassino: 1})
	checa(ultima() == Fail.REFUSED, 'as moedas de cassino (moeda) não se vendem sem o sell na tabela')
	var bebida := Registry.getItem(I.bebidaCactus)
	bebida.locks = ItemRes.Lock.SELL
	checa(p1.shop.sellPriceOf(I.bebidaCactus) == 0, 'o item com a trava SELL (locks) não se vende')
	bebida.locks = 0

func _fechar() -> void:
	print('--- fechar')
	sessao.closeShop()
	checa(not sessao.isShopOpen() and fechou == 1, 'o closeShop fecha')
	await _conversar()
	p1.moveTo(BALCAO + Vector2i(0, 1))
	checa(sessao.isShopOpen(), 'andar perto não fecha')
	p1.cell = BALCAO + Vector2i(0, Map.AREA_SIZE + 2)
	p1.moveTo(p1.cell + Vector2i.DOWN)
	checa(not sessao.isShopOpen(), 'longe do NPC, fecha')
	sessao.sellItems({I.bebidaCactus: 1})
	checa(ultima() == Fail.REFUSED, 'e vender é recusado')
	p1.warp('007', BALCAO.x, BALCAO.y)
	await _conversar()
	checa(sessao.isShopOpen(), 'reabre')
	p1.warp('007', BALCAO.x, BALCAO.y)
	checa(not sessao.isShopOpen(), 'o warp fecha')
	await _conversar()
	map.disableNpc('nestor')
	sessao.buyItems({I.bebidaCactus: 1})
	checa(ultima() == Fail.REFUSED and not sessao.isShopOpen(), 'com o NPC desligado, recusa e fecha')
	map.enableNpc('nestor')
	await _conversar()
	p1.takeDamage(p1.hp)
	checa(not sessao.isShopOpen(), 'a morte fecha')

## As lojas do 007-4: [npcId, quantos itens, um item e o preço dele].
const LOJAS_0074 := [
	['lady', 16, I.vestidoBranco, 200000],
	['mina', 7, I.cerveja, 175],
	['ravino', 8, I.rockKnife, 3000000],
]

func _vilaPescadores() -> void:
	print('--- as lojas do 007-4')
	var vila: Map = load('res://server-data/npcsTmwBr/007-4_VilaPescadores/vilaPescadores.tscn').instantiate()
	vila.name = '007-4'
	add_child(vila)
	var p2 := PlayerServer.new()
	p2.name = 'p2'
	p2.playerName = 'p2'
	vila.add_child(p2)
	await get_tree().process_frame
	p2.addItem(I.gold, 10000000)
	for loja: Array in LOJAS_0074:
		var npcId: String = loja[0]
		p2.cell = (vila.get_node(npcId) as ScriptNode).cell() + Vector2i(0, 2)
		await p2.talkNpc(npcId)
		checa(p2.shop != null and p2.shop.prices.size() == loja[1], "'%s' abre a loja, com %d itens" % [npcId, loja[1]])
		if not p2.shop: continue
		checa(p2.shop.prices.get(loja[2]) == loja[3], '%s por %d' % [Registry.itemName(loja[2]), loja[3]])
		var antes: int = p2.items[I.gold]
		checa(p2.buyItems({loja[2]: 1}) == Fail.OKAY and p2.items[I.gold] == antes - loja[3], 'e o vende')
		for item: int in p2.shop.prices:
			_confereCliente(item)
	_condicoesNaVenda(vila, p2)
	vila.queue_free()

## A condição que é uma função roda de novo a cada pedido: a loja 'teste' aberta
## pela Lady, com a linha vip.
func _condicoesNaVenda(vila: Map, p2: PlayerServer) -> void:
	print('--- condições na venda')
	p2.cell = (vila.get_node('lady') as ScriptNode).cell() + Vector2i(0, 2)
	_vip = false
	var s := Shop.new('lady', 'Lady')
	s.readTable(&'teste', [_condicoes])
	p2.openShop(s)
	var aberturas := [0]
	p2.shopOpened.connect(func(_s: Shop) -> void: aberturas[0] += 1)
	checa(I.croconut not in p2.shop.prices, 'sem o vip, o croconut não está à venda')
	_vip = true
	checa(p2.buyItems({I.croconut: 1}) == Fail.REFUSED and aberturas[0] == 1 and p2.shop.prices.get(I.croconut) == 5,
		'o vip veio com a loja aberta: o pedido é recusado e a loja nova vai ao cliente')
	checa(p2.buyItems({I.croconut: 1}) == Fail.OKAY and aberturas[0] == 1, 'e o pedido seguinte passa')
	_vip = false
	checa(p2.sellItems({I.croconut: 1}) == Fail.REFUSED and I.croconut not in p2.shop.prices, 'a venda também confere')

## Linhas de teste somadas às tabelas: as condições, o sell, a outra moeda.
const LINHAS_TESTE: Array[Dictionary] = [
	{'shop': 'teste', 'item': 'adaga', 'price': '100'},
	{'shop': 'teste', 'item': 'maca', 'price': '-1', 'sell': '-3'},
	{'shop': 'teste', 'item': 'bebidaCactus', 'sell': '0'},
	{'shop': 'teste', 'item': 'adaga', 'price': '80', 'condition': 'desconto'},
	{'shop': 'teste', 'item': 'croconut', 'price': '5', 'condition': 'vip'},
	{'shop': 'teste', 'item': 'adaga', 'sell': '900', 'condition': 'fimDeEstoque'},
]
## Uma loja em maçãs, com a taxa 2 (uma maçã vale 2 de gold).
const LINHAS_REGIONAL: Array[Dictionary] = [
	{'shop': 'regional', 'item': 'elixirSabedoria', 'price': '-1'},
	{'shop': 'regional', 'item': 'bebidaCactus', 'sell': '20'},
	{'shop': 'regional', 'item': 'croconut', 'price': '7'},
]
## Uma loja em maçãs, sem taxa.
const LINHAS_FICHAS: Array[Dictionary] = [{'shop': 'fichas', 'item': 'adaga', 'price': '3'}]
## Uma loja de gold que troca maçãs (a moeda da regional) só com o sell.
const LINHAS_CAMBIO: Array[Dictionary] = [{'shop': 'cambio', 'item': 'maca', 'sell': '2'}]

var _vip := false

func _condicoes() -> String:
	return 'vip' if _vip else ''

## Deixa as tabelas de teste para o _condicoesNaVenda; o _ready volta às originais.
func _tabela(originais: Array[Dictionary]) -> void:
	print('--- as tabelas (shops.tsv)')
	Shop.clear()
	Shop.addTable(originais)
	Shop.addTable(LINHAS_TESTE)
	Shop.addTable(LINHAS_REGIONAL, I.maca, 2)
	Shop.addTable(LINHAS_FICHAS, I.maca)
	Shop.addTable(LINHAS_CAMBIO)
	ErrosEsperados.inicio()
	Shop.addTable([{'shop': 'teste', 'item': 'adaga', 'price': '1'}])
	Shop.addTable([{'shop': 'semTaxa', 'item': 'adaga', 'price': '-1'}], I.maca)
	Shop.addTable([{'shop': 'semTaxa', 'item': 'naoExiste'}, {'shop': 'semTaxa', 'item': 'adaga', 'sell': 'x'}])
	checa(ErrosEsperados.fim(['já está em outra tabela', 'moeda sem taxa', 'naoExiste', "'x' não é inteiro"]) and not Shop.hasTable(&'semTaxa'),
		'a key repetida, o -N sem taxa, o item que não existe e o número inválido ficam de fora')

	var s := Shop.new('x', 'X')
	checa(s.readTable(&'teste', []) == '' and s.prices == {I.adaga: 100, I.maca: 10} and s.coin == I.gold,
		'sem condição: só as linhas sem condição, em gold; o price vazio não vende')
	checa(s.sellPriceOf(I.maca) == 15 and s.sellPriceOf(I.bebidaCactus) == 0 and s.sellPriceOf(I.adaga) == 500,
		'o sell -3 paga o triplo, o 0 não compra, e o vazio é a regra geral')
	Registry.getItem(I.maca).locks = ItemRes.Lock.SELL | ItemRes.Lock.DROP
	checa(s.sellPriceOf(I.maca) == 0, 'a trava SELL vale mais que o sell da tabela')
	Registry.getItem(I.maca).locks = 0
	checa(Shop.isCoin(I.maca) and Shop.isCoin(I.gold) and not Shop.isCoin(I.adaga), 'a moeda de uma tabela é moeda em todas')
	var cambio := Shop.new('x', 'X')
	cambio.readTable(&'cambio', [])
	checa(cambio.sellPriceOf(I.maca) == 2 and Shop.new('x', 'X').sellPriceOf(I.maca) == 0,
		'a loja de gold troca maçãs só com o sell na tabela; sem ele, não compra')
	s.readTable(&'teste', ['desconto', 'vip'])
	checa(s.prices == {I.adaga: 80, I.maca: 10, I.croconut: 5} and s.prices.keys()[0] == I.adaga,
		'com condições: entram as linhas delas, e a adaga fica no lugar com o preço da última')
	s.readTable(&'teste', ['fimDeEstoque'])
	checa(I.adaga not in s.prices and s.sellPriceOf(I.adaga) == 900, 'a última linha vale inteira: a adaga sai da venda e é comprada por 900')
	checa(Shop.conditionsOf(&'teste') == PackedStringArray(['desconto', 'vip', 'fimDeEstoque']), 'as condições da loja, sem repetir')
	checa(Shop.activeConditions(['a', ['b', ''], &'c', func() -> Array: return ['d'], null]) == PackedStringArray(['a', 'b', 'c', 'd']),
		'as condições do shop(): textos, arrays e funções')
	checa(Shop.new('x', 'X').readTable(&'naoExiste', []) != '', 'a loja que não está na tabela é erro')

	s.readTable(&'teste', [_condicoes])
	_vip = false
	checa(not s.refresh(), 'refresh sem mudança: nada')
	_vip = true
	checa(s.refresh() and s.prices.get(I.croconut) == 5 and not s.refresh(), 'a função mudou: o refresh refaz a lista')

	s = Shop.new('x', 'X')
	s.readTable(&'regional', [])
	checa(s.coin == I.maca and s.prices == {I.elixirSabedoria: 1500, I.croconut: 7},
		'a loja em maçãs: o -1 é o price convertido pela taxa (3000 / 2)')
	checa(s.sellPriceOf(I.bebidaCactus) == 20 and s.sellPriceOf(I.adaga) == 250 and s.sellPriceOf(I.maca) == 0 and s.sellPriceOf(I.gold) == 0,
		'paga o sell da tabela, os outros pela taxa (500 / 2), e não compra a moeda dela nem o gold')
	p1.addItem(I.maca, 2000)
	var macas: int = p1.items[I.maca]
	checa(s.buy(p1, {I.elixirSabedoria: 1}) == Fail.OKAY and p1.items[I.maca] == macas - 1500, 'o elixir sai por 1500 maçãs')
	p1.addItem(I.adaga)
	checa(s.sell(p1, {I.adaga: 1}) == Fail.OKAY and p1.items[I.maca] == macas - 1500 + 250, 'e a adaga se vende por 250')

	s = Shop.new('x', 'X')
	s.readTable(&'fichas', [])
	checa(s.coin == I.maca and s.sellList(p1).is_empty(), 'a loja de maçãs sem taxa não compra nada')
	macas = p1.items[I.maca]
	var adagas: int = p1.items.get(I.adaga, 0)
	checa(s.buy(p1, {I.adaga: 2}) == Fail.OKAY and p1.items[I.maca] == macas - 6 and p1.items[I.adaga] == adagas + 2,
		'e a adaga custa 3 maçãs')
	checa(s.sell(p1, {I.adaga: 1}) == Fail.REFUSED, 'vender a ela é recusado')

## Os números da dica (os atributos do items.xml) são os do items.tsv.
func _numerosDoCliente() -> void:
	print('--- os números do items.xml')
	var cura := RegEx.create_from_string('itemHeal\\((-?\\d+), *(-?\\d+)\\)')
	var xml := {}
	for node in TmxMap.readXml(TmwData.path(TmwItems.ITEMS_XML)).children:
		if node.name == 'item': xml[node.attrInt('id')] = node
	var erros := PackedStringArray()
	for id: int in Registry.items.values():
		var res := Registry.getItem(id)
		if not res: continue
		if id not in xml:
			erros.append('%s não está no items.xml' % res.key)
			continue
		var curas := cura.search(res.useScript)
		var certos := {
			'weight': res.weight, 'attack': res.atk, 'defense': res.def, 'mattack': res.mbonus,
			'level': res.lvl if res.lvl > 1 else 0, # o nível 1 é de todos
			'attack-range': res.range if res.type == ItemRes.Type.WEAPON else 0,
			'mana-cost': res.mana,
			'hp': int(curas.get_string(1)) if curas else 0, 'mp': int(curas.get_string(2)) if curas else 0,
		}
		for campo: String in certos:
			var valor: int = xml[id].attrInt(campo)
			if valor != certos[campo]: erros.append('%s: %s = %d, e não %d' % [res.key, campo, valor, certos[campo]])
	checa(erros.is_empty(), 'são os do items.tsv, em todos os itens %s' % [erros])
	var moedas := Registry.items.values().filter(func(id: int) -> bool:
		var res := Registry.getItem(id)
		return res and (res.type == ItemRes.Type.COIN) != (GladeContent.items.categoryOf(id) == GladeItems.Category.COIN))
	checa(moedas.is_empty(), 'a moeda é moeda nos dois %s' % [moedas])
	var deQuest := Registry.items.values().filter(func(id: int) -> bool:
		var res := Registry.getItem(id)
		return res and (res.type == ItemRes.Type.QUEST) != (GladeContent.items.categoryOf(id) == GladeItems.Category.QUEST))
	checa(deQuest.is_empty(), 'e o item de quest é de quest nos dois %s' % [deQuest])
	checa('\n'.join(GladeContent.items.effectLines(I.arcoFloresta)) == 'Nível mínimo: 30\nAtaque: +70\nAlcance: 5', 'o itemfields.xml dá o texto de cada um')

## O que o cliente precisa para mostrar o item: a entrada no items.xml, o ícone e,
## no equipamento, os sprites (o .xml e as imagens dele).
func _confereCliente(item: int) -> void:
	var nome := Registry.itemName(item)
	var info := TmwItems.infoOf(item)
	if not info or not GladeContent.items.iconOf(item):
		checa(false, '%s está no items.xml, com ícone' % nome)
		return
	if not GladeContent.items.isEquipment(item): return
	var ok := not info.sprites.is_empty()
	for sprite: Array in info.sprites:
		var xml: String = sprite[0]
		if not FileAccess.file_exists(xml):
			ok = false
			continue
		var re := RegEx.create_from_string('src="([^"|]+)')
		for m in re.search_all(FileAccess.get_file_as_string(xml)):
			if not FileAccess.file_exists(TmwData.path(m.get_string(1))): ok = false
	if not ok: checa(false, 'os sprites de %s estão no client-data' % nome)
