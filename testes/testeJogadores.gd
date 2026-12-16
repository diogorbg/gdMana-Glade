extends Node2D
## Os outros jogadores na tela: a Bia (só no servidor) entra, anda, se veste,
## senta, luta, vira monstro, morre e troca de mapa, e o cliente do Ivo confere o
## que aparece. No headless, termina com "N verificação(ões) ok" ou as falhas, e
## sai sozinha. No editor, depois do roteiro a Bia fica passeando, e dá para
## andar com o Ivo ao lado dela. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeJogadores.tscn

const Item := Enums.Item
const VERME := 1002
const IGNORADOS := 'user://teste-ignorados.cfg'
## Um lugar do 007 sem paredes em volta, longe dos NPCs e dos warps.
const CAMPO := Vector2i(117, 84)

@onready var cliente: TmwClient = $Cliente
@onready var praia: Map = $"Servidor/007"
@onready var vila: Map = $"Servidor/007-4"

var ivo: PlayerServer
var bia: PlayerServer
## O que a Bia vê.
var vistaBia := WorldView.new()
var falhas := PackedStringArray()
var verificacoes := 0


func _ready() -> void:
	TranslationServer.set_locale('pt_BR')
	cliente.shortcutsFile = ''
	cliente.mobsFile = ''
	DirAccess.remove_absolute(IGNORADOS)
	cliente.ignoredFile = IGNORADOS
	cliente.windowsFile = ''
	cliente.optionsFile = ''
	for mob: Mob in praia.mobs.values():
		if Map.distance(mob.cell, CAMPO) < 25: mob.remove()
		mob.set_process(false)
	ivo = _jogador('Ivo', CAMPO, PlayerServer.Sex.MALE)
	praia.add_child(ivo)
	bia = _jogador('Bia', CAMPO + Vector2i(3, 0), PlayerServer.Sex.FEMALE)
	for item: Item in [Item.saiaAlgodao, Item.adaga, Item.chapeuDesertoVerde, Item.arcoFloresta]: bia.addItem(item)
	bia.addItem(Item.flecha, 100)
	bia.setLook(PlayerServer.Look.HAIR, 5)
	bia.setLook(PlayerServer.Look.HAIR_COLOR, 3)
	praia.add_child(bia)
	bia.world = vistaBia
	bia.equip(Item.saiaAlgodao)
	cliente.enter(LocalSession.new(ivo))
	await quadros(3)

	_entrada()
	await _conversar()
	await _andar()
	await _emPixels()
	_vestir()
	await _sentar()
	await _lutar()
	await _forma()
	await _morte()
	await _mapas()
	DirAccess.remove_absolute(IGNORADOS)

	print()
	if falhas.is_empty(): print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else: print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	if DisplayServer.get_name() != 'headless':
		@warning_ignore("missing_await")
		_passear()
		return
	cliente.queue_free()
	$Servidor.queue_free()
	await quadros(2)
	get_tree().quit(1 if falhas else 0)


func _jogador(nome: String, tile: Vector2i, sexo: PlayerServer.Sex) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nome
	p.playerName = nome
	p.sex = sexo
	p.baseLevel = 50
	p.dexterity = 60
	p.cell = tile
	return p


# --- O roteiro --------------------------------------------------------------

func _entrada() -> void:
	print('== Entrada ==')
	var dela := naTela()
	checa(cliente.world.players.keys() == ['Bia'], 'quem já estava no mapa aparece, e o próprio jogador, não %s' % [cliente.world.players.keys()])
	checa(dela != null and tileDe(dela) == bia.cell and dela.displayName == 'Bia', 'no tile dela, com o nome')
	var visual := dela.avatar
	checa(visual.gender == 'female' and visual.hairStyle == 5 and visual.hairColor == 3 and Item.saiaAlgodao in visual._items.values(),
			'com o gênero, o cabelo e a roupa')
	checa(vistaBia.players.keys() == ['Ivo'] and vistaBia.players.Ivo.cell == CAMPO and not vistaBia.players.Ivo.female, 'e ela vê o Ivo')
	cliente.control.select(dela.model)
	checa(dela.model.selected and not (cliente.get_node('Interface/MobPanel') as Control).visible, 'dá para selecioná-la')


