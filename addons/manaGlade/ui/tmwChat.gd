class_name TmwChat
extends Control
## O chat, quase sempre fechado: cada mensagem nova passa numa linha embaixo e
## some, e a aba de quem falou deixa um botão no canto, que abre o chat nela (o
## Chat, sempre ali, abre na última).
## Aberto, fica no lugar da barra de atalhos e com o teclado. Ver
## docs/cliente-tmwBr.md, "Interface".
##   chat.setup(session)     # uma vez, antes do session.enter(...)
##
## As abas são os canais do PlayerSession.chatReceived ('' = Geral, '#world',
## '@Nome'), mais a DEBUG, com os avisos do jogo.

## Abriu ou fechou.
signal toggled(on: bool)

const DEBUG := 'debug'
const WHISPER := PlayerSession.WHISPER
## Quanto a linha da mensagem nova fica na tela, e o fim dela, em segundos.
const LINE_TIME := 8.0
const LINE_FADE := 1.0
const LINES_MAX := 6
## Quantas mensagens cada aba guarda.
const LOG_MAX := 200
const MARGIN := 8.0
const WIDTH_MAX := 920.0
## A altura do chat aberto e a largura dos botões do canto, em pixels.
const HEIGHT := 240.0
const PENDING_WIDTH := 320.0
## Arrastar o texto mais que isso (pixels) não é mais um clique.
const DRAG := 4.0
const COLORS := {'': Color.WHITE, DEBUG: Color('#b0b0b0'), '#': Color('#ffc46b'), WHISPER: Color('#ff9ede')}
const TIME_COLOR := Color(1, 1, 1, 0.45)

## Se o chat pode abrir agora (o TmwClient troca: sem conversa com NPC).
var canOpen := func() -> bool: return true
## A altura da barra de atalhos, e onde ela começa: as linhas passam acima dela, e
## os botões do canto, ao lado ou, sem espaço, acima (o TmwClient as diz).
var barHeight := 0.0:
	set(value):
		barHeight = value
		if is_node_ready(): _fit()
var barLeft := INF:
	set(value):
		barLeft = value
		if is_node_ready(): _fit()
## O tamanho das letras e do chat aberto (ver [ContentScale]).
var contentScale := 1.0:
	set(value):
		contentScale = value
		ContentScale.apply(self, value)
		_fit()
		if isOpen(): _rewrite()  # volta ao fim do texto
## De quem as mensagens não aparecem (o TmwClient troca: o TmwPlayerMemory.isSilenced).
var isSilenced := func(_playerName: String) -> bool: return false
## Lança a magia da palavra (o TmwClient troca: o control.castSpell, que sabe o alvo).
var castSpell := func(word: String) -> void: _session.castSpell(word)

@onready var _lines: VBoxContainer = %lines
@onready var _pending: HFlowContainer = %pending
@onready var _panel: PanelContainer = %panel
@onready var _tabs: TabBar = %tabs
@onready var _log: RichTextLabel = %log
@onready var _input: LineEdit = %input

var _session: PlayerSession
## Os canais, na ordem das abas, e a aba escolhida.
var _channels: Array[String] = []
var _channel := ''
## As mensagens de cada aba: {sender, text, time}.
var _logs: Dictionary[String, Array] = {}
## Quantas mensagens não lidas cada aba tem (só as que têm).
var _unread: Dictionary[String, int] = {}
var _lastSent := ''
## Já há alguma mensagem no texto aberto.
var _written := false
## Quem tinha, ou quis, o foco com o chat aberto: recebe quando ele fecha.
var _heir: Control
var _dragged := 0.0
## /w Nome texto, ou /w "Nome com espaço" texto (os do ManaVerse).
var _whisperCommand := RegEx.create_from_string('^/(?:w|whisper|msg)\\s+(?:"([^"]+)"|(\\S+))\\s*(.*)$')


func _ready() -> void:
	_input.max_length = PlayerSession.CHAT_MAX
	_input.gui_input.connect(_onInputKey)
	_input.focus_exited.connect(_onFocusLost)
	_tabs.tab_changed.connect(_onTabChanged)
	_tabs.tab_rmb_clicked.connect(_closeTab)
	_log.gui_input.connect(_onLogInput)
	_log.meta_clicked.connect(_onNameClicked)
	(%open as Button).pressed.connect(func() -> void: open())
	(%close as Button).pressed.connect(close)
	_pending.resized.connect(_fit)
	resized.connect(_fit)
	_addTab('')
	_addTab(DEBUG)
	_fit()


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_onEntered)
	session.chatReceived.connect(_receive)
	session.chatFailed.connect(_onFailed)


func isOpen() -> bool:
	return _panel.visible


## Abre na última aba, ou na do [param channel].
func open(channel := _channel) -> void:
	if not canOpen.call():
		return
	_select(channel)
	if isOpen():
		return
	_panel.show()
	_rewrite()  # volta ao fim, se o texto estava rolado
	_lines.hide()
	_pending.hide()
	_grabKeys()
	toggled.emit(true)


