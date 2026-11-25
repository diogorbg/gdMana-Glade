class_name DialogBox extends PanelContainer

## Caixa de diálogo do cliente: mostra as falas uma por vez (paginação), com
## máquina de escrever, e os botões de próximo, fechar e opções.
##
## Não conhece o NPC nem o DialogChannel: recebe falas e pedidos e responde
## com os sinais `advanced` e `chose`. Quem liga a caixa ao NPC é o UiChannel
## (local) ou, no futuro, o cliente de rede.
##
## As falas chegam sem pausa (dialog() não pausa) e ficam numa fila. O
## jogador avança com clique, ui_accept ou o botão; um clique durante a
## máquina de escrever só completa o texto. O pedido do script (próximo,
## fechar, opções) só aparece depois da última fala da fila.
##
## Se o jogador já passou a fala e o script ainda não pediu nada (ex.: um
## timer depois de next()), a caixa mostra `waitingText` animado no lugar do
## texto antigo, como o "digitando..." de um chat. Isso também vale logo
## depois de escolher uma opção, enquanto o servidor não responde. Se o
## script pedir next() ou close() sem fala nova, `waitingText` fica parado com
## o botão de próximo ou fechar, só para o jogador saber que deve passar.
##
## O texto é BBCode (no lugar do mesc do eAthena): "[color=#ff6b6b]...[/color]".

## O jogador pediu para seguir depois de um begin/waitNext/waitClose.
signal advanced
## O jogador escolheu a opção `index` (na lista de showOptions).
signal chose(index: int)
## A caixa fechou no fim da conversa.
signal closed

enum _Pending { NONE, NEXT, CLOSE, OPTIONS, END }

## Letras por segundo da máquina de escrever (0 = texto inteiro na hora).
@export var charsPerSecond := 40.0
## Formato das falas de narração (DialogChannel.Style.NARRATION); %s = texto.
@export var narrationFormat := '[i][color=#b8b8b8]%s[/color][/i]'
## Mostrado enquanto o NPC não manda nada (uma letra a mais a cada `waitingStep`).
@export var waitingText := '...'
## Segundos por letra da animação de espera.
@export var waitingStep := 0.3

@onready var nameLabel: Label = %nameLabel
@onready var textLabel: RichTextLabel = %textLabel
@onready var options: VBoxContainer = %options
@onready var nextButton: Button = %nextButton
@onready var closeButton: Button = %closeButton

var _queue: Array[Dictionary] = []
var _pending := _Pending.NONE
var _optionTexts := PackedStringArray()
## A fala na tela ainda não foi passada pelo jogador.
var _hasPage := false
var _tween: Tween
## Animação de espera rodando (null = sem espera).
var _waitTween: Tween
## Texto da última fala, para voltar se a espera acabar sem fala nova.
var _pageText := ''

func _ready() -> void:
	nextButton.pressed.connect(_onAdvanceInput)
	closeButton.pressed.connect(_onAdvanceInput)
	textLabel.bbcode_enabled = true
	hide()
	_refresh()

# --- pedidos (UiChannel ou rede) ------------------------------------------

## Começo de uma conversa: descarta o que sobrou da anterior.
func begin() -> void:
	_stopTyping()
	_queue.clear()
	_pending = _Pending.NONE
	_hasPage = false
	_stopWaiting()
	nameLabel.text = ''
	textLabel.text = ''
	_pageText = ''
	_clearOptions()
	_refresh()

## Falas no formato do DialogChannel.showLines ({'name', 'text', 'style'?}).
func addLines(lines: Array[Dictionary]) -> void:
	_queue.append_array(lines)
	if not _hasPage: _showNextPage()
	else: _refresh()

## O script pausou (next): mostra "próximo" depois da última fala. Sem fala
## nova para ler, mostra `waitingText` parado (ver _isBlankWait).
func waitNext() -> void:
	_pending = _Pending.NEXT
	if _isBlankWait(): show() # pode estar fechada (close() ou começo da conversa)
	_refresh()

## O script pediu "fechar" (close): a caixa some quando o jogador clicar. Sem
## fala nova para ler, mostra `waitingText` parado, como em waitNext.
func waitClose() -> void:
	_pending = _Pending.CLOSE
	if _isBlankWait(): show()
	_refresh()

## Opções para o jogador escolher, depois da última fala.
func showOptions(texts: PackedStringArray) -> void:
	_pending = _Pending.OPTIONS
	_optionTexts = texts
	_refresh()

## Fim da conversa. Cancelada = fecha na hora. Senão, se ainda há fala para
## ler, deixa o jogador terminar e mostra "fechar".
func finish(cancelled: bool) -> void:
	if cancelled or not visible or (_queue.is_empty() and not _hasPage):
		_close()
		return
	_pending = _Pending.END
	_refresh()

# --- entrada do jogador ---------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_onAdvanceInput()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed('ui_accept'):
		get_viewport().set_input_as_handled()
		_onAdvanceInput()