## A janela do jogador selecionado, o menu dela e a fala sobre a cabeça.
func _conversar() -> void:
	print('== Conversar ==')
	const Choice := GladePlayerPanel.Choice
	var dela := naTela()
	var painel := cliente.playerPanel
	var memoria := cliente.playerMemory
	var chat := cliente.chat
	var menu := painel._menu.get_popup()
	var opcoes := func() -> Array: return range(menu.item_count).map(func(i: int) -> String: return menu.get_item_text(i))
	var escolher := func(opcao: int) -> void: menu.id_pressed.emit(opcao)
	var ditas := func(canal: String) -> Array: return chat._logs.get(canal, []).map(func(m: Dictionary) -> String: return m.text)
	await quadros(2)
	checa(painel.visible and painel._name.text == 'Bia' and not painel._state.visible, 'a janela dela abre, com o nome')
	cliente.mobPanel.show()
	await quadros(2)
	checa(painel.get_global_rect().position.y == cliente.mobPanel.get_global_rect().position.y
			and painel.size.x <= cliente.mobPanel.size.x, 'no lugar da do monstro %s' % painel.get_global_rect())
	cliente.mobPanel.hide()
	checa(opcoes.call() == ['Conversar', 'Calar', 'Ignorar'], 'com o menu %s' % [opcoes.call()])
	painel._menu.show_popup()
	checa(menu.visible, 'que o [...] abre')
	menu.hide()

	bia.chat('', 'oi')
	checa(dela._speech.visible and dela._speech.text == 'oi' and ditas.call('') == ['oi'], 'a fala dela aparece sobre a cabeça e no chat')
	await quadros(2)
	var uma := dela._speech.get_rect()
	bia.chat('', 'uma fala bem comprida '.repeat(10))
	await quadros(2)
	var varias := dela._speech.get_rect()
	checa(varias.size.x == uma.size.x and varias.size.y >= uma.size.y * 3 and absf(varias.end.y - uma.end.y) < 1, 'a comprida quebra em linhas, para cima (%s, %s)' % [uma, varias])
	bia.chat('', 'curta')
	await quadros(2)
	checa(dela._speech.get_rect() == uma, 'e a curta volta ao lugar %s' % dela._speech.get_rect())
	ivo.chat('', 'olá')
	checa(cliente.player._speech.visible and cliente.player._speech.text == 'olá', 'a do próprio Ivo também')
	bia.chat('#world', 'alguém?')
	checa(dela._speech.text == 'curta' and 'alguém?' in ditas.call('#world'), 'a do #world, só no chat')
	checa(await ate(func() -> bool: return not dela._speech.visible), 'e ela some sozinha')

	escolher.call(Choice.WHISPER)
	checa(chat.isOpen() and chat._channel == '@Bia', 'Conversar abre a particular com ela')
	chat.close()
	chat._closeTab(chat._channels.find('@Bia'))

	bia._chatResetAt = 0
	escolher.call(Choice.MUTE)
	checa(memoria.isMuted('Bia') and painel._state.text == 'Calado até você sair do jogo' and opcoes.call() == ['Conversar', 'Voltar a ouvir', 'Ignorar'], 'Calar: a janela diz (%s)' % [opcoes.call()])
	checa(menu.is_item_disabled(0), 'e não dá para conversar sem ouvir a resposta')
	for canal: String in ['', '#world', '@Ivo']: bia.chat(canal, 'calada')
	checa(not dela._speech.visible and not chat._logs.values().any(func(m: Array) -> bool: return m.any(func(d: Dictionary) -> bool: return d.text == 'calada'))
			and '@Bia' not in chat._channels, 'e nada do que ela fala aparece')
	checa(not FileAccess.file_exists(IGNORADOS), 'calar não é salvo')
	escolher.call(Choice.MUTE)
	bia._chatResetAt = 0
	bia.chat('', 'voltei')
	checa(not painel._state.visible and dela._speech.visible and ditas.call('')[-1] == 'voltei', 'até voltar a ouvir')
	dela._speech.hide()

	escolher.call(Choice.MUTE)
	escolher.call(Choice.IGNORE)
	checa(memoria.isIgnored('Bia') and painel._state.text == 'Ignorado' and opcoes.call()[2] == 'Deixar de ignorar' and menu.is_item_disabled(1), 'Ignorar: a janela diz (%s)' % [opcoes.call()])
	bia.chat('', 'ignorada')
	checa(not dela._speech.visible and 'ignorada' not in ditas.call(''), 'e a fala não aparece')
	var outra := GladePlayerMemory.new() # como ao abrir o cliente de novo
	outra.savePath = IGNORADOS
	outra._session = cliente.session
	outra._load()
	checa(outra.isIgnored('Bia') and not outra.isMuted('Bia'), 'salvo: o cliente aberto de novo lembra')
	outra.free()
	escolher.call(Choice.IGNORE)
	checa(not memoria.isSilenced('Bia') and not painel._state.visible, 'e dá para desfazer')
	cliente.control.select(null)
	checa(not painel.visible, 'sem seleção, a janela some')
	cliente.control.select(dela.model)
	ivo._chatResetAt = 0
	bia._chatResetAt = 0


