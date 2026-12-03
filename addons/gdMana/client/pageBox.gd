class_name PageBox extends PanelContainer

## Janela de página: um texto maior que uma fala, em Markdown e com rolagem
## (livro, tabela, tutorial). Como a DialogBox, não conhece o NPC nem o canal:
## recebe o texto e responde com os sinais.
##
## O título da janela é o "# Título" da primeira linha do texto. As setas, Page
## Up/Down, Home e End rolam; ui_cancel (Esc) ou o botão fecham.

## O jogador fechou a página.
signal closed
## O jogador clicou num link que o servidor responde ("page:..." ou "op:..."). Até
## o próximo open() ou dismiss(), a janela não aceita outro link nem fecha (a
## resposta pode demorar).
signal pageRequested(target: String)
## O jogador clicou num link de outro tipo. A janela não abre nada sozinha: quem
## a usa decide o que fazer com o alvo.
signal linkClicked(target: String)

## As cores, os tamanhos e o `imageOf` (as imagens do texto).
var markdown := Markdown.new()
## Seguiu um link e ainda não veio a resposta.
var _waiting := false

@onready var titleLabel: Label = %titleLabel
@onready var textLabel: RichTextLabel = %textLabel
@onready var closeButton: Button = %closeButton

func _ready() -> void:
	closeButton.pressed.connect(close)
	textLabel.meta_clicked.connect(func(meta: Variant) -> void: _onLink(str(meta)))
	hide()

## Mostra a página, do começo. Com outra aberta, só troca o texto (sem `closed`).
func open(text: String) -> void:
	_waiting = false
	text = text.strip_edges()
	var firstLine := text.get_slice('\n', 0)
	var hasTitle := firstLine.begins_with('# ')
	titleLabel.text = Markdown.unescape(firstLine.substr(2).strip_edges()) if hasTitle else ''
	markdown.render(text.substr(firstLine.length()) if hasTitle else text, textLabel)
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

func _onLink(target: String) -> void:
	if _waiting: return
	if not DialogChannel.isPageLink(target):
		linkClicked.emit(target)
		return
	_waiting = true
	pageRequested.emit(target)

## A roda do mouse no começo ou no fim do texto não passa para o jogo (o zoom).
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton: accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed('ui_cancel'):
		get_viewport().set_input_as_handled()
		close()
