class_name PageBox extends PanelContainer

## Janela de página: um texto maior que uma fala, em Markdown e com rolagem
## (livro, tabela, tutorial). Como a DialogBox, não conhece o NPC nem o canal:
## recebe o texto e responde com os sinais.
##
## O título da janela é o "# Título" da primeira linha do texto. As setas, Page
## Up/Down, Home e End rolam; ui_cancel (Esc) ou o botão fecham.

## O jogador fechou a página.
signal closed
## O jogador clicou num link. A janela não abre nada sozinha: quem a usa decide
## o que fazer com o alvo (ex.: "page:lilit_2").
signal linkClicked(target: String)

## As cores, os tamanhos e o `imageOf` (as imagens do texto).
var markdown := Markdown.new()

@onready var titleLabel: Label = %titleLabel
@onready var textLabel: RichTextLabel = %textLabel
@onready var closeButton: Button = %closeButton

func _ready() -> void:
	closeButton.pressed.connect(close)
	textLabel.meta_clicked.connect(func(meta: Variant) -> void: linkClicked.emit(str(meta)))
	hide()

## Mostra a página, do começo. Com outra aberta, só troca o texto (sem `closed`).
func open(text: String) -> void:
	text = text.strip_edges()
	var firstLine := text.get_slice('\n', 0)
	var hasTitle := firstLine.begins_with('# ')
	titleLabel.text = firstLine.substr(2).strip_edges() if hasTitle else ''
	markdown.render(text.substr(firstLine.length()) if hasTitle else text, textLabel)
	textLabel.scroll_to_line(0)
	show()
	textLabel.grab_focus() # as teclas de rolagem são da RichTextLabel

func close() -> void:
	if not visible: return
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed('ui_cancel'):
		get_viewport().set_input_as_handled()
		close()