func _andar() -> void:
	print('== Andar ==')
	var dela := naTela()
	var acoes := {}
	var longe := [0.0]
	var olhar := func() -> void:
		acoes[dela.avatar.body.action] = true
		longe[0] = maxf(longe[0], dela.position.distance_to(cliente.map.cellCenter(bia.cell)))
	await andar(bia, [Vector2i.RIGHT])
	get_tree().process_frame.connect(olhar)
	await andar(bia, [Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN, Vector2i.ONE, Vector2i.ONE, Vector2i.LEFT])
	get_tree().process_frame.disconnect(olhar)
	checa(acoes.keys() == ['walk'], 'anda sem parar entre um tile e outro %s' % [acoes.keys()])
	checa(longe[0] <= 64.0, 'sem ficar para trás (até %.0f pixels)' % longe[0])
	checa(await ate(func() -> bool: return dela.position == cliente.map.cellCenter(bia.cell)), 'até o centro do tile dela')
	checa(dela.avatar.direction == 'left', 'virada para onde andou (%s)' % dela.avatar.direction)
	checa(await ate(func() -> bool: return dela.avatar.body.action == 'stand'), 'e fica de pé')
	# a rede atrasou: vários tiles de uma vez
	var inicio := Time.get_ticks_msec()
	for i in 6: bia.moveTo(bia.cell + Vector2i.LEFT)
	checa(await ate(func() -> bool: return tileDe(dela) == bia.cell) and Time.get_ticks_msec() - inicio < 1200,
			'atrasada, anda mais rápido (%d ms para 6 tiles)' % (Time.get_ticks_msec() - inicio))
	bia.warp('007', CAMPO.x + 3, CAMPO.y)
	checa(tileDe(dela) == bia.cell and naTela() == dela, 'o warp no mesmo mapa a põe no tile, sem andar')
	checa(dela.model.selected, 'e ela continua selecionada')
	ivo.moveTo(CAMPO + Vector2i.UP)
	checa(vistaBia.players.Ivo.cell == ivo.cell, 'o Ivo também anda para ela')


