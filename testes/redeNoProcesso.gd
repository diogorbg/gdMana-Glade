class_name RedeNoProcesso extends Node
## A rede entre o servidor e o cliente do mesmo processo, para jogar por ela uma
## cena que tem os dois: cada lado é um ramo com os módulos e o próprio
## SceneMultiplayer. Ver docs/cenas-de-teste.md, "testePraiaPorto".
##   var sessao := await rede.ligar(p1)   # no lugar da LocalSession.new(p1)

const PORTA := 6951

var _caminhos: Array[NodePath] = []


## A sessão do [param p] pela rede (null = não conectou).
func ligar(p: PlayerServer) -> NetSession:
	var servidor := _ramo('servidor')
	var cliente := _ramo('cliente')
	var escuta := ENetMultiplayerPeer.new()
	var erro := escuta.create_server(PORTA, 1)
	if erro:
		push_error('RedeNoProcesso: erro ao abrir a porta %d (%s).' % [PORTA, error_string(erro)])
		return null
	servidor.multiplayer.multiplayer_peer = escuta
	var conexao := ENetMultiplayerPeer.new()
	conexao.create_client('127.0.0.1', PORTA)
	cliente.multiplayer.multiplayer_peer = conexao
	await cliente.multiplayer.connected_to_server
	var id := cliente.multiplayer.get_unique_id()
	var sessao := LocalSession.new(p)
	(servidor.get_node('chat') as NetChat).register(id, sessao)
	(servidor.get_node('estado') as NetState).register(id, sessao,
			NetWorldChannel.new(servidor.get_node('mundo') as NetWorld, id),
			NetChannel.new(servidor.get_node('dialogo') as NetDialog, id))
	return NetSession.new(cliente.get_node('estado') as NetState, cliente.get_node('dialogo') as NetDialog,
			cliente.get_node('mundo') as NetWorld, cliente.get_node('chat') as NetChat)


func _ramo(nome: String) -> Node:
	var ramo := Node.new()
	ramo.name = nome
	var modulos: Dictionary[String, NetModule] = {'estado': NetState.new(), 'dialogo': NetDialog.new(),
			'mundo': NetWorld.new(), 'chat': NetChat.new()}
	for modulo in modulos:
		modulos[modulo].name = modulo
		ramo.add_child(modulos[modulo])
	add_child(ramo)
	_caminhos.append(ramo.get_path())
	get_tree().set_multiplayer(SceneMultiplayer.new(), ramo.get_path())
	return ramo


# no _exit_tree, os ramos já saíram
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	var arvore := Engine.get_main_loop() as SceneTree
	for caminho in _caminhos: arvore.set_multiplayer(null, caminho)
