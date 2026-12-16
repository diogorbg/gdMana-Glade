extends Node
## O cliente do Mana Glade (TmwClient) com uma sessão de mentira, sem nada do
## servidor do gdMana: anda, conversa, ataca, pega um item, morre, revive e troca
## de mapa. Termina com "N verificação(ões) ok" ou as falhas, e sai sozinha.
## Roda também num projeto só com o cliente: ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeSemServidor.tscn

const VERME := 1002
const FLECHA := 1199
const OURO := 1
const MACA := 535
const OSSO := 775
const CESTA := 3027 # de quest
const OVO := 9049
const INICIO := Vector2i(117, 84)
const MEMORIA := 'user://teste-monstros.cfg'
const JANELAS := 'user://teste-janelas.cfg'
const OPCOES := 'user://teste-opcoes.cfg'

@onready var cliente: TmwClient = $Cliente

var sessao := SessaoFalsa.new()
var falhas := PackedStringArray()
var verificacoes := 0


## O exemplo de uma sessão (e o começo da que falar com outro servidor): guarda o
## que o "servidor" diria e responde aos pedidos pelos sinais e pelos canais.
class SessaoFalsa extends PlayerSession:
	const DANO := 7
	const INTERVALO := 400
	var mundo: WorldChannel
	var dialogo: DialogChannel
	var tile := INICIO
	var mapa := '007'
	var conversando := false
	var resposta := ''
	var vidaMob := 20
	var atacando := 0
	var golpeEm := 0
	var lancadas: Array[String] = []
	var ditas: Array[String] = []

	func isTalking() -> bool: return conversando

	func enter(world: WorldChannel, dialog: DialogChannel, _lang: String) -> void:
		mundo = world
		dialogo = dialog
		playerName = 'Falso'
		stats = {Stat.HP: 50, Stat.MAX_HP: 50, Stat.SP: 10, Stat.MAX_SP: 10, Stat.BASE_LEVEL: 3,
				Stat.NEXT_BASE_EXP: 100, Stat.ATTACK_RANGE: 1, Stat.STATUS_POINT: 3}
		for stat in PARAMS:
			stats[stat] = 5
			stats[costOf(stat)] = 2
		skills = {1: 1, 420: 2}
		var lum := SpellInfo.new()
		lum.word = '#lum'
		lum.skill = 420
		lum.mana = 8
		spells = {'#lum': lum}
		chatChannels = ['#world']
		money = OURO
		entered.emit()
		ir('007', INICIO)

	## Numa [param instancia], o mapa tem um monstro só dela (o id 2).
	func ir(paraMapa: String, paraTile: Vector2i, instancia := '') -> void:
		mapa = paraMapa
		tile = paraTile
		var npcs: Array[Dictionary] = [{'id': 'npc', 'name': 'NPC falso', 'sprite': 102, 'cell': tile + Vector2i(-5, 0), 'enabled': true}]
		var mobs: Array[Dictionary] = []
		if mapa == '007' or instancia:
			mobs.append({'id': 2 if instancia else 1, 'mobClass': VERME, 'cell': tile + Vector2i(4, 0), 'speed': 400,
					'path': [] as Array[Vector2i], 'aggressive': false})
		mundo.showMap(mapa, tile, npcs, mobs, [] as Array[Dictionary], [] as Array[Dictionary], instancia)

	func moveTo(cell: Vector2i) -> void: tile = cell

	func talk(_npcId: String) -> void:
		conversando = true
		dialogo.reset()
		dialogo.begin()
		dialogo.showLines([{'name': 'NPC falso', 'text': 'Aqui não tem servidor.'}] as Array[Dictionary])
		var link := await dialogo.requestPage('# Página falsa\n![](item:%d) [outra](page:outra)' % FLECHA)
		if link == 'page:outra': await dialogo.requestPage('# Outra')
		dialogo.showLines([{'name': 'NPC falso', 'text': 'Já leu?'}] as Array[Dictionary])
		resposta = await dialogo.requestPage('# Botão\n[sim](op:sim)')
		dialogo.showLines([{'name': 'NPC falso', 'text': 'Que bom!'}] as Array[Dictionary])
		await dialogo.requestPage('# Último\n[sair](op:sair)')
		dialogo.end()
		conversando = false

	func attack(mobId: int) -> void:
		atacando = mobId
		golpeEm = Time.get_ticks_msec()

	func stopAttack() -> void: atacando = 0
	func sit() -> void: setSitting(true)
	func stand() -> void: setSitting(false)

	## O relógio do "servidor" (a cena chama a cada quadro).
	func passar() -> void:
		if not atacando or Time.get_ticks_msec() < golpeEm: return
		golpeEm += INTERVALO
		vidaMob -= DANO
		mundo.showPlayerHit(playerName, atacando, DANO, WorldChannel.Hit.NORMAL, INTERVALO)
		if vidaMob > 0: return
		mundo.showMobDeath(atacando)
		expGained.emit(12)
		atacando = 0
		mundo.showFloorItem({'id': 1, 'item': FLECHA, 'amount': 2, 'cell': tile + Vector2i(1, 3), 'sub': Vector2i(8, 8)})

	func takeItem(floorId: int) -> void:
		mundo.hideFloorItem(floorId)
		setItem(FLECHA, 2)
		pickedUp.emit(FLECHA, 2)

	func abrirLoja() -> void:
		setItem(OURO, 10)
		var vende: Dictionary[int, int] = {FLECHA: 3}
		var paga: Dictionary[int, int] = {FLECHA: 1}
		setShop('npc', 'Loja falsa', OURO, vende, paga)

	func buyItems(amounts: Dictionary[int, int]) -> void:
		var custo := 0
		for item in amounts: custo += shopBuy[item] * amounts[item]
		if custo > shopMoneyAmount():
			shopDone.emit(false, ShopFail.NO_MONEY)
			return
		setItem(OURO, shopMoneyAmount() - custo)
		for item in amounts: setItem(item, items.get(item, 0) + amounts[item])
		shopDone.emit(false, ShopFail.OKAY)

	func sellItems(amounts: Dictionary[int, int]) -> void:
		var ganho := 0
		for item in amounts:
			ganho += shopSell[item] * amounts[item]
			setItem(item, items.get(item, 0) - amounts[item])
		setItem(OURO, shopMoneyAmount() + ganho)
		shopDone.emit(true, ShopFail.OKAY)

	func closeShop() -> void: clearShop()

	func chat(channel: String, text: String) -> void:
		ditas.append('%s|%s' % [channel, text])
		if channel == '@Sumido': chatFailed.emit(channel, ChatFail.OFFLINE)
		else: chatReceived.emit(channel, playerName, text)

	func dropItem(item: int, amount: int) -> void: setItem(item, items.get(item, 0) - amount)
	func equip(_item: int) -> void: pass
	func unequip(_item: int) -> void: pass
	func useItem(_item: int) -> void: pass
	func castSpell(word: String, _targetName := '', _mobId := 0) -> void: lancadas.append(word)

	func statusUp(stat: Stat) -> void:
		if not canStatusUp(stat): return
		setStat(Stat.STATUS_POINT, getStat(Stat.STATUS_POINT) - statusUpCost(stat))
		setStat(stat, getStat(stat) + 1)

	func morrer() -> void:
		setStat(Stat.HP, 0)
		died.emit()

	func respawn() -> void:
		setStat(Stat.HP, 25)
		respawned.emit()
		ir('007-4', Vector2i(101, 20))


