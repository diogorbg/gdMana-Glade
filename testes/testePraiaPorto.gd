extends Node2D
## Abre o mapa 007 (Praia do Porto) do TMW-BR pelo TmxMap, com o jogador
## andando e colidindo e os NPCs do mapa. As ações move_* do projeto (setas,
## WASD, direcional ou analógico do controle) andam, o clique num NPC conversa
## com ele, a roda dá zoom, o 0 volta para o zoom 1 e o F11 (ou o botão) liga a
## tela cheia com zoom 4x.
##
## Sem mouse, a ação interact (A do controle, Enter ou Espaço) fala com o NPC
## destacado: o mais perto da frente do jogador, até ALCANCE. Na conversa, o
## direcional escolhe a opção e o A (que também está na ui_accept) avança.
##
## Os NPCs são os do servidor (server/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn,
## um Map do gdMana com o jogador p1): para cada ScriptNode com aparência, a cena
## cria um TmwNpc (só o visual e o clique) no tile dele, que some e aparece
## junto com o ScriptNode (disableNpc/enableNpc). A conversa vai para a
## DialogBox pelo UiChannel, e o jogador não anda enquanto ela está aberta.
##
## Os monstros vêm do _mobs.txt do mapa: o servidorMonstros.gd faz o papel do
## servidor (spawn e passeio aleatório do tmwa), e cada um é um TmwMob.
##
## Warps: o servidor tem os mapas 007 e 007-4 (Vila dos Pescadores, o interior
## das casas), irmãos em Servidor, com os warps (WarpNode) dos _warps.txt. A
## cada tile novo do jogador, a cena avisa o servidor (p1.moveTo), que decide
## se é um warp. No sinal p1.warped, a cena troca o .tmx, os NPCs e os
## monstros pelos do mapa em que o p1 está agora (client/tmwBr/maps/<id>.tmx
## e o _mobs.txt ao lado da cena do Map). O jogador começa no p1.cell, na
## frente do hospital.

const ServidorMonstros := preload("res://testes/servidorMonstros.gd")
const TMX := 'res://client/tmwBr/maps/%s.tmx'
## A cena montada pelo client/tmwBr/bakeTmx.gd (ver usarCena).
const CENA := 'res://client/tmwBr/maps/%s.tscn'

## Carrega o mapa pela cena montada (CENA), se ela existe; desligado, monta
## na hora pelo .tmx (TMX). Para comparar o tempo da troca de mapa.
@export var usarCena := true
const ZOOM_MIN := 0.125
const ZOOM_MAX := 8.0
const ZOOM_TELA_CHEIA := 4.0
## Distância máxima (do pé do jogador ao do NPC) para falar sem o mouse: 2 tiles.
const ALCANCE := 64.0
## O ponto que decide o NPC mais perto fica esta distância à frente do jogador,
## para preferir quem está na frente a quem está atrás.
const FRENTE := 24.0

@onready var mapa: TmxMap = $Mapa
@onready var jogador: CharacterBody2D = $Jogador
@onready var camera: Camera2D = $Jogador/Camera2D
@onready var p1: PlayerServer = $"Servidor/007/p1"
@onready var box: DialogBox = $Interface/DialogBox
@onready var info: Label = $Interface/Info
@onready var botaoTelaCheia: CheckButton = $Interface/TelaCheia

## O mapa do servidor que está na tela (o do p1).
var servidor: Map
## Zoom da janela, para voltar a ele quando sai da tela cheia.
var zoomJanela := Vector2.ONE
## Os NPCs criados por _criarNpcs.
var npcs: Array[TmwNpc] = []
## O NPC destacado, com quem a ação interact fala (null = ninguém perto).
var alvo: TmwNpc
## O servidor de monstros do mapa da tela (um por mapa).
var monstros: ServidorMonstros


func _ready() -> void:
	botaoTelaCheia.toggled.connect(_telaCheia)
	p1.channel = UiChannel.new(box)
	p1.lang = TranslationServer.get_locale()
	p1.warped.connect(_teleportado)
	_carregar(p1.get_parent() as Map)
	_porJogador(p1.cell)


func _physics_process(_delta: float) -> void:
	jogador.podeAndar = _livre()
	_destacar(_npcAlvo() if _livre() else null)
	# o servidor decide se o tile é de um warp (e aí chama o _teleportado)
	if _livre():
		p1.moveTo(mapa.cellAt(jogador.position))


## Mostra o mapa do servidor [param map]: o .tmx dele, os NPCs e os monstros.
func _carregar(map: Map) -> void:
	_limparNpcs()
	if monstros:
		monstros.queue_free()
	# o jogador está na fringe, que sai junto com o mapa antigo
	if jogador.get_parent() != self:
		jogador.reparent(self, false)
	servidor = map
	var pelaCena := usarCena and ResourceLoader.exists(CENA % map.name)
	if pelaCena:
		mapa.loadScene(CENA % map.name)
	else:
		mapa.loadTmx(TMX % map.name)
	var tamanho := mapa.mapSize * mapa.tileSize
	camera.limit_right = tamanho.x
	camera.limit_bottom = tamanho.y
	mapa.addBeing(jogador)

	var quantos := _criarNpcs()
	monstros = ServidorMonstros.new()
	monstros.name = 'Monstros'
	add_child(monstros)
	var quantosMonstros := monstros.iniciar(mapa, map.scene_file_path.get_base_dir().path_join('_mobs.txt'))

	print('mapa %s: %s, %dx%d tiles, %d NPCs com sprite de %d, %d monstros' % [map.name, mapa.properties.get('name', '?'),
			mapa.mapSize.x, mapa.mapSize.y, quantos, servidor.npcs.size(), quantosMonstros])
	info.text = '%s (%s, %s)\nsetas/WASD/controle: andar · clique ou A/Enter/Espaço: falar · roda: zoom · 0: zoom 1 · F11: tela cheia' % [
			mapa.properties.get('name', '?'), mapa.tmxPath.get_file(), 'cena montada' if pelaCena else 'montado na hora']


