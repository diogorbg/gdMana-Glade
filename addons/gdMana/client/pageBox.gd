class_name PageBox extends PanelContainer

## Janela de página: um texto maior que uma fala, em Markdown e com rolagem
## (livro, tabela, tutorial). Como a DialogBox, não conhece o NPC nem o canal:
## recebe o texto e responde com os sinais.
##
## O título da janela é o "# Título" da primeira linha do texto. As setas, Page
## Up/Down, Home e End rolam, e também segurar e arrastar o texto; ui_cancel (Esc)
## ou o botão fecham.

## O jogador fechou a página.
signal closed
## O jogador clicou num link que o servidor responde ("page:..." ou "op:..."). Até
## o próximo open() ou dismiss(), a janela não aceita outro link nem fecha (a
## resposta pode demorar).
signal pageRequested(target: String)
## O jogador clicou num link de outro tipo. A janela não abre nada sozinha: quem
## a usa decide o que fazer com o alvo.
signal linkClicked(target: String)

## Quanto o ponteiro anda (em pixels) até o clique virar arrasto.
const DRAG_THRESHOLD := 8.0
## O atrito do embalo depois de soltar: maior para antes.
const GLIDE_FRICTION := 4.0
## Abaixo disto (pixels por segundo), o embalo acaba.
const GLIDE_MIN_SPEED := 20.0

## Entre a janela e a beirada da tela, em pixels.
const SCREEN_MARGIN := 16.0

## O tamanho das letras e das imagens (ver ContentScale). A janela cresce junto,
## até onde a tela deixa.
@export var contentScale := 1.0:
	set(value):
		contentScale = value
		if is_node_ready(): _applyScale()

## As cores, os tamanhos e o `imageOf` (as imagens do texto).
var markdown := Markdown.new()
## O texto na janela, sem o título, e o tamanho dela na cena.
var _text := ''
var _baseSize := Vector2.ZERO
## Seguiu um link e ainda não veio a resposta.
var _waiting := false

## O botão desceu no texto e não subiu.
var _holding := false
## O toque atual rola o texto: ao soltar, não clica em link.
var _dragging := false
var _dragStartY := 0.0
## A rolagem com fração (a barra arredonda), a do quadro anterior e a que ficou na barra.
var _scroll := 0.0
var _lastScroll := 0.0
var _barValue := 0.0
## Pixels por segundo.
var _scrollSpeed := 0.0

@onready var titleLabel: Label = %titleLabel
@onready var textLabel: RichTextLabel = %textLabel
@onready var closeButton: Button = %closeButton

func _ready() -> void:
	closeButton.pressed.connect(close)
	textLabel.meta_clicked.connect(func(meta: Variant) -> void: _onLink(str(meta)))
	textLabel.gui_input.connect(_onTextInput)
	hidden.connect(_stopScroll)
	_baseSize = Vector2(offset_right - offset_left, offset_bottom - offset_top)
	get_viewport().size_changed.connect(_fit)
	_applyScale()
	set_process(false)
	hide()

## Mostra a página, do começo. Com outra aberta, só troca o texto (sem `closed`).
func open(text: String) -> void:
	_waiting = false
	_stopScroll()
	text = text.strip_edges()
	var firstLine := text.get_slice('\n', 0)
	var hasTitle := firstLine.begins_with('# ')
	titleLabel.text = Markdown.unescape(firstLine.substr(2).strip_edges()) if hasTitle else ''
	_text = text.substr(firstLine.length()) if hasTitle else text
	markdown.render(_text, textLabel)
	textLabel.scroll_to_line(0)
	show()
	textLabel.grab_focus() # as teclas de rolagem são da RichTextLabel

func close() -> void:
	if not visible or _waiting: return
	hide()
	closed.emit()

## Some sem o `closed` (a conversa seguiu ou foi cancelada).
func dismiss() -> void:
	_waiting = false
	hide()

## Some quando a [param box] aparece ou a conversa dela acaba: depois de um link
## "op:...", o script pode não abrir outra página.
func giveWayTo(box: DialogBox) -> void:
	if box.closed.is_connected(dismiss): return
	box.closed.connect(dismiss)
	box.visibility_changed.connect(func() -> void: if box.visible: dismiss())

func _applyScale() -> void:
	ContentScale.apply(self, contentScale)
	markdown.imageScale = contentScale
	_fit()
	if visible: markdown.render(_text, textLabel)

## No meio da tela, como na cena.
func _fit() -> void:
	var room := get_viewport_rect().size - Vector2.ONE * 2 * SCREEN_MARGIN
	var half := ((_baseSize * contentScale).min(room) / 2.0).floor()
	offset_left = -half.x
	offset_right = half.x
	offset_top = -half.y
	offset_bottom = half.y

func _onLink(target: String) -> void:
	if _waiting: return
	if not DialogChannel.isPageLink(target):
		linkClicked.emit(target)
		return
	_waiting = true
	pageRequested.emit(target)

## Arrastar o texto, como no celular. O toque chega aqui como mouse
## (`emulate_mouse_from_touch`, ligado por padrão).
func _onTextInput(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			var gliding := is_processing()
			_stopScroll()
			_holding = true
			_dragging = gliding # o toque que para o embalo não clica
			_dragStartY = button.position.y
		else:
			if _dragging: textLabel.accept_event() # senão, clicaria no link
			_holding = false
			_dragging = false
		return
	var motion := event as InputEventMouseMotion
	if not motion or not _holding: return
	if is_processing():
		_scrollBy(-motion.relative.y)
	elif absf(motion.position.y - _dragStartY) >= DRAG_THRESHOLD and _maxScroll() > 0.0:
		_dragging = true
		_scroll = textLabel.get_v_scroll_bar().value
		_lastScroll = _scroll
		_barValue = _scroll
		set_process(true)

## Só roda durante o arrasto, para medir a velocidade, e no embalo.
func _process(delta: float) -> void:
	if _holding:
		_scrollSpeed = lerpf(_scrollSpeed, (_scroll - _lastScroll) / maxf(delta, 0.001), 1.0 - exp(-20.0 * delta))
		_lastScroll = _scroll
		return
	# a roda, as teclas ou a barra mexeram na rolagem: valem elas
	if textLabel.get_v_scroll_bar().value != _barValue or absf(_scrollSpeed) < GLIDE_MIN_SPEED:
		_stopScroll()
		return
	_scrollBy(_scrollSpeed * delta)
	_scrollSpeed *= exp(-GLIDE_FRICTION * delta)
	if _scroll <= 0.0 or _scroll >= _maxScroll(): _stopScroll()

func _scrollBy(pixels: float) -> void:
	var bar := textLabel.get_v_scroll_bar()
	_scroll = clampf(_scroll + pixels, 0.0, _maxScroll())
	bar.value = _scroll
	_barValue = bar.value

func _maxScroll() -> float:
	var bar := textLabel.get_v_scroll_bar()
	return maxf(bar.max_value - bar.page, 0.0)

func _stopScroll() -> void:
	_holding = false
	_dragging = false
	_scrollSpeed = 0.0
	set_process(false)

## A roda do mouse no começo ou no fim do texto não passa para o jogo.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton: accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed('ui_cancel'):
		get_viewport().set_input_as_handled()
		close()