func _ready() -> void:
	TranslationServer.set_locale('pt_BR')
	if DisplayServer.get_name() == 'headless':
		get_window().size = Vector2i(1280, 720)  # nele, a janela nasce com 64x64
	checa(not cliente.control.isFree(), 'antes de entrar, o cliente fica parado')
	await quadros(3)
	DirAccess.remove_absolute(MEMORIA)
	DirAccess.remove_absolute(JANELAS)
	DirAccess.remove_absolute(OPCOES)
	cliente.mobsFile = MEMORIA
	cliente.ignoredFile = ''
	cliente.windowsFile = JANELAS
	cliente.optionsFile = OPCOES
	cliente.enter(sessao)
	var c := cliente.control
	checa(cliente.world.mapId == '007' and cliente.map.cellAt(cliente.player.position) == INICIO, 'entra no 007')
	checa(cliente.world.npcs.size() == 1 and cliente.world.mobs.size() == 1, 'com um NPC e um monstro')
	checa(cliente.camera.zoom == Vector2.ONE * 2, 'abre no zoom 2x')
	var zooms := []
	for tecla in [KEY_EQUAL, KEY_MINUS, KEY_MINUS, KEY_MINUS, KEY_KP_ADD, KEY_KP_ADD, KEY_0]:
		apertar(tecla)
		zooms.append(cliente.camera.zoom.x)
	checa(zooms == [3.0, 2.0, 1.0, 1.0, 2.0, 3.0, 2.0], 'o + e o - vão de 1 em 1, até o 1x, e o 0 volta %s' % [zooms])
	for botao: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var roda := InputEventMouseButton.new()
		roda.button_index = botao
		roda.pressed = true
		roda.position = Vector2(640, 360)
		roda.global_position = roda.position
		get_viewport().push_input(roda)
		checa(cliente.camera.zoom.x == 2.0, 'a roda do mouse não mexe no zoom')

	var botoes := cliente.get_node('Interface/Buttons') as Control
	await quadros(2)
	var area := botoes.get_global_rect()
	checa(area.end.x <= 1280 and area.size.y < 40 and area.end.y <= cliente.inventory.position.y,
			'os botões cabem numa linha no alto, à direita, acima do inventário %s' % area)
	var barras := (cliente.get_node('Interface/StatusBars') as Control).get_global_rect()
	checa(barras.position == Vector2(8, 8) and not barras.intersects(area), 'as barras ficam no alto, à esquerda, sem encostar nos botões %s' % barras)
	checa(cliente.stats.position.y >= barras.end.y and cliente.skills.position.y >= barras.end.y, 'e os atributos e as skills, abaixo delas')
	zooms.clear()
	for nome: String in ['ZoomIn', 'ZoomDefault', 'ZoomOut', 'ZoomDefault']:
		clicar(botoes.get_node(nome))
		zooms.append(cliente.camera.zoom.x)
	checa(zooms == [3.0, 2.0, 1.0, 2.0], 'os do zoom fazem o mesmo que as teclas %s' % [zooms])
	var janelas: Dictionary[String, Control] = {Inventory = cliente.inventory, Stats = cliente.stats, Skills = cliente.skills, Map = cliente.minimap}
	for nome in janelas:
		var botao := botoes.get_node(nome + 'Button') as Button
		var aberta := janelas[nome].visible
		checa(botao.button_pressed == aberta, '%s: o botão começa como a janela' % nome)
		clicar(botao)
		checa(janelas[nome].visible != aberta and botao.button_pressed != aberta, '%s: o clique troca' % nome)
		janelas[nome].visible = aberta # como pela tecla
		checa(botao.button_pressed == aberta, '%s: e o botão acompanha a janela' % nome)

	await _animacoes()
	await _miniMapa()
	await _abasDoInventario()
	await _chat()
	_teclas()
	await _opcoes()
	await _sentar()

	c.goTo(cliente.world.npcs['npc'], TmwControl.Action.TALK)
	checa(await ate(func() -> bool: return cliente.dialogBox.visible), 'vai até o NPC e conversa')
	checa(MapGrid.distance(sessao.tile, INICIO + Vector2i(-5, 0)) <= TmwControl.TALK_RANGE, 'e a sessão soube do caminho %s' % sessao.tile)
	var pagina := cliente.pageBox
	checa(not pagina.visible, 'a página espera a fala')
	await lerAtePagina()
	checa(pagina.visible and not cliente.dialogBox.visible and pagina.titleLabel.text == 'Página falsa', 'e abre no lugar da caixa')
	pagina.textLabel.meta_clicked.emit('page:outra')
	checa(pagina.visible and pagina.titleLabel.text == 'Outra', 'o link abre a outra')
	var esc := InputEventAction.new()
	esc.action = 'ui_cancel'
	esc.pressed = true
	get_viewport().push_input(esc)
	checa(not pagina.visible and cliente.dialogBox.visible, 'o Esc fecha, e a conversa segue')
	await lerAtePagina()
	pagina.textLabel.meta_clicked.emit('op:sim')
	checa(sessao.resposta == 'op:sim' and not pagina.visible and cliente.dialogBox.visible,
			'o link op: responde, e a página dá lugar à fala')
	await lerAtePagina()
	checa(pagina.visible and pagina.titleLabel.text == 'Último', 'e outra página depois dela')
	pagina.textLabel.meta_clicked.emit('op:sair')
	checa(not pagina.visible and not cliente.dialogBox.visible, 'o link op: no fim da conversa fecha a página')
	checa(await ate(c.isFree), 'a conversa acaba')

	var mob := cliente.world.mobs[1]
	checa(c.aimAt(mob.bodyCenter(), TmwControl.AIM_RADIUS) and c.selected == mob.model, 'a mira marca o monstro')
	var painel := cliente.get_node('Interface/MobPanel') as GladeMobPanel
	var mundo := sessao.mundo
	var memoria := cliente.mobMemory
	await quadros(2)
	area = painel.get_global_rect()
	checa(painel.visible and absf(area.get_center().x - 640) <= 1 and area.position.y < 100 and not area.intersects(botoes.get_global_rect()),
			'ele aparece no alto, ao centro, abaixo dos botões %s' % area)
	checa(painel._name.text == 'Verme' and painel._hpText.text == 'Vida ?' and painel._details.text.begins_with('Passivo'),
			'com o que se sabe: a vida, ainda não (%s)' % painel._details.text)
	var barra := cliente.player.hpBar
	checa(not barra.visible, 'fora de batalha, o jogador não tem a barra de vida no pé')
	mundo.showMobHit(1, sessao.playerName, 4, WorldChannel.Hit.NORMAL, 1000)
	mundo.showMobHit(1, sessao.playerName, 6, WorldChannel.Hit.NORMAL, 1000)
	var alcance := MapGrid.distance(sessao.tile, INICIO + Vector2i(4, 0))
	checa('Dano em você: ~4–6' in painel._details.text and 'Alcance: ~%d' % alcance in painel._details.text, 'os golpes dele dão o dano e o alcance (%s)' % painel._details.text)

	clicar(painel._ignore)
	checa(memoria.isIgnored(VERME) and c.target == null and c.selected == mob.model and painel._ignore.text == 'Deixar de ignorar',
			'ignorado, deixa de ser o alvo e continua selecionado')
	checa(not c.aimAt(mob.bodyCenter(), TmwControl.AIM_RADIUS), 'e a mira o pula')
	var outra := GladeMobMemory.new() # como ao abrir o cliente de novo
	outra.savePath = MEMORIA
	outra._session = sessao
	outra._load()
	checa(outra.isIgnored(VERME) and outra._estimateOf(VERME).attackRange == alcance, 'salvo: o cliente aberto de novo lembra')
	outra.free()
	clicar(painel._ignore)
	checa(not memoria.isIgnored(VERME) and c.aimAt(mob.bodyCenter(), TmwControl.AIM_RADIUS), 'o botão de novo desfaz')
	var avisoAuto := cliente.get_node('Interface/AutoNotice') as GladeAutoNotice
	checa(not avisoAuto.visible, 'sem o automático, o aviso dele não aparece')
	c.startAuto(TmwControl.Auto.ATTACK, mob.bodyCenter())
	await quadros(1)
	area = painel.get_global_rect()
	checa(avisoAuto.visible and avisoAuto._mode.text == 'Automático: ataque e coleta' and avisoAuto.position == Vector2(area.end.x + GladeAutoNotice.GAP, area.position.y),
			'com ele, aparece ao lado da janela do monstro %s' % avisoAuto.get_global_rect())
	c.cancel()
	c.select(null)
	checa(not painel.visible and not avisoAuto.visible, 'sem seleção, a janela some, e o aviso também')
	c.startAuto(TmwControl.Auto.TAKE, mob.bodyCenter())
	checa(avisoAuto.visible and avisoAuto._mode.text == 'Automático: pegando os itens' and not painel.visible, 'pegando os itens, só o aviso')
	c.stopAuto()
	sessao.setStat(PlayerSession.Stat.HP, 25)
	sessao.setStat(PlayerSession.Stat.SP, 4)
	await quadros(2)
	checa(barra.visible and barra._hp[0].size.x == 40 and barra._hp[1].position.x == 40 and barra._hp[1].size.x == 40, 'o golpe a mostra, com a metade da vida')
	checa(barra._mp[0].size.x == 32 and barra._mp[1].size.x == 48, 'e a mana embaixo')
	cliente.world._battleUntil = Time.get_ticks_msec() # como depois do BATTLE_TIME
	await quadros(2)
	checa(not barra.visible, 'e ela some quando a batalha acaba')
	sessao.setStat(PlayerSession.Stat.HP, 50)
	sessao.setStat(PlayerSession.Stat.SP, 10)
	var atacar := botoes.get_node('Attack') as Button
	clicar(atacar, [true])
	await quadros(2)
	checa(c.target == mob and Input.is_action_pressed('attack'), 'o botão Atacar também, e vale segurado')
	clicar(atacar, [false])
	await quadros(2)
	checa(not Input.is_action_pressed('attack'), 'até soltar')
	checa(await ate(func() -> bool: return cliente.world.mobs.is_empty(), 10.0), 'vai até ele e o mata')
	checa(c.target == null and c.selected == null, 'e o esquece')
	checa(barra.visible, 'golpear também mostra a barra de vida')
	_estimativas()

	var pegar := botoes.get_node('Pickup') as Button
	clicar(pegar, [true])
	await quadros(2)
	checa(Input.is_action_pressed('pickup'), 'o botão Pegar vale como a tecla')
	clicar(pegar, [false])
	await quadros(2)
	c.goTo(cliente.world.floorItems[1], TmwControl.Action.TAKE)
	checa(await ate(func() -> bool: return sessao.items.get(FLECHA, 0) == 2), 'pega o item do chão')
	checa(cliente.world.floorItems.is_empty(), 'e ele sai da tela')

	var loja := cliente.shop
	sessao.abrirLoja()
	checa(loja.visible and loja._title.text == 'Loja falsa' and loja._list.item_count == 1, 'a loja abre, com o que ela vende')
	loja.choose(FLECHA, 5)
	checa(loja._amount == 3 and loja._total.text == tr('Total: %s') % 9, 'a quantidade para no que o dinheiro paga')
	loja.confirm()
	checa(sessao.items.get(FLECHA) == 5 and sessao.shopMoneyAmount() == 1 and loja._result.text == tr('Bought.'), 'e compra')
	loja.showSelling(true)
	checa(loja._list.item_count == 1, 'a aba de vender mostra só o que a loja compra')
	loja.choose(FLECHA, 99)
	loja.confirm()
	checa(not sessao.items.has(FLECHA) and sessao.shopMoneyAmount() == 6, 'e vende tudo o que tem')
	apertar(KEY_ESCAPE)
	checa(not loja.visible and not sessao.isShopOpen(), 'o Esc fecha a loja')
	_abasDaLoja()
	_milhar()

	var atributos := cliente.stats
	var mais := atributos.find_child('AGI', true, false) as Button
	mais.pressed.emit()
	checa(sessao.getStat(PlayerSession.Stat.AGI) == 6 and sessao.getStat(PlayerSession.Stat.STATUS_POINT) == 1, 'o + dos atributos pede o statusUp')
	checa(mais.disabled, 'e desliga sem pontos para o próximo')

	apertar(KEY_F5)
	var magias := cliente.skills.find_child('list') as ItemList
	checa(cliente.skills.visible and magias.item_count == 2 and magias.get_item_text(1) == 'Lum (nível 2)  #lum', 'o F5 mostra as skills da sessão')
	cliente.skills.activate('#lum')
	checa(sessao.lancadas == ['#lum'], 'e a magia clicada é pedida')
	apertar(KEY_F5)
	sessao.spellFailed.emit('#lum', SpellInfo.Fail.MANA)
	var avisos := cliente.map.find_children('*', 'Label', true, false).map(func(l: Label) -> String: return l.text)
	checa('Mana insuficiente.' in avisos, 'a que não saiu diz por quê')
	var componentes: Dictionary[int, int] = {FLECHA: 15}
	sessao.spells['#lum'].components = componentes
	sessao.spellsChanged.emit()
	checa('Gasta: %s x15' % GladeContent.items.displayNameOf(FLECHA) in magias.get_item_tooltip(1), 'a dica mostra o que a magia gasta')
	sessao.setItem(FLECHA, 3)
	sessao.spellFailed.emit('#lum', SpellInfo.Fail.COMPONENT)
	avisos = cliente.map.find_children('*', 'Label', true, false).map(func(l: Label) -> String: return l.text)
	checa('Falta: %s x12' % GladeContent.items.displayNameOf(FLECHA) in avisos, 'e, do item que se gasta, quantos faltam %s' % [avisos])

	sessao.morrer()
	var aviso := cliente.get_node('Interface/DeathNotice') as Control
	await quadros(2)
	checa(aviso.visible and not c.isFree(), 'morre, e o aviso aparece')
	checa(not barra.visible, 'e o morto não tem a barra de vida')
	(aviso.find_children('*', 'Button', true, false)[0] as Button).pressed.emit()
	checa(not aviso.visible and not sessao.isDead(), 'o botão revive')
	checa(await ate(func() -> bool: return cliente.world.mapId == '007-4' and c.isFree()), 'e a tela troca de mapa')
	var destino := sessao.tile + Vector2i(0, 2)
	c.walkTo(destino)
	checa(await ate(func() -> bool: return sessao.tile == destino), 'onde ele anda')
	var trocas := [0]
	var contar := func() -> void: trocas[0] += 1
	cliente.mapLoaded.connect(contar)
	sessao.ir('007-4', sessao.tile, '1')
	checa(await ate(func() -> bool: return cliente.world.instanceId == '1' and c.isFree()) and cliente.world.mobs.keys() == [2] and trocas[0] == 1,
		'o mesmo mapa em outra cópia troca a tela, com os seres de lá: %s' % [cliente.world.mobs.keys()])
	sessao.ir('007-4', sessao.tile, '1')
	await quadros(5)
	checa(trocas[0] == 1 and cliente.world.mobs.keys() == [2], 'e o warp dentro da cópia não troca')
	sessao.ir('007-4', sessao.tile)
	checa(await ate(func() -> bool: return cliente.world.instanceId == '' and c.isFree()) and cliente.world.mobs.is_empty() and trocas[0] == 2,
		'a volta ao mapa público também troca')
	cliente.mapLoaded.disconnect(contar)

	await _janelasSalvas()

	print()
	if falhas.is_empty(): print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else: print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	cliente.queue_free()
	await quadros(2)
	DirAccess.remove_absolute(MEMORIA)
	DirAccess.remove_absolute(JANELAS)
	DirAccess.remove_absolute(OPCOES)
	get_tree().quit(1 if falhas else 0)