## O movimento em pixels (setMotion): a Bia anda fora do centro dos tiles, e o
## cliente do Ivo avisa o dele.
func _emPixels() -> void:
	print('== Em pixels ==')
	var dela := naTela()
	var tiles := []
	var anotar := func(_quem: String, tile: Vector2i) -> void: tiles.append(tile)
	cliente.view.playerMoved.connect(anotar)
	var inicio := bia.point
	var passo := Vector2(TmwOtherPlayer.SPEED, 0)
	bia.setMotion(inicio, passo, 0)
	await quadros(8)
	checa(dela.position.x > inicio.x + 5 and dela.avatar.direction == 'right' and dela.avatar.body.action == 'walk', 'ela anda antes de trocar de tile (%s)' % (dela.position - inicio))
	var fim := inicio + Vector2(40, 5)
	bia.moveTo(MapGrid.cellOf(fim))
	checa(tiles.is_empty() and bia.cell == MapGrid.cellOf(fim), 'e o tile novo não é avisado à parte')
	bia.setMotion(fim, Vector2.ZERO, 270)
	await segundos(0.6)
	checa(dela.position.is_equal_approx(fim) and dela.avatar.body.action == 'stand', 'para no ponto exato, e não no centro do tile (%s)' % (dela.position - fim))
	checa(dela.avatar.direction == 'up', 'virada para onde ele disse')
	bia.setMotion(fim, Vector2.ZERO, 180)
	checa(dela.avatar.direction == 'left' and cliente.view.players.Bia.angle == 180, 'e se vira parada')
	ivo.warp('007-4', 100, 29)
	await naTelaDoMapa('007-4')
	ivo.warp('007', CAMPO.x, CAMPO.y)
	await naTelaDoMapa('007')
	dela = naTela()
	checa(dela.position.is_equal_approx(fim) and dela.avatar.direction == 'left', 'quem chega depois a vê no ponto e virada')

	# sem avisos novos, ela não anda para sempre
	bia.setMotion(fim, passo, 0)
	await segundos(TmwOtherPlayer.MAX_AHEAD + 0.3)
	var longe := dela.position.x - fim.x
	checa(longe > 60 and longe < 160 and dela.avatar.body.action == 'stand', 'sem avisos, para sozinha (%.0f pixels)' % longe)
	bia.setMotion(fim + Vector2(500, 0), passo, 0)
	checa(bia.velocity == Vector2.ZERO and bia.point == MapGrid.centerOf(bia.cell) and cliente.view.players.Bia.point == bia.point, 'o ponto longe do tile é recusado')
	bia.setMotion(Vector2(NAN, INF), passo, 0)
	checa(bia.point == MapGrid.centerOf(bia.cell), 'e o que não é número também')
	bia.setMotion(bia.point, passo * 100, 0)
	checa(bia.velocity.length() <= PlayerServer.MAX_SPEED + 0.01, 'a velocidade tem limite')
	for i in 4: bia.moveTo(bia.cell + Vector2i.DOWN)
	checa(bia.velocity == Vector2.ZERO and tiles.back() == bia.cell, 'e quem vai longe sem avisar o movimento é visto no tile')
	cliente.view.playerMoved.disconnect(anotar)
	await _naParede()
	_comAtraso()
	await _passos()

	# o cliente do Ivo
	var avisos: Array[Dictionary] = []
	var ouvir := func(_quem: String, ponto: Vector2, velocidade: Vector2, graus: int) -> void:
		avisos.append({'ponto': ponto, 'velocidade': velocidade, 'graus': graus, 'ms': Time.get_ticks_msec()})
	vistaBia.playerMotionChanged.connect(ouvir)
	var jogador := cliente.player
	await segundos(0.2)
	avisos.clear()
	Input.action_press('move_right')
	await quadros(4)
	checa(avisos.size() == 1 and avisos[0].velocidade.x > 200 and avisos[0].graus == 0, 'o cliente avisa ao começar a andar (%s)' % [avisos])
	await segundos(1.0)
	checa(avisos.size() in [4, 5, 6], 'em linha reta, uns 4 avisos por segundo (%d)' % avisos.size())
	checa(ivo.velocity != Vector2.ZERO and vistaBia.players.Ivo.cell == MapGrid.cellOf(ivo.point), 'e o servidor sabe que ele anda')
	Input.action_release('move_right')
	await quadros(4)
	checa(avisos.back().velocidade == Vector2.ZERO and vistaBia.players.Ivo.point == jogador.position, 'a parada sai na hora, no ponto exato')
	checa(vistaBia.players.Ivo.cell == ivo.cell, 'no tile do servidor')
	await segundos(0.2)
	jogador.avatar.turn(Vector2.UP)
	await quadros(3)
	checa(avisos.back().graus == 270 and ivo.angle == 270, 'e virar parado também é avisado')
	avisos.clear()
	await segundos(0.5)
	checa(avisos.is_empty(), 'parado, não avisa nada')
	vistaBia.playerMotionChanged.disconnect(ouvir)
	bia.warp('007', CAMPO.x + 3, CAMPO.y)
	ivo.warp('007', CAMPO.x, CAMPO.y)
	await quadros(3)


