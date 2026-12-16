extends Node

## Teste da rede (NetSystem, NetState, NetWorld, NetDialog e NetChat): servidor e
## cliente locais (ENet em 127.0.0.1), na mesma cena (as RPCs precisam do mesmo
## NodePath nos dois lados).
##
## Servidor: abre a porta e instancia o mapa com os NPCs (testeRedeMapa.tscn).
## Cada cliente que entra vira um PlayerServer no mapa, com uma LocalSession.
## Cliente: a NetSession, com a DialogBox, a PageBox, as barras e o inventário, e
## um botão por NPC, com a lista que o servidor manda. Não roda script de NPC.
##
## Papel pelos argumentos (depois de "--"): --servidor ou --cliente, e
## --porta=N (e --sair-vazio, no servidor). Sem argumento, a cena mostra botões para escolher; headless
## sem argumento = servidor. No editor: Depurar > Personalizar Instâncias de
## Execução, 2 instâncias (uma com --servidor, outra com --cliente), F6.
##   godot --headless --path . res://testes/testeRede.tscn -- --servidor

const MAPA := 'res://testes/testeRedeMapa.tscn'
const ENDERECO := '127.0.0.1'
const PORTA := 6901
const MAX_JOGADORES := 8
const Item = Enums.Item

@onready var sistema: NetSystem = $sistema
@onready var net: NetDialog = $net
@onready var estado: NetState = $estado
@onready var mundo: NetWorld = $mundo
@onready var chat: NetChat = $chat
@onready var box: DialogBox = %dialogBox
@onready var pagina: PageBox = %pageBox
@onready var barras: GladeStatusBars = %barras
@onready var inventario: GladeInventory = %inventario
@onready var status: Label = %status
@onready var latencia: Label = %latencia
@onready var botoes: VBoxContainer = %botoes

var porta := PORTA
## '--servidor' ou '--cliente': no lugar dos argumentos (testeRedeLocal).
var papel := ''
## Servidor fecha quando o último jogador sai (para testes automáticos).
var sairVazio := false
## Só no servidor (carregado com load(): o cliente não compila os NPCs).
var mapa: Map
## Só no cliente.
var sessao: NetSession
var vista := WorldView.new()

func _ready() -> void:
	TmwClient.setupContent()
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	for arg in args:
		if arg.begins_with('--porta='): porta = arg.get_slice('=', 1).to_int()
	sairVazio = '--sair-vazio' in args
	if papel: args = [papel]
	if '--servidor' in args: _servidor()
	elif '--cliente' in args: _cliente()
	elif DisplayServer.get_name() == 'headless': _servidor()
	else:
		_status('Escolha o papel desta instância:')
		_botao('Servidor (porta %d)' % porta, _servidor)
		_botao('Cliente (%s:%d)' % [ENDERECO, porta], _cliente)

func _status(texto: String) -> void:
	status.text = texto
	print('[rede] ', texto)

func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE # o foco do teclado fica na caixa
	b.pressed.connect(acao)
	botoes.add_child(b)

func _limparBotoes() -> void:
	for b in botoes.get_children():
		botoes.remove_child(b)
		b.queue_free()

# --- servidor -------------------------------------------------------------

func _servidor() -> void:
	_limparBotoes()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(porta, MAX_JOGADORES)
	if err:
		_status('Servidor: erro ao abrir a porta %d (%s).' % [porta, error_string(err)])
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(func(id: int) -> void: _status('Servidor: peer %d conectou.' % id))
	multiplayer.peer_disconnected.connect(_onSaiu)
	sistema.entryRequested.connect(_onEntrar)
	mapa = (load(MAPA) as PackedScene).instantiate() as Map
	add_child(mapa)
	_status('Servidor na porta %d.' % porta)
	_botao('Avisar a todos', sistema.notice.bind('O servidor vai reiniciar.'))

## O jogador do peer `id` (null se não entrou).
func _jogador(id: int) -> PlayerServer:
	return mapa.get_node_or_null(str(id)) as PlayerServer if mapa else null

## O jogador de quem mandou a RPC (null fora do servidor).
func _remetente() -> PlayerServer:
	if not multiplayer.is_server(): return null
	return _jogador(multiplayer.get_remote_sender_id())