## As animações que passam uma vez só: a morte da abelha e a fumaça da cartola.
func _animacoes() -> void:
	const ABELHA := 1049
	const COLMEIA := 1337
	const PUFT := 334
	var abelha := TmwMob.new()
	abelha.monster = ABELHA
	add_child(abelha)
	var corpo := abelha.corpse()
	add_child(corpo)
	var morta := corpo.get_child(0) as TmwSprite
	var ultimo := morta.frameCountOf('dead') - 1
	morta._process(0.1)
	checa(morta._index == 1, 'a abelha morta gira')
	for i in 100: morta._process(0.1)
	checa(morta._index == ultimo, 'e para no último quadro (%d de %d)' % [morta._index, ultimo])
	corpo.queue_free()
	abelha.queue_free()

	var colmeia := TmwMob.new()
	colmeia.monster = COLMEIA
	add_child(colmeia)
	checa(colmeia._sprites.size() == 1 and colmeia._effects.size() == 1, 'a colmeia é a sombra e o efeito do ninho')
	var corpoColmeia := colmeia.corpse()
	checa(corpoColmeia.find_children('*', 'Node2D', true, false).all(func(n: Node) -> bool: return not n is TmwParticles),
		'o ninho some com a colmeia morta')
	corpoColmeia.free()
	_particulas(colmeia._effects[0])
	colmeia.queue_free()

	var puft := TmwNpc.new()
	puft.sprite = PUFT
	puft.visible = false
	add_child(puft)
	var fumaca := puft._sprites[0]
	for i in 100: fumaca._process(0.1)
	checa(fumaca._index == fumaca.frameCountOf('stand') - 1, 'a fumaça da cartola para no quadro vazio')
	puft.appear()
	checa(puft.visible and fumaca._index == 0, 'e recomeça quando o NPC aparece')
	puft.queue_free()
	await quadros(1)


## As partículas do ninho (as abelhas) e as do mapa (as cachoeiras).
func _particulas(ninho: TmwParticles) -> void:
	ninho.restart()
	var daVista := func(efeito: TmwParticles) -> Array[Rect2]:
		var lista: Array[Rect2] = []
		efeito.eachVisible(func(_t: Texture2D, rect: Rect2, _r: Rect2, _a: float) -> void: lista.append(rect))
		return lista
	var vistas: Array[Rect2] = daVista.call(ninho)
	# o ninho (10 x 12) fica 40 acima do pé e meio tile para o lado
	checa(vistas.size() == 1 and vistas[0] == Rect2(11, -30, 10, 12), 'o ninho começa sozinho, no lugar dele (%s)' % [vistas])
	ninho.advance(1000)
	vistas = daVista.call(ninho)
	checa(vistas[0] == Rect2(11, -30, 10, 12), 'e não sai dele')
	checa(vistas.size() > 5 and vistas.slice(1).all(func(r: Rect2) -> bool: return r.size == Vector2(4, 4)),
		'as abelhas voam em volta (%d)' % (vistas.size() - 1))
	var emVolta := vistas.filter(func(r: Rect2) -> bool: return r.get_center().distance_to(Vector2(16, -24)) < 100.0)
	checa(emVolta.size() > vistas.size() / 2.0, 'e a maioria fica por perto (%d)' % emVolta.size())

	# o ser andou: o que já voava fica onde estava no mapa
	var abelha := ninho._particles[-1].pos
	ninho.position.x += 10.0
	ninho._leaveBehind()
	checa(ninho._particles[-1].pos.is_equal_approx(abelha - Vector3(10, 0, 0)) and ninho._particles[0].pos.x == 16.0,
		'o ninho anda com o monstro, e as abelhas ficam')

	checa(cliente.world.effects.size() == 4, 'as 4 cachoeiras do 007 (%d)' % cliente.world.effects.size())
	var agua := cliente.world.effects[0]
	checa(agua.position == Vector2(5917, 2827 - TmwSprite.FOOT_Y), 'no ponto do .tmx')
	agua.advance(300)
	var n := agua._particles.size()
	agua.advance(1000)
	checa(n > 50 and absi(agua._particles.size() - n) < 40, 'a água cai sem parar nem se acumular (%d, %d)' % [n, agua._particles.size()])