## Põe o jogador no tile [param cell] (ou no livre mais perto dele).
func _porJogador(cell: Vector2i) -> void:
	jogador.position = mapa.cellCenter(_livreMaisPerto(cell))
	camera.reset_smoothing()


## O servidor levou o p1 (warp de tile ou do script de um NPC).
func _teleportado(map: Map, cell: Vector2i) -> void:
	if map != servidor:
		_carregar(map)
	_porJogador(cell)


## O NPC visível mais perto do ponto à frente do jogador, até ALCANCE dele.
func _npcAlvo() -> TmwNpc:
	var ponto: Vector2 = jogador.position + jogador.frente() * FRENTE
	var melhor: TmwNpc = null
	var melhorDist := INF
	for npc in npcs:
		if not npc.is_visible_in_tree() or jogador.position.distance_to(npc.position) > ALCANCE:
			continue
		var dist := ponto.distance_squared_to(npc.position)
		if dist < melhorDist:
			melhor = npc
			melhorDist = dist
	return melhor


func _destacar(npc: TmwNpc) -> void:
	if npc == alvo:
		return
	if alvo:
		alvo.highlighted = false
	alvo = npc
	if alvo:
		alvo.highlighted = true


## Um TmwNpc por ScriptNode do servidor que tem sprite. Devolve quantos.
func _criarNpcs() -> int:
	for node in servidor.get_children():
		if node is not ScriptNode:
			continue
		var npc := TmwNpc.new()
		npc.sprite = node.sprite
		if not npc.hasSprite():
			npc.free()  # gatilhos (#regras) e warps não aparecem
			continue
		npc.name = node.name
		npc.npcId = node.name
		npc.displayName = node.npc.name
		npc.position = mapa.cellCenter(mapa.cellAt(node.position))
		npc.visible = node.visible
		mapa.addBeing(npc)
		npc.clicked.connect(_falar)
		node.visibility_changed.connect(_sincronizar.bind(node, npc))
		npcs.append(npc)
	return npcs.size()


func _sincronizar(node: ScriptNode, npc: TmwNpc) -> void:
	npc.visible = node.visible


## Tira os NPCs do mapa da tela e as ligações deles com os ScriptNode.
func _limparNpcs() -> void:
	_destacar(null)
	for npc in npcs:
		npc.queue_free()
	npcs.clear()
	if not servidor:
		return
	for node in servidor.get_children():
		if node is not ScriptNode:
			continue
		for conexao in node.visibility_changed.get_connections():
			if conexao.callable.get_object() == self:
				node.visibility_changed.disconnect(conexao.callable)


func _livre() -> bool:
	return not p1.currentNpc and not box.visible


func _falar(npc: TmwNpc) -> void:
	if not _livre():
		return
	jogador.olharPara(npc.position)
	await p1.talkNpc(npc.npcId)


func _unhandled_input(event: InputEvent) -> void:
	# a DialogBox recebe antes (é filha) e consome a ui_accept enquanto aberta
	if event.is_action_pressed('interact') and alvo and _livre():
		get_viewport().set_input_as_handled()
		@warning_ignore("missing_await")
		_falar(alvo)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * (2.0 if event.ctrl_pressed else 1.25)).clampf(ZOOM_MIN, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom * (0.5 if event.ctrl_pressed else 0.8)).clampf(ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_KP_0:
				camera.zoom = Vector2.ONE
			KEY_F11:
				_telaCheia(not _estaEmTelaCheia())
			KEY_ESCAPE when _estaEmTelaCheia():
				_telaCheia(false)


## Liga ou desliga a tela cheia. Na tela cheia, o zoom vai para 4x; ao sair,
## volta ao zoom de antes.
func _telaCheia(ligar: bool) -> void:
	botaoTelaCheia.set_pressed_no_signal(ligar)
	if ligar == _estaEmTelaCheia():
		return
	if ligar:
		zoomJanela = camera.zoom
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		camera.zoom = Vector2.ONE * ZOOM_TELA_CHEIA
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		camera.zoom = zoomJanela


func _estaEmTelaCheia() -> bool:
	var modo := DisplayServer.window_get_mode()
	return modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## O tile sem parede mais perto de [param cell] (procura em quadrados crescentes).
func _livreMaisPerto(cell: Vector2i) -> Vector2i:
	for raio in 20:
		for y in range(-raio, raio + 1):
			for x in range(-raio, raio + 1):
				var c := cell + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == raio and not mapa.isWall(c):
					return c
	return cell
