extends Node

## Teste do NetChannel: servidor e cliente locais (ENet em 127.0.0.1), na
## mesma cena (as RPCs precisam do mesmo NodePath nos dois lados).
##
## Servidor: abre a porta e instancia o mapa com os NPCs (testeRedeMapa.tscn).
## Cada cliente que entra vira um PlayerServer no mapa, com um NetChannel.
## Cliente: só a DialogBox e a PageBox (ligadas pelo NetDialogClient) e um botão por NPC,
## com a lista que o servidor manda. Não roda script de NPC.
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

@onready var net: NetDialog = $net
@onready var box: DialogBox = %dialogBox
@onready var pagina: PageBox = %pageBox
@onready var status: Label = %status
@onready var botoes: VBoxContainer = %botoes

var porta := PORTA
## '--servidor' ou '--cliente': no lugar dos argumentos (testeRedeLocal).
var papel := ''
## Cliente: a versão que ele diz falar.
var versao := NetModule.PROTOCOL_VERSION
## Servidor fecha quando o último jogador sai (para testes automáticos).
var sairVazio := false
## Só no servidor (carregado com load(): o cliente não compila os NPCs).
var mapa: Map

func _ready() -> void:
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
	mapa = (load(MAPA) as PackedScene).instantiate() as Map
	add_child(mapa)
	_status('Servidor na porta %d.' % porta)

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
	_status('Servidor: peer %d saiu.' % id)
	if sairVazio and multiplayer.get_peers().is_empty():
		_status('Servidor: sem jogadores, saindo (--sair-vazio).')
		get_tree().quit.call_deferred() # depois do queue_free do jogador

@rpc('any_peer', 'call_remote', 'reliable')
func _entrar(versaoCliente: int, locale: String) -> void:
	if not multiplayer.is_server(): return
	var id := multiplayer.get_remote_sender_id()
	if _jogador(id): return
	if versaoCliente != NetModule.PROTOCOL_VERSION:
		_status('Servidor: peer %d recusado (versão %d, e não %d).' % [id, versaoCliente, NetModule.PROTOCOL_VERSION])
		_recusado.rpc_id(id, NetModule.PROTOCOL_VERSION)
		return
	var p := PlayerServer.new()
	p.name = str(id)
	p.playerName = 'Jogador %d' % id
	# os NPCs traduzem pelo player.lang; findLang limpa o que o cliente mandou
	p.lang = ScriptLang.findLang(locale)
	p.channel = NetChannel.new(net, id)
	mapa.add_child(p)
	var ids := PackedStringArray()
	var nomes := PackedStringArray()
	for npcId in mapa.npcs:
		if not npcId.begins_with('npc'): continue
		ids.append(npcId)
		nomes.append(mapa.npcs[npcId].name)
	_status("Servidor: '%s' entrou (idioma '%s')." % [p.playerName, p.lang])
	_bemVindo.rpc_id(id, p.playerName, ids, nomes)

@rpc('any_peer', 'call_remote', 'reliable')
func _falar(npcId: String) -> void:
	var p := _remetente()
	if not p or not npcId.begins_with('npc') or npcId not in mapa.npcs: return
	if npcId == 'npcNarrator': p.quests.erase('generalNarrator')
	await p.talkNpc(npcId)

@rpc('any_peer', 'call_remote', 'reliable')
func _usarCroconut() -> void:
	var p := _remetente()
	if not p or p.currentNpc: return
	if not p.hasItem(Enums.Item.croconut): p.addItem(Enums.Item.croconut)
	if not p.hasItem(Enums.Item.knife): p.addItem(Enums.Item.knife)
	await p.useItem(Enums.Item.croconut)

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
	pagina.markdown.imageOf = TmwItems.pageImage
	NetDialogClient.link(net, box, pagina)
	_status('Cliente: conectando em %s:%d...' % [ENDERECO, porta])

func _onConectou() -> void:
	_status('Cliente: conectado, entrando...')
	_entrar.rpc_id(1, versao, TranslationServer.get_locale())

func _onServidorCaiu() -> void:
	_limparBotoes()
	box.finish(true)
	pagina.dismiss()
	_status('Cliente: o servidor desconectou.')

## O servidor fala outra versão. Quem sai é o cliente: se o servidor o
## derrubasse, o aviso podia se perder.
@rpc('authority', 'call_remote', 'reliable')
func _recusado(versaoServidor: int) -> void:
	_limparBotoes()
	_status('Cliente: versão %d, e o servidor usa a %d. Atualize o cliente.' % [versao, versaoServidor])
	multiplayer.server_disconnected.disconnect(_onServidorCaiu) # o aviso fica na tela
	multiplayer.multiplayer_peer.close.call_deferred() # não no meio do poll

## Resposta do servidor ao _entrar: o nome do jogador e os NPCs do mapa.
@rpc('authority', 'call_remote', 'reliable')
func _bemVindo(nome: String, ids: PackedStringArray, nomes: PackedStringArray) -> void:
	_status('Cliente: conectado como %s.' % nome)
	_limparBotoes()
	for i in ids.size():
		_botao('Falar: %s' % nomes[i], _pedirFala.bind(ids[i]))
	_botao('Usar Croconut', _pedirCroconut)
	_botao('Cancelar conversa', func() -> void: _cancelar.rpc_id(1))

## Os pedidos só saem sem conversa na tela (o servidor também confere).
func _pedirFala(npcId: String) -> void:
	if not box.visible and not pagina.visible: _falar.rpc_id(1, npcId)

func _pedirCroconut() -> void:
	if not box.visible and not pagina.visible: _usarCroconut.rpc_id(1)