## As abas do inventário, pela categoria do item no items.xml.
func _abasDoInventario() -> void:
	var inventario := cliente.inventory
	var abas := inventario._tabs
	var antes := sessao.items.duplicate()
	for item: int in [OURO, MACA, OSSO, FLECHA, CESTA]:
		sessao.setItem(item, 2)
	var naLista := func() -> Array:
		var ids := range(inventario._list.item_count).map(func(i: int) -> int: return inventario._list.get_item_metadata(i))
		ids.sort()
		return ids
	checa(abas.tab_count == GladeCategoryTabs.CATEGORIES.size() + 1 and naLista.call() == [OURO, MACA, OSSO, FLECHA, CESTA], 'o inventário abre com todos os itens %s' % [naLista.call()])
	var esperados := [[MACA], [FLECHA], [OSSO], [CESTA], [OURO]]
	for i in esperados.size():
		abas.current_tab = i + 1
		checa(naLista.call() == esperados[i], 'a aba %s só tem os dela %s' % [tr(abas.get_tab_tooltip(i + 1)), naLista.call()])
		checa(abas.get_tab_icon(i + 1) and not abas.get_tab_title(i + 1), 'e mostra só o ícone')
	sessao.setItem(MACA, 5)
	checa(naLista.call() == [OURO], 'o item que muda não troca a aba')
	sessao.setItem(CESTA, antes.get(CESTA, 0))
	abas.current_tab = 0
	checa(abas.get_tab_title(0) == 'All' and not abas.get_tab_icon(0), 'a de todos, só a palavra')
	sessao.setStat(PlayerSession.Stat.MAX_SLOTS, 100)
	sessao.setStat(PlayerSession.Stat.USED_SLOTS, 3)
	sessao.setStat(PlayerSession.Stat.WEIGHT, 1250)
	checa([inventario._money.text, inventario._slots.text, inventario._weightText.text] == ['Ouro: 2', 'Espaços: 3/100', 'Peso: 1.25 kg'],
			'embaixo, o dinheiro, os espaços e o peso %s' % [[inventario._money.text, inventario._slots.text, inventario._weightText.text]])
	checa(inventario._weight.value == 0.0, 'sem o peso máximo, a barra fica vazia')
	var cor := func() -> Color: return (inventario._weight.get_theme_stylebox('fill') as StyleBoxFlat).bg_color
	sessao.setStat(PlayerSession.Stat.MAX_WEIGHT, 5000)
	checa(inventario._weightText.text == 'Peso: 1.25 kg / 5.0 kg' and is_equal_approx(inventario._weight.value, 0.25),
			'com ele, a barra mostra a porcentagem (%s, %s)' % [inventario._weightText.text, inventario._weight.value])
	sessao.setStat(PlayerSession.Stat.WEIGHT, 2500)
	checa(cor.call().is_equal_approx(inventario.WEIGHT_COLORS[1]), 'na metade, amarela')
	sessao.setStat(PlayerSession.Stat.WEIGHT, 6000)
	checa(inventario._weight.value == 1.0 and cor.call().is_equal_approx(inventario.WEIGHT_COLORS[2]), 'cheia (ou além), vermelha')
	checa(inventario.size.x <= 360, 'e tudo cabe na largura da janela (%d)' % inventario.size.x)
	_ordemDoInventario()
	# os números do item que mudam com o jogador, na ordem do itemfields.xml
	sessao.setItem(OVO, 1)
	sessao.setItemFields(OVO, {outro = 1234, companionMaxLevel = 35, companionLevel = 12, companionProgress = 40})
	var dica := GladeItemTip.create(OVO, '', inventario._list.fieldsOf.call(OVO))
	var linhas := dica.find_children('*', 'Label', true, false).map(func(l: Label) -> String: return l.text)
	checa('Nível do companheiro: 12 / 35\nPróximo nível: 40%\noutro: 1.234' in linhas, 'a dica do ovo tem os números do servidor %s' % [linhas])
	dica.free()
	sessao.setItemFields(OVO, {})
	checa(inventario._list.fieldsOf.call(OVO).is_empty(), 'e, sem eles, nada')
	sessao.setItem(OVO, 0)
	for item: int in [OURO, MACA, OSSO, FLECHA]:
		sessao.setItem(item, antes.get(item, 0))


## A separação de milhar: o GladeNumber nos dois idiomas, e o preço e o dinheiro da loja.
func _milhar() -> void:
	var numeros := [0, 999, 1000, 123456, 1000000, -999, -123456]
	var textos := numeros.map(GladeNumber.text)
	checa(textos == ['0', '999', '1.000', '123.456', '1.000.000', '-999', '-123.456'], 'os números grandes têm o ponto de milhar %s' % [textos])
	TranslationServer.set_locale('en_US')
	checa(GladeNumber.text(1000000) == '1,000,000', 'e a vírgula, em inglês')
	TranslationServer.set_locale('pt_BR')
	var loja := cliente.shop
	var antes: int = sessao.items.get(OURO, 0)
	sessao.setItem(OURO, 2500000)
	var vende: Dictionary[int, int] = {FLECHA: 1000000}
	var paga: Dictionary[int, int] = {}
	sessao.setShop('npc', 'Loja falsa', OURO, vende, paga)
	loja.choose(FLECHA, 2)
	checa(loja._list.get_item_text(0).ends_with(' — 1.000.000') and loja._total.text == 'Total: 2.000.000' and loja._money.text == 'Ouro: 2.500.000',
			'na loja, o preço, o total e o dinheiro %s' % [[loja._list.get_item_text(0), loja._total.text, loja._money.text]])
	loja.close()
	sessao.setItem(OURO, antes)


## As abas de categoria da loja, ao comprar e ao vender.
func _abasDaLoja() -> void:
	var loja := cliente.shop
	var abas := loja._categories
	var naLista := func() -> Array:
		return range(loja._list.item_count).map(func(i: int) -> int: return loja._list.get_item_metadata(i))
	var ligadas := func() -> Array:
		return range(abas.tab_count).filter(func(i: int) -> bool: return not abas.is_tab_disabled(i))
	var antes := sessao.items.duplicate()
	sessao.setItem(OURO, 50)
	sessao.setItem(OSSO, 2)
	sessao.setItem(MACA, 1)
	var vende: Dictionary[int, int] = {FLECHA: 3, MACA: 5}
	var paga: Dictionary[int, int] = {FLECHA: 1, MACA: 2, OSSO: 4}
	sessao.setShop('npc', 'Loja falsa', OURO, vende, paga)
	checa(naLista.call() == [FLECHA, MACA] and ligadas.call() == [0, 1, 2], 'a loja abre com tudo, e só as abas do que ela vende ligadas %s' % [ligadas.call()])
	checa(abas.is_tab_hidden(GladeCategoryTabs.CATEGORIES.find(GladeItems.Category.QUEST) + 1) and not abas.is_tab_hidden(3), 'sem a dos itens de quest')
	loja.choose(FLECHA, 2)
	abas.current_tab = 1
	checa(naLista.call() == [MACA] and loja._item == 0 and loja._action.disabled, 'a aba de uso só tem a maçã, e o item de outra aba deixa de estar escolhido')
	loja.choose(MACA)
	loja.confirm()
	checa(sessao.items.get(MACA) == 2 and abas.current_tab == 1 and loja._item == MACA, 'comprar não troca a aba')
	loja.showSelling(true)
	checa(naLista.call() == [MACA] and ligadas.call() == [0, 1, 3], 'ao vender, continua na mesma, e as ligadas são as do que o jogador tem %s' % [ligadas.call()])
	loja.choose(MACA, 2)
	loja.confirm()
	checa(abas.current_tab == 0 and naLista.call() == [OSSO] and ligadas.call() == [0, 3], 'vender o último da aba volta para a de todos %s' % [naLista.call()])
	abas.current_tab = 3
	loja.close()
	sessao.setShop('npc', 'Loja falsa', OURO, vende, paga)
	checa(abas.current_tab == 0 and naLista.call() == [FLECHA, MACA], 'e a loja aberta de novo começa na de todos')
	loja.close()
	for item: int in [OURO, MACA, OSSO]:
		sessao.setItem(item, antes.get(item, 0))


