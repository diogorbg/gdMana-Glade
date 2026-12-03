class_name NetDialog extends Node

## Ponte de rede das conversas: o mesmo nó (mesmo NodePath e mesmo script)
## no servidor e no cliente, com as RPCs dos dois sentidos. Só passam textos
## e números.
##
##   servidor → cliente: begin, showLines, showNext, showClose, showOptions,
##                       showPage, end, askLang
##   cliente → servidor: advance, choose(index), answerPage(target),
##                       answerLang(locale)
##
## No servidor, cada jogador tem um NetChannel (um DialogChannel) registrado
## aqui pelo id do peer: as respostas que chegam vão para o canal de quem as
## mandou, e o canal confere se são esperadas (advance fora de hora, índice
## fora das opções). No cliente, os pedidos viram sinais, que o
## NetDialogClient liga à DialogBox.
##
## Primeira versão: um nó só para todos os jogadores (o servidor separa pelo
## remetente). O plano (Fase 8) é levar as RPCs para o nó de cada jogador.

## Cliente: pedidos do servidor (os mesmos métodos da DialogBox).
signal began
signal linesReceived(lines: Array[Dictionary])
signal nextRequested
signal closeRequested
signal optionsReceived(options: PackedStringArray)
signal pageReceived(text: String)
signal ended(cancelled: bool)
signal langRequested

## Servidor: o canal de cada jogador, pelo id do peer.
var _channels: Dictionary[int, DialogChannel] = {}

# --- servidor -------------------------------------------------------------

## Liga o canal do jogador do `peer` (as respostas dele vão para `channel`).
func register(peer: int, channel: DialogChannel) -> void:
	_channels[peer] = channel

func unregister(peer: int) -> void:
	_channels.erase(peer)

func sendBegin(peer: int) -> void:
	if _connected(peer): _begin.rpc_id(peer)

## Só os campos que o cliente usa, como textos e números.
func sendLines(peer: int, lines: Array[Dictionary]) -> void:
	if not _connected(peer): return
	var out: Array = []
	for l in lines:
		out.append({'name': String(l.get('name', '')), 'text': String(l.get('text', '')),
			'style': int(l.get('style', DialogChannel.Style.SPEECH))})
	_showLines.rpc_id(peer, out)

func sendNext(peer: int) -> void:
	if _connected(peer): _showNext.rpc_id(peer)

func sendClose(peer: int) -> void:
	if _connected(peer): _showClose.rpc_id(peer)

func sendOptions(peer: int, options: PackedStringArray) -> void:
	if _connected(peer): _showOptions.rpc_id(peer, options)

func sendPage(peer: int, text: String) -> void:
	if _connected(peer): _showPage.rpc_id(peer, text)

func sendEnd(peer: int, cancelled: bool) -> void:
	if _connected(peer): _end.rpc_id(peer, cancelled)

func sendAskLang(peer: int) -> void:
	if _connected(peer): _askLang.rpc_id(peer)

## O peer ainda está conectado (a conversa pode acabar depois que ele saiu).
func _connected(peer: int) -> bool:
	return multiplayer.is_server() and peer in multiplayer.get_peers()

## Canal de quem mandou a RPC (null se não é o servidor ou o peer não tem canal).
func _senderChannel() -> DialogChannel:
	if not multiplayer.is_server(): return null
	return _channels.get(multiplayer.get_remote_sender_id())

# --- cliente --------------------------------------------------------------

## O jogador pediu para seguir (próximo ou fechar).
func advance() -> void:
	_advance.rpc_id(1)

## O jogador escolheu a opção `index` (na lista recebida).
func choose(index: int) -> void:
	_choose.rpc_id(1, index)

## O jogador fechou a página ('') ou seguiu o link `target` dela.
func answerPage(target := '') -> void:
	_answerPage.rpc_id(1, target)

## Idioma da interface deste cliente (resposta ao langRequested).
func answerLang(locale: String) -> void:
	_answerLang.rpc_id(1, locale)

# --- RPCs: servidor → cliente ---------------------------------------------

@rpc('authority', 'call_remote', 'reliable')
func _begin() -> void:
	began.emit()

@rpc('authority', 'call_remote', 'reliable')
func _showLines(lines: Array) -> void:
	var typed: Array[Dictionary] = []
	for l: Variant in lines:
		if l is Dictionary: typed.append(l)
	linesReceived.emit(typed)

@rpc('authority', 'call_remote', 'reliable')
func _showNext() -> void:
	nextRequested.emit()

@rpc('authority', 'call_remote', 'reliable')
func _showClose() -> void:
	closeRequested.emit()

@rpc('authority', 'call_remote', 'reliable')
func _showOptions(options: PackedStringArray) -> void:
	optionsReceived.emit(options)

@rpc('authority', 'call_remote', 'reliable')
func _showPage(text: String) -> void:
	pageReceived.emit(text)

@rpc('authority', 'call_remote', 'reliable')
func _end(cancelled: bool) -> void:
	ended.emit(cancelled)

@rpc('authority', 'call_remote', 'reliable')
func _askLang() -> void:
	langRequested.emit()

# --- RPCs: cliente → servidor ---------------------------------------------
# O DialogChannel ignora respostas fora de hora e confere o índice e o link.

@rpc('any_peer', 'call_remote', 'reliable')
func _advance() -> void:
	var channel := _senderChannel()
	if channel: channel.advance()

@rpc('any_peer', 'call_remote', 'reliable')
func _choose(index: int) -> void:
	var channel := _senderChannel()
	if channel: channel.choose(index)

@rpc('any_peer', 'call_remote', 'reliable')
func _answerPage(target: String) -> void:
	var channel := _senderChannel()
	if channel: channel.answerPage(target)

@rpc('any_peer', 'call_remote', 'reliable')
func _answerLang(locale: String) -> void:
	var channel := _senderChannel()
	if channel: channel.answerLang(locale)
