extends Node
## Jogar pela rede: o servidor tem os mapas 007 e 007-4, e cada cliente é um
## TmwClient completo. Papéis pelos argumentos ou pelos botões, como na testeRede:
## --servidor (e --sair-vazio) ou --cliente (e --endereco=IP), e --porta=N.
## Ninguém é salvo. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeRedePraia.tscn -- --servidor

const MAPAS: Dictionary[String, String] = {
	'007': 'res://server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn',
	'007-4': 'res://server-data/npcsTmwBr/007-4_VilaPescadores/vilaPescadores.tscn',
}
const CLIENTE := preload('res://addons/manaGlade/tmwClient.tscn')
const MAX_JOGADORES := 8
const Item = Enums.Item
## Na frente do hospital, e o ponto de retorno dentro dele.
const ENTRADA := Vector2i(63, 32)
const RETORNO := Vector2i(101, 20)
const ITENS: Dictionary[int, int] = {
	Item.camisetaAzulClara: 1, Item.shortAlgodao: 1, Item.adaga: 1, Item.arcoFloresta: 1, Item.flecha: 100,
	Item.chapeuDesertoVerde: 1, Item.croconut: 5, Item.gold: 1000,
}

@onready var sistema: NetSystem = $sistema
@onready var dialogo: NetDialog = $dialogo
@onready var estado: NetState = $estado
@onready var mundo: NetWorld = $mundo
@onready var chat: NetChat = $chat
@onready var status: Label = %status
@onready var botoes: VBoxContainer = %botoes

var porta := 6902
var endereco := '127.0.0.1'
var sairVazio := false
## Só no servidor: os mapas.
var mapas: Node
var _entradas := 0
## Só no cliente.
var cliente: TmwClient


func _ready() -> void:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	for arg in args:
		if arg.begins_with('--porta='): porta = arg.get_slice('=', 1).to_int()
		elif arg.begins_with('--endereco='): endereco = arg.get_slice('=', 1)
	sairVazio = '--sair-vazio' in args
	if '--servidor' in args: _servidor()
	elif '--cliente' in args: _cliente()
	elif DisplayServer.get_name() == 'headless': _servidor()
	else:
		_status('Escolha o papel desta instância:')
		_botao('Servidor (porta %d)' % porta, _servidor)
		_botao('Cliente (%s:%d)' % [endereco, porta], _cliente)


func _status(texto: String) -> void:
	status.text = texto
	print('[rede] ', texto)


func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(acao)
	botoes.add_child(b)


# --- servidor -------------------------------------------------------------

func _servidor() -> void:
	botoes.hide()
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_server(porta, MAX_JOGADORES)
	if erro:
		_status('Servidor: erro ao abrir a porta %d (%s).' % [porta, error_string(erro)])
		return
	mapas = Node.new()
	mapas.name = 'mapas'
	for id in MAPAS:
		var mapa := (load(MAPAS[id]) as PackedScene).instantiate()
		mapa.name = id
		mapas.add_child(mapa)
	add_child(mapas)
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_onSaiu)
	sistema.entryRequested.connect(_onEntrar)
	_status('Servidor na porta %d.' % porta)


## O jogador do peer, no mapa em que ele estiver (null = não entrou).
func jogador(peer: int) -> PlayerServer:
	return mapas.find_child(str(peer), true, false) as PlayerServer


func _onEntrar(peer: int, _locale: String) -> void:
	_entradas += 1
	var nome := 'Jogador %d' % _entradas
	if not sistema.accept(peer, nome): return
	var p := PlayerServer.new()
	p.name = str(peer)
	p.playerName = nome
	p.baseLevel = 25
	p.resetStatus()
	p.sex = PlayerServer.Sex.FEMALE if _entradas % 2 == 0 else PlayerServer.Sex.MALE
	p.setLook(PlayerServer.Look.HAIR, 1 + _entradas % 10)
	p.setLook(PlayerServer.Look.HAIR_COLOR, _entradas % 8)
	p.cell = ENTRADA
	p.saveMap = '007-4'
	p.saveCell = RETORNO
	mapas.get_node('007').add_child(p)
	p.changeItems({}, ITENS)
	for item: int in [Item.camisetaAzulClara, Item.shortAlgodao]: p.equip(item)
	var sessao := LocalSession.new(p)
	chat.register(peer, sessao)
	estado.register(peer, sessao, NetWorldChannel.new(mundo, peer), NetChannel.new(dialogo, peer))
	_status('Servidor: %s entrou.' % nome)


func _onSaiu(peer: int) -> void:
	var p := jogador(peer)
	if p:
		p.cancelTalk()
		p.queue_free()
		_status('Servidor: %s saiu.' % p.playerName)
	dialogo.unregister(peer)
	estado.unregister(peer)
	chat.unregister(peer)
	if sairVazio and multiplayer.get_peers().is_empty(): get_tree().quit.call_deferred()


# --- cliente --------------------------------------------------------------

func _cliente() -> void:
	botoes.hide()
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_client(endereco, porta)
	if erro:
		_status('Cliente: erro ao conectar (%s).' % error_string(erro))
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func() -> void: sistema.enter(TranslationServer.get_locale()))
	multiplayer.connection_failed.connect(_status.bind('Cliente: não conectou em %s:%d.' % [endereco, porta]))
	multiplayer.server_disconnected.connect(_onServidorCaiu)
	sistema.accepted.connect(_onEntrou)
	sistema.refused.connect(func(_motivo: NetSystem.Refusal, detalhe: String) -> void: _status('Cliente: recusado (%s).' % detalhe))
	_status('Cliente: conectando em %s:%d...' % [endereco, porta])


func _onEntrou(nome: String) -> void:
	_status('Cliente: conectado como %s.' % nome)
	status.hide()
	cliente = CLIENTE.instantiate()
	# várias instâncias dividem a pasta user://
	cliente.shortcutsFile = ''
	cliente.mobsFile = ''
	cliente.ignoredFile = ''
	cliente.windowsFile = ''
	cliente.optionsFile = ''
	add_child(cliente)
	cliente.enter(NetSession.new(estado, dialogo, mundo, chat))
	cliente.shortcuts.setItem(0, Item.croconut)


func _onServidorCaiu() -> void:
	if cliente: cliente.queue_free()
	status.show()
	_status('Cliente: o servidor desconectou.')