## O menu "..." do inventário.
func _ordemDoInventario() -> void:
	var inventario := cliente.inventory
	var menu := inventario._menu.get_popup()
	var Sort := GladeInventory.Sort
	var naLista := func() -> Array:
		return range(inventario._list.item_count).map(func(i: int) -> int: return inventario._list.get_item_metadata(i))
	var quantos: Dictionary[int, int] = {OURO: 9, MACA: 1, OSSO: 3, FLECHA: 200}
	for item in quantos: sessao.setItem(item, quantos[item])
	var padrao: Array = sessao.items.keys()
	var peso := func(item: int) -> int: return GladeContent.items.weightOf(item)
	var total := func(item: int) -> int: return peso.call(item) * quantos[item]
	checa(naLista.call() == padrao, 'o inventário começa na ordem do servidor %s' % [naLista.call()])
	inventario._menu.show_popup()
	checa(menu.item_count == Sort.size() + 1 and menu.get_item_text(0) == 'Ordenar por' and menu.is_item_checked(menu.get_item_index(Sort.DEFAULT)),
			'o menu tem todas as ordens, com a atual marcada')
	menu.hide()
	menu.id_pressed.emit(Sort.TYPE)
	checa(naLista.call() == [MACA, FLECHA, OSSO, OURO], 'por tipo, na ordem das abas %s' % [naLista.call()])
	menu.id_pressed.emit(Sort.AMOUNT)
	checa(naLista.call() == [FLECHA, OURO, OSSO, MACA], 'por quantidade, a maior antes %s' % [naLista.call()])
	for caso: Array in [[Sort.WEIGHT, peso], [Sort.TOTAL_WEIGHT, total]]:
		menu.id_pressed.emit(caso[0])
		var pesos: Array = naLista.call().map(caso[1])
		var certos := pesos.duplicate()
		certos.sort()
		certos.reverse()
		checa(pesos == certos and pesos[0] > pesos[-1], '%s: o mais pesado antes %s' % [Sort.find_key(caso[0]), pesos])
	menu.id_pressed.emit(Sort.NAME)
	var nomes: Array = naLista.call().map(GladeContent.items.displayNameOf)
	var alfabeto := nomes.duplicate()
	alfabeto.sort()
	checa(nomes == alfabeto, 'por nome, no idioma do jogador %s' % [nomes])
	sessao.setItem(MACA, 300)
	checa(naLista.call().map(GladeContent.items.displayNameOf) == alfabeto, 'a ordem continua quando um item muda')
	inventario._tabs.current_tab = 1
	checa(naLista.call() == [MACA], 'e vale junto com as abas')
	inventario._tabs.current_tab = 0
	inventario._menu.show_popup()
	checa(menu.is_item_checked(menu.get_item_index(Sort.NAME)) and not menu.is_item_checked(menu.get_item_index(Sort.DEFAULT)), 'e o menu marca a escolhida')
	menu.hide()
	inventario.setSort(99)
	checa(naLista.call() == padrao, 'a ordem que não existe vira a padrão')


func _miniMapa() -> void:
	var mini := cliente.minimap
	var inventario := cliente.inventory
	var tela := get_viewport().get_visible_rect().size
	await quadros(2)
	var area := mini.get_global_rect()
	checa(mini.visible and area.end.x == tela.x - 8 and area.position.y < 100, 'o mini mapa abre no alto, à direita %s' % area)
	checa(mini._texture.get_size() == Vector2(cliente.map.mapSize * 2), 'com 2 pixels por tile %s' % mini._texture.get_size())
	var imagem := mini._texture.get_image()
	checa(imagem.get_format() == Image.FORMAT_L8 and imagem.get_pixel(50, 270) != imagem.get_pixel(230, 190), 'em tons de cinza')
	checa(inventario.get_global_rect().position.y > area.end.y, 'e o inventário fica embaixo dele')

	var meio := mini.pointOf(cliente.player.position)
	checa(meio.distance_to(mini.size / 2) <= 2, 'o jogador fica no meio %s' % meio)
	var antes := cliente.player.position
	cliente.player.position = cliente.map.cellCenter(Vector2i(2, 3))
	checa(mini.pointOf(cliente.player.position) == Vector2(5, 7) and mini.cellAt(Vector2(5, 7)) == Vector2i(2, 3), 'menos na beirada do mapa, onde ele para de rolar')
	cliente.player.position = antes

	apertar(KEY_F6)
	await quadros(2)
	checa(not mini.visible and inventario.get_global_rect().position.y == area.position.y, 'o F6 esconde, e o inventário sobe')
	apertar(KEY_F6)
	checa(mini.visible, 'e o F6 de novo mostra')
	var inteiro := cliente.wholeMap
	var destino := INICIO + Vector2i(3, 3)
	for aberto: bool in [false, true]:
		mini.visible = aberto
		apertar(KEY_F6, [true])
		checa(not inteiro.visible and mini.visible == aberto, 'ao apertar, ainda nada muda')
		checa(await ate(func() -> bool: return inteiro.visible, 1.0), 'segurado, abre o mapa inteiro')
		area = inteiro.get_global_rect()
		checa(area.size == Vector2(cliente.map.mapSize * 4) and get_viewport().get_visible_rect().encloses(area)
				and area.get_center().distance_to(tela / 2) <= 1, 'grande, no centro %s' % area)
		checa(inteiro.cellAt(inteiro.pointOf(cliente.map.cellCenter(destino))) == destino and inteiro.cellAt(Vector2.ONE) == Vector2i.ZERO, 'sem rolar')
		if aberto:
			clicarEm(area.position + inteiro.pointOf(cliente.map.cellCenter(destino)))
			checa(await ate(func() -> bool: return sessao.tile == destino and not cliente.player.isFollowingPath()), 'o clique nele anda até lá')
			cliente.control.walkTo(INICIO)
			await ate(func() -> bool: return sessao.tile == INICIO and not cliente.player.isFollowingPath())
		apertar(KEY_F6, [false])
		checa(not inteiro.visible and mini.visible == aberto, 'até soltar, e o mini mapa fica como estava')
		apertar(KEY_TAB, [true])
		checa(inteiro.visible, 'o Tab segurado também abre o mapa inteiro, na hora')
		apertar(KEY_TAB, [false])
		checa(not inteiro.visible and mini.visible == aberto, 'até soltar, sem mexer no mini mapa')

	for i in 40: sessao.setItem(5000 + i, 1)
	await quadros(3)
	checa(inventario.get_global_rect().end.y <= tela.y, 'o inventário cheio rola, sem sair da tela %s' % inventario.get_global_rect())
	for i in 40: sessao.setItem(5000 + i, 0)

	cliente.control.startAuto(TmwControl.Auto.TAKE, cliente.player.global_position)
	clicarEm(mini.get_global_rect().position + mini.pointOf(cliente.map.cellCenter(destino)))
	checa(cliente.control.auto == TmwControl.Auto.NONE, 'o clique nele desliga o automático')
	checa(await ate(func() -> bool: return sessao.tile == destino and not cliente.player.isFollowingPath()), 'e anda até lá %s' % sessao.tile)
	cliente.control.walkTo(INICIO)
	await ate(func() -> bool: return sessao.tile == INICIO and not cliente.player.isFollowingPath())