## Abre na aba do [param channel], ou fecha, se já está nela.
func toggle(channel := _channel) -> void:
	if isOpen() and channel == _channel:
		close()
	else:
		open(channel)


## O texto não enviado fica para a próxima vez.
func close() -> void:
	if not isOpen():
		return
	_panel.hide()
	_lines.show()
	_pending.show()
	_input.release_focus()
	if is_instance_valid(_heir) and _heir.is_visible_in_tree():
		_heir.grab_focus()
	_heir = null
	toggled.emit(false)


## Manda o [param text] à aba escolhida (na DEBUG, à Geral), lança a magia da
## palavra ou obedece ao /w.
func send(text: String) -> void:
	text = text.strip_edges()
	var command := _whisperCommand.search(text)
	if command:
		_select(WHISPER + command.get_string(1) + command.get_string(2))
		text = command.get_string(3)
	elif _channel == DEBUG:
		_select('')
	if not text:
		return
	if text in _session.spells:
		castSpell.call(text)
		return
	_lastSent = text
	_session.chat(_channel, text)


## Um aviso do jogo, na aba DEBUG. O [param quiet] não passa na linha embaixo.
func addNotice(text: String, quiet := false) -> void:
	_receive(DEBUG, '', text, quiet)


# --- As mensagens -----------------------------------------------------------

func _onEntered() -> void:
	for channel in _session.chatChannels:
		_addTab(channel)
	_refreshUnread()


func _receive(channel: String, sender: String, text: String, quiet := false) -> void:
	if sender and sender != _session.playerName and isSilenced.call(sender):
		return
	_addTab(channel)
	var message := {sender = sender, text = text.replace('\n', ' '), time = Time.get_time_string_from_system().left(5)}
	_logs[channel].append(message)
	if _logs[channel].size() > LOG_MAX:
		_logs[channel].pop_front()
	if channel == _channel:
		_write(message)
	# os avisos do jogo, as falhas e a própria fala não chamam a atenção
	if sender and sender != _session.playerName and not (isOpen() and channel == _channel):
		_unread[channel] = _unread.get(channel, 0) + 1
		_refreshUnread()
	if not isOpen() and not quiet:
		_showLine(channel, message)


func _onFailed(channel: String, reason: PlayerSession.ChatFail) -> void:
	var text: String
	match reason:
		PlayerSession.ChatFail.TOO_LONG: text = tr('The message is too long.')
		PlayerSession.ChatFail.FLOOD: text = tr('Too many messages. Wait a little.')
		PlayerSession.ChatFail.OFFLINE: text = tr('%s is not online.') % channel.trim_prefix(WHISPER)
		PlayerSession.ChatFail.SELF: text = tr("You can't whisper to yourself.")
		_: text = tr('Your message could not be sent.')
	_receive(channel, '', text)
	# para tentar de novo sem digitar
	if not _input.text:
		_input.text = _lastSent
		_input.caret_column = _lastSent.length()


## A linha que passa embaixo, com o chat fechado.
func _showLine(channel: String, message: Dictionary) -> void:
	var line := Label.new()
	line.text = message.text
	if message.sender:
		line.text = '%s: %s' % [message.sender, line.text]
	if channel and channel != DEBUG:
		line.text = '[%s] %s' % [channel, line.text]
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_theme_font_size_override('font_size', 14)
	line.add_theme_color_override('font_color', _colorOf(channel))
	line.add_theme_color_override('font_outline_color', Color.BLACK)
	line.add_theme_constant_override('outline_size', 4)
	ContentScale.applyNode(line, contentScale)
	_lines.add_child(line)
	if _lines.get_child_count() > LINES_MAX:
		var oldest := _lines.get_child(0)
		_lines.remove_child(oldest)
		oldest.queue_free()
	line.modulate.a = 0.0
	var tween := line.create_tween()
	tween.tween_property(line, 'modulate:a', 1.0, 0.2)
	tween.tween_interval(LINE_TIME)
	tween.tween_property(line, 'modulate:a', 0.0, LINE_FADE)
	tween.tween_callback(line.queue_free)


## Põe a mensagem no fim do texto aberto. O que os jogadores escrevem entra pelo
## add_text, que não lê BBCode.
func _write(message: Dictionary) -> void:
	if _written:
		_log.newline()
	_written = true
	if _log.get_paragraph_count() > LOG_MAX:
		_log.remove_paragraph(0)
	_log.push_color(TIME_COLOR)
	_log.add_text(message.time + ' ')
	_log.pop()
	_log.push_color(_colorOf(_channel))
	if message.sender == _session.playerName:
		_log.add_text(message.sender + ': ')
	elif message.sender:
		_log.push_meta(message.sender, RichTextLabel.META_UNDERLINE_ON_HOVER, tr('Click to whisper'))
		_log.add_text(message.sender)
		_log.pop()
		_log.add_text(': ')
	_log.add_text(message.text)
	_log.pop()


func _colorOf(channel: String) -> Color:
	return COLORS.get(channel, COLORS.get(channel.left(1), Color.WHITE))


# --- As abas ----------------------------------------------------------------