## O movimento adiantado não entra na parede (uma perto do Ivo, que precisa vê-la).
func _naParede() -> void:
	var grade := praia.grid
	var tile := MapGrid.NO_CELL
	for i in grade.cells.size():
		@warning_ignore("integer_division")
		var c := Vector2i(i % grade.size.x, i / grade.size.x)
		if grade.isWall(c) and not grade.isWall(c + Vector2i.LEFT) and not praia.touchAt(c + Vector2i.LEFT) and Map.distance(c, CAMPO) <= Map.AREA_SIZE:
			tile = c + Vector2i.LEFT
			break
	bia.warp('007', tile.x, tile.y)
	bia.setMotion(bia.point, Vector2(TmwOtherPlayer.SPEED, 0), 0)
	await segundos(0.4)
	checa(tileDe(naTela()) == tile, 'a parede a segura no tile %s' % tile)
	bia.setMotion(MapGrid.centerOf(tile + Vector2i.RIGHT), Vector2.ZERO, 0)
	checa(bia.point == MapGrid.centerOf(tile), 'e o ponto na parede é recusado')


## O servidor confere cada passo, e o recusado leva o jogador de volta.
func _passos() -> void:
	var correcoes := []
	var anotar := func(tile: Vector2i) -> void: correcoes.append(tile)
	vistaBia.positionFixed.connect(anotar)
	var inicio := CAMPO + Vector2i(3, 0)
	var tenta := func(de: Vector2i, para: Vector2i) -> bool:
		bia.cell = de
		correcoes.clear()
		bia.moveTo(para)
		return bia.cell == para and correcoes.is_empty()
	await segundos(1.2)
	checa(tenta.call(inicio, inicio + Vector2i.ONE), 'um passo na diagonal vale')
	checa(not tenta.call(inicio, inicio + Vector2i(2, 0)) and correcoes == [inicio], 'dois tiles de uma vez, não, e ela volta')

	# a quina: de um tile livre para outro, com uma parede ao lado
	var grade := praia.grid
	var quina := MapGrid.NO_CELL
	for i in grade.cells.size():
		@warning_ignore("integer_division")
		var c := Vector2i(i % grade.size.x, i / grade.size.x)
		if not grade.isWall(c) and not grade.isWall(c + Vector2i.ONE) and grade.isWall(c + Vector2i.RIGHT) and not praia.touchAt(c + Vector2i.ONE):
			quina = c
			break
	checa(quina != MapGrid.NO_CELL and not tenta.call(quina, quina + Vector2i.ONE), 'cortar a quina da parede, não')
	checa(not tenta.call(quina, quina + Vector2i.RIGHT) and correcoes == [quina], 'nem entrar nela')

	# a velocidade: em linha reta, em qualquer ângulo e fora do centro dos tiles
	for angulo: float in [0.0, 22.5, 45.0, 70.0]:
		checa(_recusas(angulo, 1.0) == 0, 'a %.1f graus, na velocidade certa, nenhum passo é recusado' % angulo)
		checa(_recusas(angulo, 1.3) > 0, 'e 30% mais rápido, são')
	bia._walkCredit = 0.0
	bia._movedAt = Time.get_ticks_msec()
	bia.cell = inicio
	bia._cellBefore = MapGrid.NO_CELL
	correcoes.clear()
	for i in 30: bia.moveTo(bia.cell + Vector2i.LEFT)
	checa(bia.cell.x >= inicio.x - 1 and not correcoes.is_empty(), 'sem saldo, ela não corre')
	await segundos(0.2)
	checa(tenta.call(inicio, inicio + Vector2i.LEFT), 'e volta a andar logo depois')
	bia._walkCredit = PlayerServer.WALK_CREDIT
	bia._straightStep = Vector2i.ZERO
	for i in 40: bia.moveTo(inicio + (Vector2i.LEFT if i % 2 else Vector2i.ZERO))
	checa(bia.cell == inicio + Vector2i.LEFT and bia._walkCredit > 600, 'ir e voltar na borda do tile não gasta o saldo (%.0f)' % bia._walkCredit)
	vistaBia.positionFixed.disconnect(anotar)

	# o cliente volta ao tile do servidor
	var jogador := cliente.player
	ivo.warp('007', CAMPO.x, CAMPO.y)
	await quadros(3)
	cliente.control.walkTo(CAMPO + Vector2i(4, 0))
	jogador.position = cliente.map.cellCenter(CAMPO + Vector2i(3, 0))
	await quadros(3)
	checa(ivo.cell == CAMPO and jogador.position == cliente.map.cellCenter(CAMPO) and not jogador.isFollowingPath(), 'o cliente que salta volta, e para (%s)' % [jogador.position / 32.0])
	Input.action_press('move_right')
	await segundos(0.5)
	Input.action_release('move_right')
	await quadros(3)
	checa(ivo.cell.x >= CAMPO.x + 2 and cliente.map.cellAt(jogador.position) == ivo.cell, 'e dali anda de novo')