func _chat() -> void:
	var chat := cliente.chat
	var linhas := func() -> Array: return chat._lines.get_children().map(func(l: Label) -> String: return l.text)
	var botoes := func() -> Array: return chat._pending.get_children().slice(1).map(func(b: Button) -> String: return b.text)
	var abas := func() -> Array: return range(chat._tabs.tab_count).map(func(i: int) -> String: return chat._tabs.get_tab_title(i))
	checa(not chat.isOpen() and cliente.shortcuts.visible, 'o chat começa fechado')
	checa(abas.call() == ['Geral', 'Depurador', '#world'], 'com as abas do ML %s' % [abas.call()])

	sessao.chatReceived.emit('', 'Ana', 'oi')
	sessao.chatReceived.emit('#world', 'Beto', 'alguém? '.repeat(60))
	sessao.chatReceived.emit('@Caio', 'Caio', 'psiu')
	sessao.chatReceived.emit('@Caio', 'Caio', '[b]ei[/b]')
	sessao.messaged.emit('um aviso')
	await quadros(3)
	var textos: Array = linhas.call()
	checa(textos.size() == 5 and textos[0] == 'Ana: oi' and textos[2] == '[@Caio] Caio: psiu' and textos[4] == 'um aviso', 'cada mensagem nova passa numa linha %s' % [textos.size()])
	var barra := cliente.shortcuts.get_global_rect()
	var tela := get_viewport().get_visible_rect()
	var longa := chat._lines.get_child(1) as Label
	checa(longa.get_line_count() == 1 and longa.size.x <= GladeChat.WIDTH_MAX and tela.encloses(longa.get_global_rect()), 'a comprida é cortada %s' % longa.get_global_rect())
	checa(chat._lines.get_global_rect().end.y <= barra.position.y, 'acima da barra de atalhos')
	checa(botoes.call() == ['Geral (1)', '#world (1)', 'Caio (2)'], 'e quem falou deixa um botão (o aviso, não) %s' % [botoes.call()])
	var canto := chat._pending.get_global_rect()
	checa(canto.position.x < 20 and canto.end.y > tela.end.y - 20 and not canto.intersects(barra), 'no canto de baixo, à esquerda, sem encostar na barra %s %s' % [canto, barra])

	clicar(chat._pending.get_child(3))
	await quadros(2)
	checa(chat.isOpen() and chat._channel == '@Caio' and '[b]ei[/b]' in chat._log.get_parsed_text(), 'o clique abre nessa aba, e o BBCode dos outros fica como texto')
	checa(not cliente.shortcuts.visible and chat._panel.get_global_rect().encloses(barra), 'no lugar da barra de atalhos %s' % chat._panel.get_global_rect())
	checa(chat._input.is_editing() and abas.call() == ['Geral (1)', 'Depurador', '#world (1)', 'Caio'], 'pronto para digitar')

	var antes := cliente.player.position
	Input.action_press('move_right')
	Input.action_press('attack')
	await quadros(10)
	checa(cliente.player.position == antes and cliente.control.target == null, 'as teclas não andam nem atacam')
	Input.action_release('move_right')
	Input.action_release('attack')
	var aberto := cliente.inventory.visible
	digitar('i1-m')
	apertar(KEY_CTRL)
	checa(chat._input.text == 'i1-m' and cliente.inventory.visible == aberto and cliente.camera.zoom.x == 2.0 and cliente.control.target == null, 'elas viram texto')
	apertar(KEY_TAB)
	checa(chat._channel == '' and chat._input.is_editing(), 'o Tab troca de aba')
	apertar(KEY_ENTER)
	checa(sessao.ditas == ['|i1-m'] and not chat.isOpen() and cliente.shortcuts.visible, 'o Enter manda e fecha %s' % [sessao.ditas])
	await quadros(2)
	checa(linhas.call()[-1] == 'Falso: i1-m' and botoes.call() == ['#world (1)'], 'a própria fala passa, sem botão')

	apertar(KEY_ENTER)
	checa(chat.isOpen() and chat._channel == '', 'e o Enter abre de novo, na mesma aba')
	digitar('rascunho')
	cliente.dialogBox.show()
	checa(not chat.isOpen(), 'a conversa com o NPC o fecha')
	chat.open()
	checa(not chat.isOpen(), 'e ele não abre no meio dela')
	cliente.dialogBox.hide()
	chat.open()
	checa(chat._input.text == 'rascunho', 'mas o texto fica')
	chat._input.clear()
	var ladrao := Button.new()
	add_child(ladrao)
	ladrao.grab_focus()
	await quadros(2)
	checa(chat._input.is_editing(), 'quem pega o foco não para a digitação')
	apertar(KEY_ESCAPE)
	checa(not chat.isOpen() and ladrao.has_focus(), 'e o recebe quando o Esc fecha')
	ladrao.free()

	for dito: String in ['#lum', '/w "Dona Ana" bom dia', '/w Sumido oi']: chat.send(dito)
	checa(sessao.lancadas == ['#lum'], 'a palavra da magia a lança')
	sessao.lancadas.clear()
	checa(sessao.ditas.slice(1) == ['@Dona Ana|bom dia', '@Sumido|oi'], 'o /w fala em particular')
	checa(linhas.call()[-1] == '[@Sumido] Sumido não está no jogo.' and chat._input.text == 'oi', 'a que não saiu diz por quê, e o texto volta (%s)' % [linhas.call()[-1]])
	chat._input.clear()

	for i in 230: sessao.chatReceived.emit('', 'Ana', 'linha %d' % i)
	chat.open('')
	await quadros(4)
	var rolagem := chat._log.get_v_scroll_bar()
	var fim := rolagem.max_value - rolagem.page
	checa(absf(rolagem.value - fim) < 2 and fim > 1000 and 'linha 229' in chat._log.get_parsed_text() and not 'linha 29\n' in chat._log.get_parsed_text(), 'abre no fim, só com as últimas %d' % GladeChat.LOG_MAX)
	var meio := chat._log.get_global_rect().get_center()
	await arrastar(meio, Vector2(0, 60))
	checa(absf(rolagem.value - (fim - 60)) < 2, 'arrastar rola o texto (%d de %d)' % [rolagem.value, fim])
	checa(chat._channel == '', 'sem clicar no nome embaixo do mouse')
	sessao.chatReceived.emit('', 'Ana', 'mais uma')
	await quadros(3)
	checa(rolagem.value < fim - 40, 'e a mensagem nova não tira da leitura')
	clicarEm(chat._log.global_position + Vector2(52, 30))
	checa(chat._channel == '@Ana', 'o clique no nome abre a particular')
	chat._closeTab(chat._channels.find('@Ana'))
	checa(chat._channel == '' and not 'Ana' in abas.call(), 'que o botão direito na aba fecha %s' % [abas.call()])
	clicar(chat.get_node('%close'))
	checa(not chat.isOpen(), 'o × fecha')
	clicar(chat.get_node('%open'))
	checa(chat.isOpen(), 'e o botão do canto abre')
	chat.close()
	checa(await ate(func() -> bool: return chat._lines.get_child_count() == 0, 12.0), 'as linhas somem sozinhas')
	for canal in chat._channels: chat._unread.erase(canal)
	chat._refreshUnread()


## As teclas F, as do ManaVerse, e as letras que já não abrem nada.
func _teclas() -> void:
	var janelas: Dictionary[Key, Control] = {KEY_F2: cliente.stats, KEY_F3: cliente.inventory, KEY_F5: cliente.skills,
			KEY_F6: cliente.minimap, KEY_F8: cliente.shortcuts}
	var abertas := func() -> Array: return janelas.values().map(func(j: Control) -> bool: return j.visible)
	var antes: Array = abertas.call()
	for tecla: Key in janelas:
		var janela := janelas[tecla]
		var aberta := janela.visible
		apertar(tecla)
		var trocou := janela.visible != aberta
		apertar(tecla)
		checa(trocou and janela.visible == aberta, 'o %s mostra e esconde: %s' % [OS.get_keycode_string(tecla), janela.name])
	apertar(KEY_I)
	apertar(KEY_M)
	checa(abertas.call() == antes, 'o I e o M não abrem nada')

	var chat := cliente.chat
	var linhas := chat._lines.get_child_count()
	sessao.expGained.emit(34)
	checa(chat._lines.get_child_count() == linhas and chat._logs[GladeChat.DEBUG][-1].text.begins_with('+34'), 'a exp ganha vai só para o Depurador')
	apertar(KEY_F12)
	checa(chat.isOpen() and chat._channel == GladeChat.DEBUG, 'o F12 abre o chat no Depurador')
	apertar(KEY_F8)
	checa(not cliente.shortcuts.visible, 'com ele aberto, o F8 não traz a barra de atalhos')
	apertar(KEY_F12)
	checa(not chat.isOpen() and not cliente.shortcuts.visible, 'o F12 fecha, e a barra fica como o F8 deixou')
	apertar(KEY_F8)
	checa(cliente.shortcuts.visible, 'e volta com ele')
	chat._select('')
	apertar(KEY_F7)
	var aberto := chat.isOpen() and chat._channel == ''
	apertar(KEY_F7)
	checa(aberto and not chat.isOpen(), 'o F7 abre e fecha o chat')