func _titleOf(channel: String) -> String:
	if channel == '':
		return tr('General')
	return tr('Debug') if channel == DEBUG else channel.trim_prefix(WHISPER)


func _addTab(channel: String) -> void:
	if channel in _channels:
		return
	_channels.append(channel)
	_logs[channel] = []
	_tabs.add_tab(_titleOf(channel))
	if channel.begins_with(WHISPER):
		_tabs.set_tab_tooltip(_tabs.tab_count - 1, tr('Right-click: close'))


func _select(channel: String) -> void:
	_addTab(channel)
	var index := _channels.find(channel)
	if _tabs.current_tab == index:
		_onTabChanged(index)
	else:
		_tabs.current_tab = index


func _onTabChanged(index: int) -> void:
	if index < 0 or index >= _channels.size():
		return
	var channel := _channels[index]
	if _unread.erase(channel):
		_refreshUnread()
	if channel != _channel:
		_channel = channel
		_rewrite()


func _rewrite() -> void:
	_log.clear()
	_written = false
	for message: Dictionary in _logs[_channel]:
		_write(message)


## O botão direito fecha a conversa particular.
func _closeTab(index: int) -> void:
	var channel := _channels[index]
	if not channel.begins_with(WHISPER):
		return
	if channel == _channel:
		_select('')
	_channels.remove_at(index)
	_logs.erase(channel)
	_unread.erase(channel)
	_tabs.remove_tab(index)
	_refreshUnread()


## As não lidas: o número na aba e, com o chat fechado, o botão no canto.
func _refreshUnread() -> void:
	for button in _pending.get_children().slice(1):  # o primeiro é o Chat
		_pending.remove_child(button)
		button.queue_free()
	for i in _channels.size():
		var channel := _channels[i]
		var title := _titleOf(channel)
		if channel in _unread:
			title = '%s (%d)' % [title, _unread[channel]]
			var button := Button.new()
			button.text = title
			button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			button.focus_mode = Control.FOCUS_NONE
			button.add_theme_color_override('font_color', _colorOf(channel))
			button.pressed.connect(open.bind(channel))
			_pending.add_child(button)
		_tabs.set_tab_title(i, title)


# --- Teclado e mouse --------------------------------------------------------

## As teclas ficam com o texto enquanto o chat está aberto.
func _grabKeys() -> void:
	if not isOpen():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != _input:
		_heir = focused
	_input.grab_focus()
	# com uma seta apertada (andando), só o foco não começa a edição
	_input.edit()


## Algo pegou o foco no meio da digitação (ex.: o Reviver): recebe ao fechar.
func _onFocusLost() -> void:
	if isOpen():
		_grabKeys.call_deferred()


func _onInputKey(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed:
		return
	match event.physical_keycode:
		KEY_ENTER, KEY_KP_ENTER when event.echo:
			pass  # o Enter que abriu, ainda segurado
		KEY_ENTER, KEY_KP_ENTER:
			var text := _input.text
			_input.clear()
			close()
			send(text)
		KEY_ESCAPE:
			close()
		KEY_TAB:
			_select(_channels[posmod(_channels.find(_channel) + (-1 if event.shift_pressed else 1), _channels.size())])
		KEY_UP, KEY_DOWN:
			pass  # senão, o foco vai para outro controle
		_:
			return
	_input.accept_event()


## O que o texto não usou (o Ctrl, que ataca) também não chega ao jogo. As F
## continuam valendo.
func _unhandled_key_input(event: InputEvent) -> void:
	if isOpen() and event.is_pressed() and not (event.physical_keycode >= KEY_F1 and event.physical_keycode <= KEY_F12):
		get_viewport().set_input_as_handled()


## Arrastar rola o texto (a roda também).
func _onLogInput(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_dragged = 0.0
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_dragged += absf(event.relative.y)
		if _dragged > DRAG:
			_log.get_v_scroll_bar().value -= event.relative.y


func _onNameClicked(sender: Variant) -> void:
	if _dragged <= DRAG:
		_select(WHISPER + str(sender))


## A largura da tela, e as linhas acima dos botões e da barra de atalhos.
func _fit() -> void:
	var width := minf(size.x - 2 * MARGIN, WIDTH_MAX * contentScale)
	_panel.offset_right = _panel.offset_left + width
	_panel.offset_top = _panel.offset_bottom - minf(size.y - 2 * MARGIN, HEIGHT * contentScale)
	var room := barLeft - 2 * MARGIN
	var beside := room >= (%open as Button).get_combined_minimum_size().x
	_pending.offset_right = _pending.offset_left + minf(room if beside else width, PENDING_WIDTH * contentScale)
	_pending.offset_bottom = -MARGIN if beside else -(barHeight + 2 * MARGIN)
	_pending.offset_top = _pending.offset_bottom
	_lines.offset_right = _lines.offset_left + width
	_lines.offset_bottom = -(maxf(barHeight + MARGIN, _pending.size.y - _pending.offset_bottom) + MARGIN)
	_lines.offset_top = _lines.offset_bottom
