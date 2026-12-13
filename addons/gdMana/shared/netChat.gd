class_name NetChat extends NetModule

## O módulo Chat da rede: leva as mensagens do chat e traz as do jogador. Um nó
## só para todos os jogadores, o mesmo nos dois lados (docs/rede.md, "O chat").
##
## Servidor: register() com a mesma sessão do NetState. Quem confere a mensagem
## (o tamanho, o anti-flood, o canal) e escolhe quem a lê é ela.
## Cliente: `session` é a NetSession, que avisa o que chega.

## O canal do ENet.
const CHANNEL := 4
## Quantas mensagens dos canais de todos (o #world) cada jogador recebe a cada
## WORLD_TIME ms. As que passam disso esperam a vez, até outras tantas, e as mais
## velhas são descartadas.
const WORLD_LINES := 10
const WORLD_TIME := 1000

# Os números vão pela rede: não reaproveite nem mude os que existem.
enum ToClient { MESSAGE = 1, FAILED = 2 }
enum ToServer { SAY = 1 }

const _TO_CLIENT: Dictionary[int, Array] = {
	ToClient.MESSAGE: [TYPE_STRING, TYPE_STRING, TYPE_STRING], # canal, quem, texto
	ToClient.FAILED: [TYPE_STRING, TYPE_INT], # canal, ChatFail
}
const _TO_SERVER: Dictionary[int, Array] = {
	ToServer.SAY: [TYPE_STRING, TYPE_STRING], # canal, texto
}

## Cliente: a sessão que avisa as mensagens. As que chegam sem ela esperam.
var session: PlayerSession:
	set(value):
		session = value
		if not session: return
		var early := _early
		_early = []
		for m in early: _apply(m)
var _early: Array[Array] = []

## Servidor: a sessão de um jogador e a conta do WORLD_LINES.
class _Player:
	var session: PlayerSession
	var entered := false
	var lines := 0
	var resetAt := 0
	var waiting: Array[Array] = []

var _players: Dictionary[int, _Player] = {}

# --- servidor -------------------------------------------------------------

## Liga o chat do `peer` à sessão dele, junto com o NetState.register: as
## mensagens só valem depois que ela entra no jogo.
func register(peer: int, playerSession: PlayerSession) -> void:
	var p := _Player.new()
	p.session = playerSession
	_players[peer] = p
	playerSession.entered.connect(p.set.bind(&'entered', true))
	playerSession.chatReceived.connect(_sendMessage.bind(peer))
	playerSession.chatFailed.connect(func(channel: String, reason: int) -> void: post(peer, ToClient.FAILED, channel, reason))

## O jogador saiu. Antes do queue_free dele.
func unregister(peer: int) -> void:
	_players.erase(peer)
	dropQueue(peer)

func _sendMessage(channel: String, sender: String, text: String, peer: int) -> void:
	var p: _Player = _players.get(peer)
	if not p: return
	var isWorld := channel != '' and not channel.begins_with(PlayerSession.WHISPER)
	# a própria fala é a resposta ao pedido: nunca se perde
	if not isWorld or sender == p.session.playerName:
		post(peer, ToClient.MESSAGE, channel, sender, text)
		return
	var now := Time.get_ticks_msec()
	if p.waiting.is_empty():
		if now >= p.resetAt:
			p.resetAt = now + WORLD_TIME
			p.lines = 0
		if p.lines < WORLD_LINES:
			p.lines += 1
			post(peer, ToClient.MESSAGE, channel, sender, text)
			return
		get_tree().create_timer((p.resetAt - now) / 1000.0).timeout.connect(_sendWaiting.bind(peer))
	p.waiting.append([channel, sender, text])
	if p.waiting.size() > WORLD_LINES: p.waiting.pop_front()

func _sendWaiting(peer: int) -> void:
	var p: _Player = _players.get(peer)
	if not p: return
	p.resetAt = Time.get_ticks_msec() + WORLD_TIME
	p.lines = p.waiting.size()
	for m in p.waiting: post(peer, ToClient.MESSAGE, m[0], m[1], m[2])
	p.waiting.clear()

# --- cliente --------------------------------------------------------------

## O jogador fala no canal (PlayerSession.chat). O texto comprido demais vai
## cortado, mas ainda passando do limite: quem recusa é o servidor.
func say(channel: String, text: String) -> void:
	post(1, ToServer.SAY, channel, text.left(PlayerSession.CHAT_MAX + 1))

func _apply(m: Array) -> void:
	match m[0]:
		ToClient.MESSAGE: session.chatReceived.emit(m[1], m[2], m[3])
		ToClient.FAILED: session.chatFailed.emit(m[1], m[2])

# --- RPCs -----------------------------------------------------------------

func _transmit(peer: int, messages: Array) -> void:
	if multiplayer.is_server(): _fromServer.rpc_id(peer, messages)
	else: _fromClient.rpc_id(peer, messages)

@rpc('authority', 'call_remote', 'reliable', CHANNEL)
func _fromServer(messages: Array) -> void:
	for m: Variant in messages:
		if not isValid(m, _TO_CLIENT): continue
		if session: _apply(m)
		else: _early.append(m)

@rpc('any_peer', 'call_remote', 'reliable', CHANNEL)
func _fromClient(messages: Array) -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	for m: Variant in messages:
		var p: _Player = _players.get(peer)
		if not p or not p.entered: return
		if not isValid(m, _TO_SERVER): continue
		# o canal volta na resposta: um nome maior que uma mensagem não é de ninguém
		if m[1].length() <= PlayerSession.CHAT_MAX + 1: p.session.chat(m[1], m[2])