## A janela de opções: cada parte da interface com o seu tamanho.
func _opcoes() -> void:
	const Part = GladeOptions.Part
	var opcoes := cliente.options
	checa(not opcoes.visible, 'as opções começam fechadas')
	apertar(KEY_F9)
	checa(opcoes.visible and (cliente.buttons.get_node('OptionsButton') as Button).button_pressed, 'o F9 as abre')
	apertar(KEY_ESCAPE)
	checa(not opcoes.visible, 'e o Esc fecha')

	var janelas: Array[Control] = [cliente.buttons, cliente.statusBars, cliente.minimap, cliente.inventory, cliente.stats,
			cliente.skills, cliente.mobPanel, cliente.shortcuts]
	var visiveis := janelas.map(func(j: Control) -> bool: return j.visible)
	for janela in janelas: janela.show()
	for i in 12: sessao.setItem(FLECHA + i, 1) # uma lista que não cabe na tela em 200%
	await quadros(4)
	var tela := get_viewport().get_visible_rect()
	var lugares := func() -> Array: return janelas.map(func(j: Control) -> Rect2: return j.get_global_rect())
	var antes: Array = lugares.call()
	# as vizinhas, pelo índice em janelas
	var pares := [[0, 1], [0, 2], [0, 3], [0, 6], [1, 4], [1, 5], [2, 3], [4, 5]]
	for tamanho: float in [0.6, 1.3, 2.0]:
		for parte: Part in Part.values(): opcoes.setScale(parte, tamanho)
		await quadros(4)
		var agora: Array = lugares.call()
		var fora := []
		for i in janelas.size():
			if not tela.grow(0.5).encloses(agora[i]): fora.append(janelas[i].name)
		checa(fora.is_empty(), 'em %d%%, tudo cabe na tela %s' % [tamanho * 100, fora])
		var batidas := []
		for par: Array in pares:
			if agora[par[0]].intersects(agora[par[1]]): batidas.append([janelas[par[0]].name, janelas[par[1]].name])
		checa(batidas.is_empty(), 'e nenhuma fica em cima da outra %s' % [batidas])
		checa(cliente.inventory._list.get_theme_font_size('font_size') == roundi(16 * tamanho)
				and cliente.inventory._list.fixed_icon_size.x == roundi(32 * tamanho)
				and cliente.inventory._tabs.get_theme_constant('icon_max_width') == roundi(24 * tamanho), 'com as letras e os ícones desse tamanho')
		checa(cliente.shortcuts._slots[0].size == (Vector2.ONE * 44 * tamanho).round(), 'e os atalhos %s' % cliente.shortcuts._slots[0].size)
		sessao.chatReceived.emit('', 'Ana', 'com %d%%' % (tamanho * 100))
		await quadros(3)
		var canto := cliente.chat._pending.get_global_rect()
		checa(tela.encloses(canto) and not canto.intersects(agora[7]) and cliente.chat._lines.get_global_rect().end.y <= minf(canto.position.y, agora[7].position.y),
				'os botões do chat não encostam na barra, e as linhas passam acima %s' % canto)
		cliente.chat.open()
		await quadros(3)
		checa(tela.encloses(cliente.chat._panel.get_global_rect()) and cliente.chat._panel.size.y == roundf(240 * tamanho), 'e o chat aberto %s' % cliente.chat._panel.size)
		cliente.chat.close()
		sessao.abrirLoja()
		await quadros(3)
		checa(tela.encloses(cliente.shop.get_global_rect()) and cliente.shop._list.size.y >= 60, 'e a loja %s, com a lista à vista (%d)' % [cliente.shop.get_global_rect(), cliente.shop._list.size.y])
		cliente.shop.close()
		sessao.setItem(OURO, 0)
		var dica := GladeItemTip.create(FLECHA)
		checa(dica.get_minimum_size().x <= roundf(GladeItemTip.WIDTH * tamanho) and dica.get_theme_default_font_size() == roundi(16 * tamanho), 'e a dica do item %s' % dica.get_minimum_size())
		dica.free()
		await _opcoesDaConversa(tela, tamanho)
	# a interface e as janelas, cada uma no seu tamanho
	opcoes.reset()
	for tamanhos: Vector2 in [Vector2(2.0, 0.6), Vector2(0.6, 2.0)]:
		opcoes.setScale(Part.INTERFACE, tamanhos.x)
		opcoes.setScale(Part.WINDOWS, tamanhos.y)
		await quadros(4)
		var agora: Array = lugares.call()
		var erradas := []
		for i in janelas.size():
			if not tela.grow(0.5).encloses(agora[i]): erradas.append(janelas[i].name)
		for par: Array in pares:
			if agora[par[0]].intersects(agora[par[1]]): erradas.append([janelas[par[0]].name, janelas[par[1]].name])
		checa(erradas.is_empty(), 'com a interface em %d%% e as janelas em %d%%, tudo cabe %s' % [tamanhos.x * 100, tamanhos.y * 100, erradas])
		var letras := func(parte: Control) -> int: return parte.get_theme_default_font_size()
		checa([cliente.buttons, cliente.statusBars, cliente.mobPanel].all(func(p: Control) -> bool: return letras.call(p) == roundi(16 * tamanhos.x)), 'as barras, o monstro e os botões seguem a interface')
		var dica := GladeItemTip.create(FLECHA)
		checa([cliente.inventory, cliente.stats, cliente.skills, cliente.shop, opcoes, dica].all(func(p: Control) -> bool: return letras.call(p) == roundi(16 * tamanhos.y)), 'e as que abrem e a dica, as janelas')
		dica.free()
	opcoes.reset()
	await quadros(4)
	checa(lugares.call() == antes, 'e tudo volta ao lugar em 100%%: %s' % [lugares.call()])

	opcoes.setScale(Part.CHAT, 1.5)
	await quadros(3)
	checa(lugares.call() == antes and cliente.chat._log.get_theme_font_size('normal_font_size') == 21, 'só o chat maior não mexe no resto')
	opcoes.show()
	await quadros(3)
	var barra := opcoes.get_node('%windows') as HSlider
	var de := barra.global_position + barra.size * Vector2(0.3, 0.5)
	clicarEm(de, [true])
	var movimento := InputEventMouseMotion.new()
	movimento.button_mask = MOUSE_BUTTON_MASK_LEFT
	movimento.position = de + Vector2(barra.size.x * 0.4, 0)
	movimento.global_position = movimento.position
	get_viewport().push_input(movimento, true)
	checa(barra.value > 1.4 and opcoes.scaleOf(Part.WINDOWS) == 1.0, 'arrastando, o das janelas espera soltar (%.1f)' % barra.value)
	clicarEm(movimento.position, [false])
	checa(opcoes.scaleOf(Part.WINDOWS) == barra.value, 'e muda ao soltar')
	var arquivo := ConfigFile.new()
	checa(arquivo.load(OPCOES) == OK and arquivo.get_value('scale', 'chat') == 1.5 and arquivo.get_value('scale', 'windows') == barra.value, 'os tamanhos ficam salvos')
	await quadros(3)
	opcoes.setScale(Part.WINDOWS, 1.0)
	await quadros(3)
	checa(lugares.call() == antes, 'e volta')
	opcoes.hide()
	for i in 12: sessao.setItem(FLECHA + i, 0)
	for i in janelas.size(): janelas[i].visible = visiveis[i]
	for canal in cliente.chat._channels: cliente.chat._unread.erase(canal)
	cliente.chat._refreshUnread()
	await quadros(2)


## A conversa com muitas opções e a página, no [param tamanho].
func _opcoesDaConversa(tela: Rect2, tamanho: float) -> void:
	var caixa := cliente.dialogBox
	ErrosEsperados.inicio() # o aviso da fala que não coube
	caixa.begin()
	caixa.addLines([{'name': 'NPC', 'text': 'Uma fala comprida, para a caixa ter de cortar. '.repeat(12)}] as Array[Dictionary])
	var opcoes := PackedStringArray()
	for i in 20: opcoes.append('opção %d' % i)
	caixa.showOptions(opcoes)
	await quadros(4)
	var lido := 0
	var paginas := 0
	while not caixa.options.visible and paginas < 20:
		caixa._stopTyping()
		caixa._refresh()
		checaQuieto(caixa._pageChars.x <= lido, 'a página %d pula letras' % paginas)
		lido = caixa.textLabel.visible_characters
		paginas += 1
		if not caixa.options.visible: caixa._onAdvanceInput()
		await quadros(4)
	checa(caixa.options.visible and tela.encloses(caixa.get_global_rect()), 'a conversa com 20 opções cabe, em %d página(s) %s' % [paginas, caixa.get_global_rect()])
	(caixa.options.get_child(19) as Button).grab_focus()
	await quadros(3)
	checa(caixa.optionsScroll.get_global_rect().grow(1).encloses((caixa.options.get_child(19) as Button).get_global_rect()), 'e a última aparece com o foco')
	cliente.options.setScale(GladeOptions.Part.DIALOG, 1.0)
	await quadros(4)
	checa(caixa.options.visible, 'mudar o tamanho não tira as opções')
	cliente.options.setScale(GladeOptions.Part.DIALOG, tamanho)
	await quadros(4)
	checa(caixa.options.visible and tela.encloses(caixa.get_global_rect()), 'nem voltar')
	caixa.finish(true)
	checaQuieto(ErrosEsperados.fimSo('A fala não coube'), 'só o aviso da fala comprida')
	cliente.pageBox.open('# Página\n![](item:%d) texto' % FLECHA)
	await quadros(2)
	checa(tela.encloses(cliente.pageBox.get_global_rect()) and cliente.pageBox.textLabel.get_theme_font_size('normal_font_size') == roundi(22 * tamanho),
			'e a página %s' % cliente.pageBox.size)
	cliente.pageBox.dismiss()


func _sentar() -> void:
	var jogador := cliente.player
	cliente.control.walkTo(INICIO + Vector2i(3, 0))
	await quadros(5)
	apertar(KEY_X)
	await quadros(2)
	checa(sessao.sitting and jogador.avatar.body.action == 'sit' and not jogador.isFollowingPath(), 'o X para o jogador e senta')
	apertar(KEY_X)
	await quadros(2)
	checa(not sessao.sitting and jogador.avatar.body.action == 'stand', 'e levanta')
	apertar(KEY_X)
	cliente.control.walkTo(INICIO)
	await quadros(2)
	checa(not sessao.sitting and jogador.avatar.body.action == 'walk', 'andar também levanta')
	checa(await ate(func() -> bool: return sessao.tile == INICIO and not jogador.isFollowingPath()), 'e ele segue o caminho')


