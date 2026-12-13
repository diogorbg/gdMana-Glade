class_name NetDialogClient extends RefCounted

## Liga um DialogChannel do cliente (o UiChannel) ao NetDialog: os pedidos do
## servidor vão para ele, e as respostas do jogador voltam. Quem o segura é a
## NetSession; sem ela:
##   talk = NetDialogClient.new($net, UiChannel.new($ui/dialogBox, $ui/pageBox))

## Entre o começo e o fim da conversa no servidor (a caixa pode continuar na
## tela, com falas para ler).
var isTalking := false

var _net: NetDialog
var _channel: DialogChannel

func _init(net: NetDialog, channel: DialogChannel) -> void:
	_net = net
	_channel = channel
	net.began.connect(_onBegan)
	net.linesReceived.connect(_channel.showLines)
	net.nextRequested.connect(_onNext)
	net.closeRequested.connect(_onClose)
	net.optionsReceived.connect(_onOptions)
	net.pageReceived.connect(_onPage)
	net.langRequested.connect(_onLang)
	net.ended.connect(_onEnded)
	net.multiplayer.server_disconnected.connect(_onEnded.bind(true))

func _onBegan() -> void:
	isTalking = true
	_channel.reset()
	_channel.begin()

func _onEnded(cancelled: bool) -> void:
	if not isTalking: return
	isTalking = false
	if cancelled: _channel.cancel() # solta quem espera a resposta, abaixo
	_channel.end()

# Cancelada, a resposta não vai: ela já é da conversa seguinte.

func _onNext() -> void:
	await _channel.requestNext()
	if not _channel.isCancelled: _net.advance()

func _onClose() -> void:
	await _channel.requestClose()
	if not _channel.isCancelled: _net.advance()

func _onOptions(options: PackedStringArray) -> void:
	var index := await _channel.requestChoice(options)
	if not _channel.isCancelled: _net.choose(index)

func _onPage(text: String) -> void:
	var target := await _channel.requestPage(text)
	if not _channel.isCancelled: _net.answerPage(target)

func _onLang() -> void:
	var locale := await _channel.requestLang()
	if not _channel.isCancelled: _net.answerLang(locale)