## Clique, ui_accept ou botão: completa o texto, passa a fala ou responde.
func _onAdvanceInput() -> void:
	if _isTyping():
		_stopTyping()
		_refresh()
		return
	if not _queue.is_empty():
		_showNextPage()
		return
	match _pending:
		_Pending.NEXT:
			_pending = _Pending.NONE
			_hasPage = false # a próxima fala que chegar já aparece
			_refresh()
			advanced.emit() # o script pode voltar a falar aqui dentro
		_Pending.CLOSE:
			_pending = _Pending.NONE
			_hasPage = false
			hide()
			_refresh()
			advanced.emit()
		_Pending.END:
			_close()
		_Pending.NONE:
			_hasPage = false # já leu: a próxima fala aparece quando chegar
			_refresh()
		# OPTIONS: só pelos botões

func _onOptionPressed(index: int) -> void:
	if _pending != _Pending.OPTIONS: return
	_pending = _Pending.NONE
	_hasPage = false
	_clearOptions()
	_refresh()
	chose.emit(index)

# --- interno --------------------------------------------------------------

func _showNextPage() -> void:
	if _queue.is_empty(): return
	_stopWaiting()
	var l: Dictionary = _queue.pop_front()
	var narration: bool = l.get('style', DialogChannel.Style.SPEECH) == DialogChannel.Style.NARRATION
	nameLabel.text = '' if narration else String(l.get('name', ''))
	_pageText = narrationFormat % l.text if narration else String(l.text)
	textLabel.text = _pageText
	_hasPage = true
	show()
	_startTyping()
	_refresh()

func _startTyping() -> void:
	_stopTyping()
	var count := textLabel.get_total_character_count()
	if charsPerSecond <= 0 or count == 0:
		return
	textLabel.visible_characters = 0
	_tween = create_tween()
	_tween.tween_property(textLabel, 'visible_ratio', 1.0, count / charsPerSecond)
	_tween.finished.connect(_refresh)

func _isTyping() -> bool:
	return _tween != null and _tween.is_running()

## Para a máquina de escrever com o texto inteiro à mostra.
func _stopTyping() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	# visible_characters, não visible_ratio = 1.0: a espera termina com todas
	# as letras do waitingText, e aí o ratio já é 1.0 e a Godot ignora a troca
	# (a fala seguinte ficaria cortada no tamanho do waitingText)
	textLabel.visible_characters = -1

## O jogador já passou a fala e o script ainda não mandou nada.
func _shouldWait() -> bool:
	return visible and not _hasPage and _queue.is_empty() and _pending == _Pending.NONE

## O script pediu "próximo" ou "fechar" sem mandar fala nova (ex.: uma opção
## sem resposta seguida de next()): a fala antiga já foi lida, então a caixa
## mostra `waitingText` parado, só para o jogador saber que deve passar.
func _isBlankWait() -> bool:
	return not _hasPage and _queue.is_empty() and _pending in [_Pending.NEXT, _Pending.CLOSE]

func _startWaiting() -> void:
	if _waitTween: return
	_stopTyping()
	textLabel.text = waitingText
	var count := textLabel.get_total_character_count()
	textLabel.visible_characters = 0
	_waitTween = create_tween().set_loops()
	for i in count:
		_waitTween.tween_property(textLabel, 'visible_characters', i + 1, 0.0).set_delay(waitingStep)
	_waitTween.tween_property(textLabel, 'visible_characters', 0, 0.0).set_delay(waitingStep)

## Para a espera. Sem fala nova (ex.: next() e depois select()), volta a última.
func _stopWaiting() -> void:
	if not _waitTween: return
	_waitTween.kill()
	_waitTween = null
	textLabel.text = _pageText
	textLabel.visible_characters = -1 # ver _stopTyping

## Mostra o botão ou as opções conforme a fila e o pedido do script.
func _refresh() -> void:
	if _shouldWait(): _startWaiting()
	else: _stopWaiting()
	if _isBlankWait(): textLabel.text = waitingText
	var typed := not _isTyping()
	var drained := typed and _queue.is_empty()
	nextButton.visible = typed and (not _queue.is_empty() or _pending == _Pending.NEXT)
	closeButton.visible = drained and _pending in [_Pending.CLOSE, _Pending.END]
	var wantOptions := drained and _pending == _Pending.OPTIONS
	if wantOptions and options.get_child_count() == 0: _buildOptions()
	options.visible = wantOptions
	nameLabel.visible = nameLabel.text != ''
	# foco para o teclado (ui_accept) cair no botão certo
	if not visible: return
	if wantOptions: (options.get_child(0) as Button).grab_focus.call_deferred()
	elif nextButton.visible: nextButton.grab_focus.call_deferred()
	elif closeButton.visible: closeButton.grab_focus.call_deferred()

func _buildOptions() -> void:
	for i in _optionTexts.size():
		var b := Button.new()
		b.text = DialogChannel.plainText(_optionTexts[i]) # Button não mostra BBCode
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # já vem traduzido do NPC
		b.pressed.connect(_onOptionPressed.bind(i))
		options.add_child(b)

func _clearOptions() -> void:
	_optionTexts = PackedStringArray()
	for c in options.get_children():
		options.remove_child(c)
		c.queue_free()

func _close() -> void:
	hide() # antes do begin(), para o _refresh não começar a espera
	begin()
	closed.emit()
