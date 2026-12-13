class_name NetDialog extends NetModule

## O módulo de rede das conversas: o mesmo nó (mesmo NodePath e mesmo script)
## no servidor e no cliente, um só para todos os jogadores. Só passam textos e
## números.
##
## No servidor, cada jogador tem um NetChannel (um DialogChannel) registrado
## aqui pelo id do peer: as respostas que chegam vão para o canal de quem as
## mandou, e o canal confere se são esperadas (advance fora de hora, índice
## fora das opções). No cliente, os pedidos viram sinais, que o
## NetDialogClient liga à DialogBox.

## Cliente: pedidos do servidor (os mesmos métodos da DialogBox).
signal began
signal linesReceived(lines: Array[Dictionary])
signal nextRequested
signal closeRequested
signal optionsReceived(options: PackedStringArray)
signal pageReceived(text: String)
signal ended(cancelled: bool)
signal langRequested

## O canal do ENet.
const CHANNEL := 2

# Os números vão pela rede: não reaproveite nem mude os que existem.
enum ToClient { BEGIN = 1, LINES = 2, NEXT = 3, CLOSE = 4, OPTIONS = 5, PAGE = 6, END = 7, ASK_LANG = 8 }
enum ToServer { ADVANCE = 1, CHOOSE = 2, PAGE = 3, LANG = 4 }

const _TO_CLIENT: Dictionary[int, Array] = {
	ToClient.BEGIN: [],
	ToClient.LINES: [TYPE_ARRAY], # [{'name', 'text', 'style'}]
	ToClient.NEXT: [],
	ToClient.CLOSE: [],
	ToClient.OPTIONS: [TYPE_PACKED_STRING_ARRAY],
	ToClient.PAGE: [TYPE_STRING], # Markdown
	ToClient.END: [TYPE_BOOL], # cancelada
	ToClient.ASK_LANG: [],
}
const _TO_SERVER: Dictionary[int, Array] = {
	ToServer.ADVANCE: [],
	ToServer.CHOOSE: [TYPE_INT], # índice na lista recebida
	ToServer.PAGE: [TYPE_STRING], # o link seguido ('' = fechou)
	ToServer.LANG: [TYPE_STRING], # locale
}
const _INTERVALS: Dictionary[int, int] = {ToServer.ADVANCE: 50, ToServer.CHOOSE: 50}

## Servidor: o canal de cada jogador, pelo id do peer.
var _channels: Dictionary[int, DialogChannel] = {}

# --- servidor -------------------------------------------------------------

## Liga o canal do jogador do `peer` (as respostas dele vão para `channel`).
func register(peer: int, channel: DialogChannel) -> void:
	_channels[peer] = channel

func unregister(peer: int) -> void:
	_channels.erase(peer)
	dropQueue(peer)

func sendBegin(peer: int) -> void: post(peer, ToClient.BEGIN)

## Só os campos que o cliente usa, como textos e números.
func sendLines(peer: int, lines: Array[Dictionary]) -> void:
	var out: Array = []
	for l in lines:
		out.append({'name': String(l.get('name', '')), 'text': String(l.get('text', '')),
			'style': int(l.get('style', DialogChannel.Style.SPEECH))})
	post(peer, ToClient.LINES, out)

func sendNext(peer: int) -> void: post(peer, ToClient.NEXT)
func sendClose(peer: int) -> void: post(peer, ToClient.CLOSE)
func sendOptions(peer: int, options: PackedStringArray) -> void: post(peer, ToClient.OPTIONS, options.duplicate())
func sendPage(peer: int, text: String) -> void: post(peer, ToClient.PAGE, text)
func sendEnd(peer: int, cancelled: bool) -> void: post(peer, ToClient.END, cancelled)
func sendAskLang(peer: int) -> void: post(peer, ToClient.ASK_LANG)

# --- cliente --------------------------------------------------------------

## O jogador pediu para seguir (próximo ou fechar).
func advance() -> void: post(1, ToServer.ADVANCE)

## O jogador escolheu a opção `index` (na lista recebida).
func choose(index: int) -> void: post(1, ToServer.CHOOSE, index)

## O jogador fechou a página ('') ou seguiu o link `target` dela.
func answerPage(target := '') -> void: post(1, ToServer.PAGE, target)

## Idioma da interface deste cliente (resposta ao langRequested).
func answerLang(locale: String) -> void: post(1, ToServer.LANG, locale)

# --- RPCs -----------------------------------------------------------------

func _transmit(peer: int, messages: Array) -> void:
	if multiplayer.is_server(): _fromServer.rpc_id(peer, messages)
	else: _fromClient.rpc_id(peer, messages)

@rpc('authority', 'call_remote', 'reliable', CHANNEL)
func _fromServer(messages: Array) -> void:
	for m: Variant in messages:
		if not isValid(m, _TO_CLIENT): continue
		match m[0]:
			ToClient.BEGIN: began.emit()
			ToClient.LINES:
				var lines: Array[Dictionary] = []
				for l: Variant in m[1]:
					if l is Dictionary: lines.append(l)
				linesReceived.emit(lines)
			ToClient.NEXT: nextRequested.emit()
			ToClient.CLOSE: closeRequested.emit()
			ToClient.OPTIONS: optionsReceived.emit(m[1])
			ToClient.PAGE: pageReceived.emit(m[1])
			ToClient.END: ended.emit(m[1])
			ToClient.ASK_LANG: langRequested.emit()

@rpc('any_peer', 'call_remote', 'reliable', CHANNEL)
func _fromClient(messages: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	for m in received(messages, _TO_SERVER, _INTERVALS):
		# a cada mensagem: a resposta anterior pode ter tirado o jogador
		var channel: DialogChannel = _channels.get(peer)
		if not channel: return
		# o DialogChannel ignora respostas fora de hora e confere o índice e o link
		match m[0]:
			ToServer.ADVANCE: channel.advance()
			ToServer.CHOOSE: channel.choose(m[1])
			ToServer.PAGE: channel.answerPage(m[1])
			ToServer.LANG: channel.answerLang(m[1])