## Quantos passos são recusados a quem anda 60 s em linha reta, em pixels, a
## [param vezes] a velocidade do jogador. Sem mapa, e com o relógio adiantado.
func _recusas(graus: float, vezes: float) -> int:
	var p := PlayerServer.new()
	p.playerName = 'Reta'
	p.hp = 1
	var recusas := 0
	var ponto := Vector2(5, 11)
	var passo := Vector2.from_angle(deg_to_rad(graus)) * cliente.player.speed * vezes / 60.0
	for i in 60 * 60:
		p._movedAt -= 16 if i % 3 else 18  # 1/60 s, em ms inteiros
		ponto += passo
		var tile := MapGrid.cellOf(ponto)
		if tile == p.cell: continue
		p.moveTo(tile)
		if p.cell != tile:
			recusas += 1
			p.cell = tile
	p.free()
	return recusas


## A parada que chega atrasada (a rede oscilou) não o puxa para trás.
func _comAtraso() -> void:
	const QUADRO := 1.0 / 60.0
	var passo := Vector2(TmwOtherPlayer.SPEED, 0)
	var fim := passo * 0.5
	for atraso: float in [0.0, 0.08, 0.15, 0.4]:
		var outro := TmwOtherPlayer.new()
		outro.setMotion(Vector2.ZERO, passo, 0)
		var visto := {'recuo': 0.0, 'x': 0.0}  # a lambda copia o que não é referência
		var andar := func(tempo: float) -> void:
			for i in roundi(tempo / QUADRO):
				outro._followMotion(QUADRO)
				visto.recuo = maxf(visto.recuo, visto.x - outro.position.x)
				visto.x = outro.position.x
		andar.call(0.5)
		outro.setMotion(fim, Vector2.ZERO, 0) if atraso == 0.0 else outro.setMotion(fim, passo, 0)
		andar.call(atraso)
		outro.setMotion(fim, Vector2.ZERO, 0)
		andar.call(0.5)
		var sobra := outro.position.x - fim.x
		if atraso < TmwOtherPlayer.DELAY:
			checa(visto.recuo == 0.0 and absf(sobra) < 0.01, 'a parada %d ms atrasada: no ponto exato, sem recuar' % (atraso * 1000))
		elif sobra > 0.0:
			outro.setMotion(fim, Vector2.ZERO, 90)
			andar.call(0.2)
			checa(visto.recuo == 0.0 and sobra <= TmwOtherPlayer.OVERSHOOT and outro.position.x - fim.x == sobra, 'a %d ms: passa %.0f pixels e fica, mesmo se virando' % [atraso * 1000, sobra])
		else:
			checa(visto.recuo > 0.0 and absf(sobra) < 0.01, 'a %d ms: foi longe, e volta ao ponto' % (atraso * 1000))
		outro.free()