## As janelas como ficaram, num cliente aberto depois.
func _janelasSalvas() -> void:
	cliente.inventory.hide()
	cliente.inventory.setSort(GladeInventory.Sort.WEIGHT)
	cliente.minimap.hide()
	cliente.stats.hide()
	cliente.skills.show()
	apertar(KEY_F8)
	var arquivo := ConfigFile.new()
	checa(arquivo.load(JANELAS) != OK or arquivo.get_value('open', 'shortcuts', true), 'a janela que mudou não é salva na hora (o F8 do editor)')
	await get_tree().create_timer(GladeWindowMemory.SAVE_DELAY + 0.2).timeout
	checa(arquivo.load(JANELAS) == OK and arquivo.get_value('open', 'shortcuts', true) == false, 'mas logo depois')
	cliente.stats.show()
	cliente.queue_free()
	await quadros(2)
	checa(arquivo.load(JANELAS) == OK and arquivo.get_value('open', 'stats', false) == true, 'ou ao sair')

	cliente = (load('res://addons/manaGlade/tmwClient.tscn') as PackedScene).instantiate()
	cliente.windowsFile = JANELAS
	cliente.optionsFile = OPCOES
	cliente.mobsFile = MEMORIA
	cliente.ignoredFile = ''
	add_child(cliente)
	sessao = SessaoFalsa.new()
	cliente.enter(sessao)
	await quadros(2)
	checa(cliente.skills.visible and cliente.stats.visible and not cliente.inventory.visible and not cliente.minimap.visible
			and not cliente.shortcuts.visible, 'o cliente novo abre com as janelas como ficaram')
	checa(cliente.inventory._sort == GladeInventory.Sort.WEIGHT, 'e o inventário na ordem escolhida')
	checa(cliente.options.scaleOf(GladeOptions.Part.CHAT) == 1.5 and cliente.chat.contentScale == 1.5 and cliente.shortcuts.contentScale == 1.0, 'e com os tamanhos das opções')
	var botoes := cliente.get_node('Interface/Buttons')
	checa((botoes.get_node('SkillsButton') as Button).button_pressed and not (botoes.get_node('InventoryButton') as Button).button_pressed, 'e os botões acompanham')


## Só fala se der errado.
func checaQuieto(certo: bool, oQue: String) -> void:
	if not certo: checa(false, oQue)


## Digita, letra por letra.
func digitar(texto: String) -> void:
	for letra in texto:
		var evento := InputEventKey.new()
		evento.unicode = letra.unicode_at(0)
		evento.keycode = OS.find_keycode_from_string(letra.to_upper())
		evento.physical_keycode = evento.keycode
		evento.pressed = true
		get_viewport().push_input(evento)


func arrastar(de: Vector2, quanto: Vector2) -> void:
	clicarEm(de, [true])
	for i in 10:
		var evento := InputEventMouseMotion.new()
		evento.button_mask = MOUSE_BUTTON_MASK_LEFT
		evento.relative = quanto / 10
		evento.position = de + quanto * (i + 1) / 10
		evento.global_position = evento.position
		get_viewport().push_input(evento, true)
	await quadros(1)
	clicarEm(de + quanto, [false])


## O que a memória deduz dos golpes, com monstros que o servidor descreve mais ou menos.
func _estimativas() -> void:
	var mundo := sessao.mundo
	var memoria := cliente.mobMemory
	var nasce := func(id: int, extra := {}) -> void:
		var info := {'id': id, 'mobClass': VERME, 'cell': INICIO + Vector2i(8, 0), 'speed': 400, 'path': [] as Array[Vector2i]}
		info.merge(extra)
		mundo.showMob(info)
	var golpe := func(id: int, dano: int) -> void: mundo.showPlayerHit('Outro', id, dano, WorldChannel.Hit.NORMAL, 1000)
	nasce.call(50)
	memoria._estimateOf(VERME).temper = GladeMobMemory.Temper.UNKNOWN # o dos golpes do roteiro
	var info := memoria.infoOf(50)
	checa(info.maxHp == 21 and not info.hpSent and info.temper == GladeMobMemory.Temper.UNKNOWN, 'a morte do anterior (3 golpes de 7) dá a vida da classe: %d' % info.maxHp)
	golpe.call(50, 5)
	checa(memoria.infoOf(50).hp == 16, 'e o golpe desconta dela')
	golpe.call(50, 20)
	golpe.call(50, 1)
	info = memoria.infoOf(50)
	checa(info.maxHp == 0 and info.damageTaken == 26, 'quem sobrevive a mais que isso desfaz a estimativa')
	mundo.showMobDeath(50)
	nasce.call(51)
	checa(memoria.infoOf(51).maxHp == 26, 'que a morte dele refaz')
	golpe.call(51, 0)
	mundo.showMobHit(51, sessao.playerName, 1, WorldChannel.Hit.NORMAL, 1000)
	checa(memoria.infoOf(51).temper == GladeMobMemory.Temper.PASSIVE, 'quem só revida parece passivo')
	nasce.call(52)
	mundo.showMobHit(52, sessao.playerName, 1, WorldChannel.Hit.NORMAL, 1000)
	checa(memoria.infoOf(51).temper == GladeMobMemory.Temper.AGGRESSIVE, 'e quem golpeia primeiro é agressivo')
	nasce.call(53, {'hp': 80, 'maxHp': 100, 'attackRange': 2, 'aggressive': false})
	golpe.call(53, 30)
	info = memoria.infoOf(53)
	checa(info.hpSent and info.hp == 50 and info.maxHp == 100 and info.rangeSent and info.attackRange == 2
			and info.temperSent and info.temper == GladeMobMemory.Temper.PASSIVE, 'o que o servidor manda vale mais que a estimativa')
	cliente.control.select(cliente.world.mobs[53].model)
	var painel := cliente.get_node('Interface/MobPanel') as GladeMobPanel
	checa(painel._hpText.text == 'Vida 50/100' and 'Alcance: 2' in painel._details.text, 'e aparece sem o ~')
	# o que sai de perto some sem cair, e a morte dele, depois, não ensina a vida
	mundo.hideMob(53)
	checa(not cliente.world.mobs.has(53) and memoria.infoOf(53) == null and cliente.control.selected == null, 'o monstro que sai de perto sai da tela e da seleção')
	golpe.call(51, 5)
	mundo.hideMob(51)
	nasce.call(51, {})
	golpe.call(51, 3)
	mundo.showMobDeath(51)
	checa(memoria.infoOf(52).maxHp == 26, 'e o que voltou não estraga a estimativa (%d)' % memoria.infoOf(52).maxHp)
	# o furioso: outra aparência e uma estimativa à parte
	nasce.call(54, {'furious': true})
	var bravo := cliente.world.mobs[54]
	checa(bravo.displayName == 'Verme em fúria' and bravo._sprites[0].modulate == TmwMob.FURIOUS_COLOR
			and not cliente.world.mobs[52].furious, 'o furioso tem o nome e o tom dele')
	checa(bravo._emote.visible and bravo._emote.frameTexture() != null and bravo._emote.frameRegion().position == Vector2(30, 96), 'e o emote de raiva sobre a cabeça')
	golpe.call(54, 90)
	mundo.showMobHit(54, sessao.playerName, 70, WorldChannel.Hit.NORMAL, 1000)
	mundo.showMobDeath(54)
	nasce.call(55, {'furious': true})
	checa(memoria.infoOf(55).maxHp == 90 and memoria.infoOf(52).maxHp == 26 and memoria.infoOf(52).maxDamage < 70, 'e não muda a estimativa do comum')
	mundo.showMobDeath(55)
	mundo.showMobDeath(52)


func _physics_process(_delta: float) -> void:
	sessao.passar()


func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)


## Aperta e solta a tecla (pela posição: o + é a do =), ou só uma das [param partes].
func apertar(tecla: Key, partes: Array[bool] = [true, false]) -> void:
	for pressionada in partes:
		var evento := InputEventKey.new()
		evento.physical_keycode = tecla
		evento.pressed = pressionada
		get_viewport().push_input(evento)


## Aperta e solta o mouse no [param botao] (ou só uma das [param partes]).
func clicar(botao: Button, partes: Array[bool] = [true, false]) -> void:
	clicarEm(botao.get_global_rect().get_center(), partes)


func clicarEm(ponto: Vector2, partes: Array[bool] = [true, false]) -> void:
	for pressionado in partes:
		var evento := InputEventMouseButton.new()
		evento.button_index = MOUSE_BUTTON_LEFT
		evento.pressed = pressionado
		evento.position = ponto
		evento.global_position = evento.position
		get_viewport().push_input(evento, true)


func quadros(n: int) -> void:
	for i in n: await get_tree().physics_frame


## Passa as falas até a página abrir.
func lerAtePagina() -> void:
	for i in 100:
		if cliente.pageBox.visible: break
		await quadros(3)
		cliente.dialogBox._onAdvanceInput()


## Espera a [param condicao] por até [param prazo] segundos. Devolve se ela veio.
func ate(condicao: Callable, prazo := 5.0) -> bool:
	var fim := Time.get_ticks_msec() + int(prazo * 1000)
	while not condicao.call():
		if Time.get_ticks_msec() > fim: return false
		await get_tree().physics_frame
	return true
