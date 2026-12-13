class_name NetSystem extends NetModule

## O módulo Sistema da rede: a entrada do jogador (com a versão), os avisos do
## servidor e o ping. Um nó só para todos os jogadores, o mesmo nos dois lados
## (docs/rede.md, "A entrada").
##
## Cliente: ao conectar, enter(locale); a resposta vem no accepted ou no refused.
## Servidor: quem passa na versão gera o entryRequested, e o jogo responde com
## accept() ou refuse(), na hora ou depois (ex.: ler o banco).

## Cliente: entrou, com este nome de personagem.
signal accepted(playerName: String)
## Cliente: não entrou, e a conexão fecha em seguida. `detail` é a versão do
## servidor (VERSION) ou o motivo, já traduzido por ele (DENIED).
signal refused(reason: Refusal, detail: String)
## Cliente: um aviso do servidor para todos (ex.: vai reiniciar).
signal noticed(text: String)
## Cliente: o tempo de ida e volta até o servidor, a cada PING_INTERVAL.
signal latencyMeasured(msec: int)

## Servidor: o `peer` fala a nossa versão e quer entrar.
signal entryRequested(peer: int, locale: String)

## O canal do ENet.
const CHANNEL := 1
## Segundos entre um ping e outro.
const PING_INTERVAL := 5.0

# Os números vão pela rede: não reaproveite nem mude os que existem.
enum Refusal { VERSION = 1, DENIED = 2 }
enum ToClient { ACCEPTED = 1, REFUSED = 2, NOTICE = 3, PONG = 4 }
enum ToServer { ENTER = 1, PING = 2 }

# ENTER e REFUSED só ganham campos no fim, mesmo numa versão nova: é por eles que
# versões diferentes se entendem.
const _TO_CLIENT: Dictionary[int, Array] = {
	ToClient.ACCEPTED: [TYPE_STRING], # nome do personagem
	ToClient.REFUSED: [TYPE_INT, TYPE_STRING], # Refusal, detalhe
	ToClient.NOTICE: [TYPE_STRING],
	ToClient.PONG: [TYPE_INT], # o número do PING
}
const _TO_SERVER: Dictionary[int, Array] = {
	ToServer.ENTER: [TYPE_INT, TYPE_STRING], # versão, locale
	ToServer.PING: [TYPE_INT], # o relógio do cliente
}

enum _Entry { WAITING, ASKED, ENTERED }

## A versão que este lado fala (os testes a trocam).
var version := PROTOCOL_VERSION
## Servidor: segundos para entrar depois de conectar. Quem não entra (ou foi
## recusado e não saiu) é desconectado.
var entryTimeout := 10.0

## Servidor: em que ponto da entrada está cada peer conectado.
var _entries: Dictionary[int, _Entry] = {}
## Cliente: o relógio do ping.
var _pingTimer: Timer

func _ready() -> void:
	# ligado, cada cliente sabe o id dos outros e manda pacotes a eles pelo servidor
	var api := multiplayer as SceneMultiplayer
	if api: api.server_relay = false
	multiplayer.peer_connected.connect(_onPeerConnected)
	multiplayer.peer_disconnected.connect(_onPeerDisconnected)

# --- servidor -------------------------------------------------------------

## Deixa entrar o `peer` do entryRequested. Devolve false se ele já não espera
## resposta (ex.: caiu enquanto o banco era lido): não crie o jogador.
func accept(peer: int, playerName: String) -> bool:
	if _entries.get(peer) != _Entry.ASKED: return false
	_entries[peer] = _Entry.ENTERED
	post(peer, ToClient.ACCEPTED, playerName)
	return true

## Recusa o `peer` do entryRequested. `text` é o motivo, no idioma dele.
func refuse(peer: int, text: String) -> void:
	if _entries.get(peer) == _Entry.ASKED: post(peer, ToClient.REFUSED, Refusal.DENIED, text)

func isEntered(peer: int) -> bool:
	return _entries.get(peer) == _Entry.ENTERED

## Um aviso para todos os que entraram.
func notice(text: String) -> void:
	for peer in _entries:
		if isEntered(peer): post(peer, ToClient.NOTICE, text)

func _onPeerConnected(peer: int) -> void:
	if not multiplayer.is_server(): return
	_entries[peer] = _Entry.WAITING
	get_tree().create_timer(entryTimeout).timeout.connect(_onEntryTimeout.bind(peer))

func _onPeerDisconnected(peer: int) -> void:
	_entries.erase(peer)
	dropQueue(peer)

func _onEntryTimeout(peer: int) -> void:
	if peer in _entries and not isEntered(peer) and isLinked(peer):
		multiplayer.multiplayer_peer.disconnect_peer(peer)

# --- cliente --------------------------------------------------------------

## Pede para entrar, depois do connected_to_server.
func enter(locale: String) -> void: post(1, ToServer.ENTER, version, locale)

func _ping() -> void: post(1, ToServer.PING, Time.get_ticks_msec())

func _startPing() -> void:
	if not _pingTimer:
		_pingTimer = Timer.new()
		_pingTimer.timeout.connect(_ping)
		add_child(_pingTimer)
	_pingTimer.start(PING_INTERVAL)
	_ping()

# --- RPCs -----------------------------------------------------------------

func _transmit(peer: int, messages: Array) -> void:
	if multiplayer.is_server(): _fromServer.rpc_id(peer, messages)
	else: _fromClient.rpc_id(peer, messages)

@rpc('authority', 'call_remote', 'reliable', CHANNEL)
func _fromServer(messages: Array) -> void:
	for m: Variant in messages:
		if not isValid(m, _TO_CLIENT): continue
		match m[0]:
			ToClient.ACCEPTED:
				_startPing()
				accepted.emit(m[1])
			ToClient.REFUSED:
				refused.emit(m[1], m[2])
				# quem sai é o cliente: se o servidor o derrubasse, a recusa podia
				# se perder. Adiado para não fechar no meio do poll.
				multiplayer.multiplayer_peer.close.call_deferred()
			ToClient.NOTICE: noticed.emit(m[1])
			ToClient.PONG: latencyMeasured.emit(Time.get_ticks_msec() - m[1])

@rpc('any_peer', 'call_remote', 'reliable', CHANNEL)
func _fromClient(messages: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	for m in received(messages, _TO_SERVER):
		match m[0]:
			ToServer.ENTER: _onEnter(peer, m[1], m[2])
			ToServer.PING:
				if isEntered(peer): post(peer, ToClient.PONG, m[1])

func _onEnter(peer: int, peerVersion: int, locale: String) -> void:
	if _entries.get(peer) != _Entry.WAITING: return
	_entries[peer] = _Entry.ASKED
	if peerVersion == version: entryRequested.emit(peer, locale)
	else: post(peer, ToClient.REFUSED, Refusal.VERSION, str(version))