func _vestir() -> void:
	print('== Vestir ==')
	var visual := naTela().avatar
	bia.equip(Item.chapeuDesertoVerde)
	checa(visual._items.get(ItemRes.Loc.HEAD) == Item.chapeuDesertoVerde, 'o chapéu posto aparece')
	bia.unequip(Item.chapeuDesertoVerde)
	checa(ItemRes.Loc.HEAD not in visual._items and ItemRes.Loc.HEAD not in cliente.view.players.Bia.equipment, 'e o tirado some')
	bia.setLook(PlayerServer.Look.HAIR_COLOR, 7)
	checa(visual.hairColor == 7 and cliente.view.players.Bia.vars.hairColor == 7, 'a cor do cabelo muda')
	Registry.declareVar('segredo', Registry.VarScope.OWNER, 0)
	var avisos := []
	var ouvir := func(_quem: String, nome: String, _valor: Variant) -> void: avisos.append(nome)
	cliente.view.playerVarChanged.connect(ouvir)
	bia.setVar('segredo', 9)
	bia.warp('007', bia.cell.x, bia.cell.y)
	checa(avisos.is_empty() and 'segredo' not in cliente.view.players.Bia.vars, 'a variável que não é pública não sai do servidor')
	cliente.view.playerVarChanged.disconnect(ouvir)
	Registry.playerVars.erase('segredo')
	bia.vars.erase('segredo')


func _sentar() -> void:
	print('== Sentar ==')
	var corpo := naTela().avatar.body
	bia.sit()
	checa(await ate(func() -> bool: return corpo.action == 'sit'), 'ela senta')
	await andar(bia, [Vector2i.DOWN])
	checa(corpo.action == 'walk', 'e andar a levanta')
	checa(await ate(func() -> bool: return corpo.action == 'stand'), 'de pé')


func _lutar() -> void:
	print('== Lutar ==')
	var dela := naTela()
	bia.equip(Item.adaga)
	var mob := verme(bia.cell + Vector2i.RIGHT)
	mob.status.hp = 100000
	var golpes := [0]
	var contar := func(_p: PlayerServer, _id: int, _dano: int, _hit: Battle.Hit, _ms: int) -> void: golpes[0] += 1
	praia.playerHitMob.connect(contar)
	bia.attack(mob.id)
	checa(await ate(func() -> bool: return dela.avatar.body.action == 'attack'), 'o golpe dela aparece')
	checa(dela.avatar.direction == 'right', 'virado para o monstro')
	checa(await ate(func() -> bool: return golpes[0] >= 3), 'e continua')
	checa(not cliente.world.isInBattle(), 'sem pôr o Ivo em batalha')
	var antes := numeros()
	mob.target = null
	praia.mobHitPlayer.emit(mob.id, bia, 3, Battle.Hit.NORMAL, 1000)
	checa(numeros() == antes + 1 and not cliente.world.isInBattle(), 'o golpe do monstro nela mostra o dano')
	mob.status.hp = 1
	var id := mob.id
	checa(await ate(func() -> bool: return not praia.getMob(id) and not cliente.world.mobs.has(id), 8.0), 'ela mata o monstro, e ele cai')
	await segundos(0.5)
	checa(not dela.avatar.isSwinging() and dela.avatar._nextAt == 0.0, 'e ela para de golpear')

	bia.equip(Item.arcoFloresta)
	bia.equip(Item.flecha)
	mob = verme(bia.cell + Vector2i(4, 0))
	mob.status.hp = 100000
	golpes[0] = 0
	bia.attack(mob.id)
	checa(await ate(func() -> bool: return not cliente.map.find_children('*', 'TmwMissile', true, false).is_empty()), 'com o arco, a flecha voa')
	var feitos: int = golpes[0]
	await ate(func() -> bool: return golpes[0] > feitos)
	# no instante do golpe, antes de a flecha sair
	bia.warp('007-4', 100, 29)
	checa(naTela() == null and cliente.control.selected == null, 'ela sai do mapa no meio do golpe, e da seleção')
	checa(not cliente.playerPanel.visible, 'e a janela dela fecha')
	checa(await ate(func() -> bool: return cliente.world._pendingHits.is_empty(), 1.5), 'e o dano da última flecha ainda aparece')
	praia.playerHitMob.disconnect(contar)
	mob.remove()
	bia.warp('007', CAMPO.x + 3, CAMPO.y)
	checa(naTela() != null and tileDe(naTela()) == bia.cell and Item.arcoFloresta in naTela().avatar._items.values(), 'e volta, com o arco')


func _forma() -> void:
	print('== Forma de monstro ==')
	var visual := naTela().avatar
	bia.monTransform(VERME, 60000)
	checa(visual.form == VERME and not visual.body.visible, 'ela vira o Verme')
	await andar(bia, [Vector2i.LEFT])
	checa(visual._sprites[0].action == 'walk', 'e anda como ele')
	bia.monTransformEnd()
	checa(visual.form == 0 and visual.body.visible, 'e volta')