func _onSaiu(id: int) -> void:
	var p := _jogador(id)
	if p:
		p.cancelTalk() # o NetChannel não manda nada a quem já saiu
		p.queue_free()
	net.unregister(id)
	estado.unregister(id)
	chat.unregister(id)
	_status('Servidor: peer %d saiu.' % id)
	if sairVazio and multiplayer.get_peers().is_empty():
		_status('Servidor: sem jogadores, saindo (--sair-vazio).')
		get_tree().quit.call_deferred() # depois do queue_free do jogador

func _onEntrar(id: int, locale: String) -> void:
	var nome := 'Jogador %d' % id
	if not sistema.accept(id, nome): return
	var p := PlayerServer.new()
	p.name = str(id)
	p.playerName = nome
	mapa.add_child(p)
	p.changeItems({}, {Item.gold: 500, Item.croconut: 5, Item.knife: 1, Item.boneGm: 1})
	# para o narrador contar tudo de novo
	p.talkEnded.connect(func(_npc: ScriptRes, _cancelado: bool) -> void: p.quests.erase('generalNarrator'))
	var daqui := LocalSession.new(p)
	chat.register(id, daqui)
	estado.register(id, daqui, NetWorldChannel.new(mundo, id), NetChannel.new(net, id))
	var ids := PackedStringArray()
	var nomes := PackedStringArray()
	for npcId in mapa.npcs:
		if not npcId.begins_with('npc'): continue
		ids.append(npcId)
		nomes.append(mapa.npcs[npcId].name)
	_status("Servidor: '%s' entrou (idioma '%s')." % [p.playerName, locale])
	_npcs.rpc_id(id, ids, nomes)

@rpc('any_peer', 'call_remote', 'reliable')
func _cancelar() -> void:
	var p := _remetente()
	if p: p.cancelTalk()

# --- cliente --------------------------------------------------------------

func _cliente() -> void:
	_limparBotoes()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ENDERECO, porta)
	if err:
		_status('Cliente: erro ao conectar (%s).' % error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_onConectou)
	multiplayer.connection_failed.connect(_status.bind('Cliente: não conectou em %s:%d.' % [ENDERECO, porta]))
	multiplayer.server_disconnected.connect(_onServidorCaiu)
	sistema.accepted.connect(_onEntrou)
	sistema.refused.connect(_onRecusado)
	sistema.noticed.connect(func(texto: String) -> void: _status('Aviso: ' + texto))
	sistema.latencyMeasured.connect(func(msec: int) -> void: latencia.text = '%d ms' % msec)
	pagina.markdown.imageOf = GladeContent.pageImage
	_status('Cliente: conectando em %s:%d...' % [ENDERECO, porta])

func _onConectou() -> void:
	_status('Cliente: conectado, entrando...')
	sistema.enter(TranslationServer.get_locale())

func _onServidorCaiu() -> void:
	_limparBotoes()
	latencia.text = ''
	_status('Cliente: o servidor desconectou.')

func _onEntrou(nome: String) -> void:
	_status('Cliente: conectado como %s.' % nome)
	sessao = NetSession.new(estado, net, mundo, chat)
	barras.setup(sessao)
	inventario.setup(sessao)
	sessao.entered.connect(barras.show)
	sessao.entered.connect(inventario.show)
	sessao.enter(vista, UiChannel.new(box, pagina), TranslationServer.get_locale())

func _onRecusado(motivo: NetSystem.Refusal, detalhe: String) -> void:
	multiplayer.server_disconnected.disconnect(_onServidorCaiu) # o aviso fica na tela
	if motivo == NetSystem.Refusal.VERSION:
		_status('Cliente: versão %d, e o servidor usa a %s. Atualize o cliente.' % [sistema.version, detalhe])
	else: _status('Cliente: entrada recusada (%s).' % detalhe)

## Os NPCs do mapa, um botão para cada. Outro canal: pode chegar antes do accepted.
@rpc('authority', 'call_remote', 'reliable')
func _npcs(ids: PackedStringArray, nomes: PackedStringArray) -> void:
	_limparBotoes()
	for i in ids.size():
		_botao('Falar: %s' % nomes[i], _pedirFala.bind(ids[i]))
	_botao('Cancelar conversa', func() -> void: _cancelar.rpc_id(1))

## Os pedidos só saem sem conversa na tela (o servidor também confere).
func _pedirFala(npcId: String) -> void:
	if not sessao.isTalking() and not box.visible: sessao.talk(npcId)