func _morte() -> void:
	print('== Morte ==')
	var dela := naTela()
	bia.monTransform(VERME, 60000)
	bia.takeDamage(999999)
	checa(dela.avatar.dead and dela.avatar.form == 0 and dela.avatar.body.action == 'dead', 'ela morre, na forma dela, e fica deitada')
	await segundos(0.3)
	checa(dela.avatar.body.action == 'dead', 'sem se levantar')
	# quem chega depois já a vê morta
	ivo.warp('007-4', 100, 29)
	await naTelaDoMapa('007-4')
	checa(cliente.world.players.is_empty(), 'na vila, o Ivo não a vê')
	ivo.warp('007', CAMPO.x, CAMPO.y)
	await naTelaDoMapa('007')
	dela = naTela()
	checa(dela != null and dela.avatar.dead and dela.avatar.body.action == 'dead', 'de volta, ela ainda está deitada')
	bia.respawn()
	checa(not dela.avatar.dead and await ate(func() -> bool: return dela.avatar.body.action == 'stand'), 'e revive')


func _mapas() -> void:
	print('== Mapas ==')
	bia.warp('007-4', 102, 29)
	checa(naTela() == null and vistaBia.players.is_empty(), 'o warp a leva da tela, e o Ivo da dela')
	ivo.warp('007-4', 100, 29)
	await naTelaDoMapa('007-4')
	checa(naTela() != null and tileDe(naTela()) == bia.cell and vistaBia.players.keys() == ['Ivo'], 'na vila, os dois se veem de novo')
	bia.queue_free()
	await quadros(2)
	checa(naTela() == null and cliente.view.players.is_empty(), 'e quem sai do jogo some')
	bia = _jogador('Bia', Vector2i(102, 29), PlayerServer.Sex.FEMALE)
	vila.add_child(bia)
	checa(naTela() != null and tileDe(naTela()) == bia.cell, 'quem entra no jogo aparece')


## Para olhar no editor: ela passeia em volta, senta e troca de cabelo.
func _passear() -> void:
	while is_inside_tree():
		for lado: Vector2i in [Vector2i.RIGHT, Vector2i.ONE, Vector2i.LEFT, Vector2i(-1, -1)]:
			await andar(bia, [lado, lado, lado])
		bia.setLook(PlayerServer.Look.HAIR, randi_range(1, 8))
		await segundos(0.5)
		bia.sit()
		await segundos(2.0)


# --- Auxiliares -------------------------------------------------------------

## A Bia na tela do Ivo, ou null.
func naTela() -> TmwOtherPlayer:
	return cliente.world.players.get('Bia')


func tileDe(ser: TmwBeing) -> Vector2i:
	return cliente.world.cellOf(ser)


func naTelaDoMapa(id: String) -> void:
	await ate(func() -> bool: return cliente.world.mapId == id and cliente.control.isFree())


## Um Verme parado.
func verme(tile: Vector2i) -> Mob:
	var mob := praia.monster(tile.x, tile.y, VERME)[0]
	mob.set_process(false)
	return mob


## Quantos números de golpe estão no mapa.
func numeros() -> int:
	return cliente.map.find_children('*', 'TmwSplashText', true, false).filter(
			func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


## Anda como um cliente: avisa um tile por passo.
func andar(p: PlayerServer, passos: Array[Vector2i]) -> void:
	for passo in passos:
		p.moveTo(p.cell + passo)
		await segundos(0.15 * Vector2(passo).length())


func segundos(s: float) -> void:
	await get_tree().create_timer(s).timeout


func quadros(n: int) -> void:
	for i in n: await get_tree().physics_frame


## Espera a [param condicao] por até [param prazo] segundos. Devolve se ela veio.
func ate(condicao: Callable, prazo := 5.0) -> bool:
	var fim := Time.get_ticks_msec() + int(prazo * 1000)
	while not condicao.call():
		if Time.get_ticks_msec() > fim: return false
		await get_tree().physics_frame
	return true


func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)
