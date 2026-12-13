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
## Fala longa que não cabe na caixa é dividida em páginas, pelas linhas que
## cabem na altura do texto: o jogador passa uma página por vez, como uma
## fala. Não há barra de rolagem.
##
## Se o jogador já passou a fala e o script ainda não pediu nada (ex.: um
## timer depois de next()), a caixa mostra `waitingText` animado no lugar do
## texto antigo, como o "digitando..." de um chat. Isso também vale logo
## depois de escolher uma opção, enquanto o servidor não responde. Se o
## script pedir next() ou close() sem fala nova, `waitingText` fica parado com
## o botão de próximo ou fechar, só para o jogador saber que deve passar.
##
## O avançar age ao apertar (a caixa e os botões de próximo e fechar; as
## opções, ao soltar). Segurar o aperto (ui_accept ou o botão esquerdo do
## mouse em cima da caixa) por `holdDelay` segundos termina a máquina de
## escrever da fala que ele mostrou, como um segundo clique, mas nunca passa a
## fala: com dois cliques, o segundo pode chegar depois de uma fala curta
## terminar de escrever e pulá-la. Enquanto segura, a fala que chegar também
## aparece inteira.
##
## O texto é BBCode (no lugar do mesc do eAthena): "[color=#ff6b6b]...[/color]".

## O jogador pediu para seguir depois de um begin/waitNext/waitClose.
signal advanced
## O jogador escolheu a opção `index` (na lista de showOptions).
signal chose(index: int)
## A caixa fechou no fim da conversa.
signal closed

enum _Pending { NONE, NEXT, CLOSE, OPTIONS, PAGE, END }

## Letras por segundo da máquina de escrever (0 = texto inteiro na hora).
@export var charsPerSecond := 40.0
## Formato das falas de narração (DialogChannel.Style.NARRATION); %s = texto.
@export var narrationFormat := '[i][color=#b8b8b8]%s[/color][/i]'
## Mostrado enquanto o NPC não manda nada (uma letra a mais a cada `waitingStep`).
@export var waitingText := '...'
## Segundos por letra da animação de espera.
@export var waitingStep := 0.3
## Avisa (ManaLog.warning) quando uma fala não coube e foi paginada: o ideal é
## cortá-la no script (duas falas) ou com [page] (DialogChannel.PAGE_BREAK),
## que também serve na tradução.
@export var warnOverflow := true
## Segundos segurando o avançar até terminar a máquina de escrever (0 = desliga).
@export var holdDelay := 0.6
## O tamanho das letras (ver ContentScale). A caixa cresce junto, e a fala na
## tela é paginada de novo.
@export var contentScale := 1.0:
	set(value):
		contentScale = value
		if is_node_ready(): _applyScale()

@onready var nameLabel: Label = %nameLabel
@onready var textLabel: RichTextLabel = %textLabel
@onready var options: VBoxContainer = %options
@onready var optionsScroll: ScrollContainer = %optionsScroll
@onready var nextButton: Button = %nextButton
@onready var closeButton: Button = %closeButton

var _queue: Array[Dictionary] = []
var _pending := _Pending.NONE
var _optionTexts := PackedStringArray()
## Abre a página pedida no waitPage.
var _openPage := Callable()
## A fala na tela ainda não foi passada pelo jogador (até a última página).
var _hasLine := false
var _tween: Tween
## Animação de espera rodando (null = sem espera).
var _waitTween: Tween
## Texto da última fala, para voltar se a espera acabar sem fala nova.
var _lineText := ''
## Linhas (já quebradas) e letras da fala no textLabel, sem o enchimento do
## fim. 0 linhas = o textLabel mostra outra coisa (vazio ou `waitingText`).
var _lineCount := 0
var _charCount := 0
## Página na tela: da linha `_pageFirst` até antes de `_pageEnd`.
var _pageFirst := 0
var _pageEnd := 0
## A mesma página em letras (fim -1 = até o fim da fala), para achá-la de
## novo se a largura mudar a quebra das linhas.
var _pageChars := Vector2i.ZERO
## Quadro em que a página foi mostrada: o layout da caixa (containers, que
## são deferred) só assenta depois, e até lá a página pode ser refeita.
var _pageFrame := -10
## custom_minimum_size.y do textLabel, sem as opções na tela (ver _refresh).
var _textMinHeight := 0.0
## A altura da caixa na cena.
var _baseHeight := 0.0
## Segundos segurando o avançar (-1 = solto, ou o aperto começou com a caixa
## fechada) e se o aperto é do mouse (senão, do ui_accept).
var _holdTime := -1.0
var _holdMouse := false

func _ready() -> void:
	nextButton.pressed.connect(_onAdvanceInput)
	closeButton.pressed.connect(_onAdvanceInput)
	# avançam ao apertar, como o clique na caixa: o aperto passa a fala e,
	# segurando, a máquina de escrever da seguinte termina (ver holdDelay).
	# Sem foco: o ui_accept é da caixa (_unhandled_input), senão o botão com
	# foco avançaria de novo.
	for b: Button in [nextButton, closeButton]:
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.focus_mode = Control.FOCUS_NONE
	textLabel.bbcode_enabled = true
	# a página é escolhida por código (scroll_to_line): sem barra nem roda do mouse
	textLabel.scroll_active = false
	# a quebra das linhas leva em conta o texto inteiro, mesmo com letras
	# escondidas: as páginas não mudam enquanto a máquina de escrever roda
	textLabel.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	# deferred: o resized chega antes de a RichTextLabel invalidar as linhas
	textLabel.resized.connect(_onTextResized, CONNECT_DEFERRED)
	_baseHeight = offset_bottom - offset_top
	get_viewport().size_changed.connect(_fitOptions)
	hide()
	_applyScale()

# --- pedidos (UiChannel ou rede) ------------------------------------------

## Começo de uma conversa: descarta o que sobrou da anterior.
func begin() -> void:
	_stopTyping()
	_queue.clear()
	_pending = _Pending.NONE
	_openPage = Callable()
	_hasLine = false
	_stopWaiting()
	nameLabel.text = ''
	_lineText = ''
	_setOtherText('')
	_clearOptions()
	_refresh()

## Falas no formato do DialogChannel.showLines ({'name', 'text', 'style'?}).
func addLines(lines: Array[Dictionary]) -> void:
	_queue.append_array(lines)
	if not _hasLine: _showNextLine()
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
	if not _hasLine and _queue.is_empty(): show() # pode estar fechada (close() ou página)
	_refresh()

## O script pediu uma página: depois da última fala, a caixa some e chama
## `open`, que mostra a página. Ela volta com a próxima fala ou pedido.
func waitPage(open: Callable) -> void:
	_pending = _Pending.PAGE
	_openPage = open
	if _hasLine or not _queue.is_empty(): _refresh()
	else: _givePlaceToPage()

## Fim da conversa. Cancelada = fecha na hora. Senão, se ainda há fala para
## ler, deixa o jogador terminar e mostra "fechar".
func finish(cancelled: bool) -> void:
	if cancelled or not visible or (_queue.is_empty() and not _hasLine):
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

## Só observa (não consome) o apertar e o soltar, para o segurar: o aperto
## pode ir para a caixa, para um botão com foco ou para o _unhandled_input.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var mouse := button != null and button.button_index == MOUSE_BUTTON_LEFT
	if not mouse and not (event.is_action('ui_accept') and not event.is_echo()):
		return
	if event.is_pressed():
		var inside := not mouse or get_global_rect().has_point(button.position)
		if visible and inside and _holdTime < 0.0:
			_holdTime = 0.0
			_holdMouse = mouse
	elif mouse == _holdMouse:
		_holdTime = -1.0

func _process(delta: float) -> void:
	if _holdTime < 0.0: return
	if not visible:
		_holdTime = -1.0 # fechou: a próxima vez precisa de outro aperto
		return
	_holdTime += delta
	if holdDelay > 0.0 and _holdTime >= holdDelay and _isTyping():
		_stopTyping()
		_refresh()

## Clique, ui_accept ou botão: completa o texto, passa a página ou a fala, ou
## responde ao script.
func _onAdvanceInput() -> void:
	if _isTyping():
		_stopTyping()
		_refresh()
		return
	if _hasMorePages():
		# aqui, e não ao mostrar a fala: só então o layout com certeza já assentou
		if warnOverflow and _pageFirst == 0: _warnOverflow()
		_showPage(_pageEnd)
		_pageFrame = Engine.get_process_frames()
		_startTyping()
		_refresh()
		return
	if not _queue.is_empty():
		_showNextLine()
		return
	match _pending:
		_Pending.NEXT:
			_pending = _Pending.NONE
			_hasLine = false # a próxima fala que chegar já aparece
			_refresh()
			advanced.emit() # o script pode voltar a falar aqui dentro
		_Pending.CLOSE:
			_pending = _Pending.NONE
			_hasLine = false
			hide()
			_refresh()
			advanced.emit()
		_Pending.PAGE:
			_givePlaceToPage()
		_Pending.END:
			_close()
		_Pending.NONE:
			_hasLine = false # já leu: a próxima fala aparece quando chegar
			_refresh()
		# OPTIONS: só pelos botões

func _onOptionPressed(index: int) -> void:
	if _pending != _Pending.OPTIONS: return
	_pending = _Pending.NONE
	_hasLine = false
	_clearOptions()
	_refresh()
	chose.emit(index)

# --- interno --------------------------------------------------------------

func _applyScale() -> void:
	ContentScale.apply(self, contentScale)
	_textMinHeight = textLabel.custom_minimum_size.y
	# a linha dos botões não encolhe quando eles somem (máquina de escrever),
	# senão o texto ganha altura e, quando o botão volta, a página não cabe
	var buttons := nextButton.get_parent() as Control
	buttons.custom_minimum_size.y = maxf(nextButton.get_combined_minimum_size().y,
		closeButton.get_combined_minimum_size().y)
	if anchor_top == anchor_bottom: # senão, quem manda na altura é a tela
		var gaps := _gapsHeight()
		offset_top = offset_bottom - roundf(gaps + (_baseHeight - gaps) * contentScale)
	# com outra letra, a página na tela é refeita a partir da mesma letra
	_pageFrame = Engine.get_process_frames()
	_onTextResized.call_deferred()
	_refresh()
	if optionsScroll.visible and _lineCount > 0: # a página inteira continua acima delas
		_countLines()
		var first := textLabel.get_character_line(_pageChars.x)
		var height := textLabel.get_line_offset(_lineCount - 1) + textLabel.get_line_height(_lineCount - 1) \
			- textLabel.get_line_offset(first)
		textLabel.custom_minimum_size.y = maxf(_textMinHeight, ceilf(height))
		_fitOptions()

func _givePlaceToPage() -> void:
	_pending = _Pending.NONE
	_hasLine = false
	hide()
	_refresh()
	var open := _openPage
	_openPage = Callable()
	open.call()

func _showNextLine() -> void:
	if _queue.is_empty(): return
	_stopWaiting()
	var l: Dictionary = _queue.pop_front()
	var narration: bool = l.get('style', DialogChannel.Style.SPEECH) == DialogChannel.Style.NARRATION
	nameLabel.text = '' if narration else String(l.get('name', ''))
	nameLabel.visible = nameLabel.text != '' # já aqui: muda a altura do texto
	_lineText = narrationFormat % l.text if narration else String(l.text)
	_loadLine()
	_hasLine = true
	show()
	_showPage(0)
	_pageFrame = Engine.get_process_frames()
	_startTyping()
	_refresh()

## A fala na tela não coube (uma vez por fala, ao passar da primeira página).
func _warnOverflow() -> void:
	var text := textLabel.get_parsed_text().strip_edges().replace('\n', ' ')
	if text.length() > 60: text = text.left(60) + '...'
	var who := '%s: ' % nameLabel.text if nameLabel.text else ''
	ManaLog.warning('A fala não coube na caixa e foi paginada (%d linhas, cabem %d): "%s%s". Corte em duas falas no script ou use %s no texto ou na tradução.'
		% [_lineCount, _pageEnd, who, text, DialogChannel.PAGE_BREAK])

## Põe `_lineText` no textLabel e mede a fala.
func _loadLine() -> void:
	if _lineText.is_empty():
		_setOtherText('')
		return
	textLabel.text = '' # set_text ignora o mesmo texto, e o enchimento ficaria
	textLabel.text = _lineText
	_charCount = textLabel.get_total_character_count()
	_countLines()

## Linhas da fala na largura atual (sem o enchimento do fim).
func _countLines() -> void:
	_lineCount = textLabel.get_character_line(_charCount - 1) + 1 if _charCount > 0 else 1

## Texto que não é fala (vazio ou `waitingText`): sem páginas.
func _setOtherText(text: String) -> void:
	textLabel.text = text
	_lineCount = 0

## A fala tem mais páginas depois da que está na tela.
func _hasMorePages() -> bool:
	return _hasLine and _lineCount > 0 and _pageEnd < _lineCount

## Escolhe a página que começa na linha `first` e rola até ela. As letras
## visíveis ficam com quem chama (máquina de escrever ou _stopTyping).
func _showPage(first: int) -> void:
	_pageFirst = first
	if _lineCount == 0:
		_pageEnd = 0
		return
	_pageEnd = _fitFrom(first)
	_pageChars = Vector2i(textLabel.get_line_range(first).x if first > 0 else 0, _pageEndChar())
	_padFrom(first)
	textLabel.scroll_to_line(first)

## Fim (exclusivo) das linhas que cabem a partir de `first`. Ao menos uma,
## mesmo que não caiba (aí ela é cortada).
func _fitFrom(first: int) -> int:
	var top := textLabel.get_line_offset(first) # atualiza o layout antes do page
	var bottom := top + textLabel.get_v_scroll_bar().page
	var end := first + 1
	while end < _lineCount and textLabel.get_line_offset(end) + textLabel.get_line_height(end) <= bottom:
		end += 1
	return end

## A rolagem não passa do fim do texto: sem enchimento, a última página
## começaria mais acima e repetiria linhas da anterior. Põe linhas vazias no
## fim até a linha `first` poder ir para o topo.
func _padFrom(first: int) -> void:
	var bar := textLabel.get_v_scroll_bar()
	var missing := bar.page - (bar.max_value -textLabel.get_line_offset(first))
	if missing <= 0: return
	var font := textLabel.get_theme_font('normal_font')
	var height := font.get_height(textLabel.get_theme_font_size('normal_font_size')) \
		+ textLabel.get_theme_constant('line_separation')
	for i in ceili(missing / maxf(height, 1.0)) + 1:
		textLabel.newline()

## Letra logo depois da página na tela (para visible_characters); -1 na
## última página (o enchimento não aparece).
func _pageEndChar() -> int:
	if _pageEnd >= _lineCount: return -1
	return textLabel.get_line_range(_pageEnd).x

## Máquina de escrever da página na tela, a partir da letra `from` (-1 = do
## começo da página).
func _startTyping(from := -1) -> void:
	_stopTyping()
	if _lineCount == 0: return
	if from < 0: from = textLabel.get_line_range(_pageFirst).x if _pageFirst > 0 else 0
	var to := _pageEndChar()
	if to < 0: to = _charCount
	if charsPerSecond <= 0 or to <= from:
		return
	textLabel.visible_characters = from
	_tween = create_tween()
	_tween.tween_property(textLabel, 'visible_characters', to, (to - from) / charsPerSecond)
	_tween.finished.connect(_refresh)

func _isTyping() -> bool:
	return _tween != null and _tween.is_running()

## Para a máquina de escrever com a página inteira à mostra.
func _stopTyping() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	# visible_characters, não visible_ratio = 1.0: a espera termina com todas
	# as letras do waitingText, e aí o ratio já é 1.0 e a Godot ignora a troca
	# (a fala seguinte ficaria cortada no tamanho do waitingText)
	textLabel.visible_characters = _pageEndChar() if _lineCount > 0 else -1

## O textLabel mudou de tamanho (nome, janela): refaz a página na tela.
func _onTextResized() -> void:
	if _lineCount == 0 or _waitTween: return
	# outra largura muda a quebra: a página segue pelas letras dela (a linha
	# da primeira pode trazer um pedaço já lido; a da última, se cortada,
	# volta inteira na próxima página)
	var chars := _pageChars
	_countLines()
	_showPage(textLabel.get_character_line(chars.x))
	_pageChars.x = chars.x # senão cada mudança puxaria o começo para trás
	# digitando ou recém-mostrada (o layout assentou agora): vale o novo fim
	if _isTyping():
		_startTyping(textLabel.visible_characters)
		_refresh()
		return
	if Engine.get_process_frames() - _pageFrame <= 1:
		textLabel.visible_characters = _pageEndChar()
		_refresh() # pode ter virado (ou deixado de ser) a última página
		return
	# já vista pelo jogador: as mesmas letras, mesmo que agora caibam mais
	var oldEnd := _lineCount if chars.y < 0 else textLabel.get_character_line(chars.y)
	oldEnd = maxi(oldEnd, _pageFirst + 1)
	var fits := _pageEnd >= oldEnd
	_pageEnd = oldEnd
	_pageChars = chars
	textLabel.visible_characters = chars.y
	if not fits:
		# não cabe mais (ex.: a janela encolheu): deixa o fim à vista
		var bar := textLabel.get_v_scroll_bar()
		bar.value = textLabel.get_line_offset(oldEnd - 1) + textLabel.get_line_height(oldEnd - 1) - bar.page

## O jogador já passou a fala e o script ainda não mandou nada.
func _shouldWait() -> bool:
	return visible and not _hasLine and _queue.is_empty() and _pending == _Pending.NONE

## O script pediu "próximo" ou "fechar" sem mandar fala nova (ex.: uma opção
## sem resposta seguida de next()): a fala antiga já foi lida, então a caixa
## mostra `waitingText` parado, só para o jogador saber que deve passar.
func _isBlankWait() -> bool:
	return not _hasLine and _queue.is_empty() and _pending in [_Pending.NEXT, _Pending.CLOSE]

func _startWaiting() -> void:
	if _waitTween: return
	_stopTyping()
	_setOtherText(waitingText)
	var count := textLabel.get_total_character_count()
	textLabel.visible_characters = 0
	_waitTween = create_tween().set_loops()
	for i in count:
		_waitTween.tween_property(textLabel, 'visible_characters', i + 1, 0.0).set_delay(waitingStep)
	_waitTween.tween_property(textLabel, 'visible_characters', 0, 0.0).set_delay(waitingStep)

## Para a espera. Sem fala nova (ex.: next() e depois select()), volta a
## última página da fala anterior.
func _stopWaiting() -> void:
	if not _waitTween: return
	_waitTween.kill()
	_waitTween = null
	_loadLine()
	_showPage(_pageFirst)
	textLabel.visible_characters = _pageEndChar() if _lineCount > 0 else -1 # ver _stopTyping

## Mostra o botão ou as opções conforme a fila e o pedido do script.
func _refresh() -> void:
	if _shouldWait(): _startWaiting()
	else: _stopWaiting()
	if _isBlankWait(): _setOtherText(waitingText)
	var typed := not _isTyping()
	var lastPage := typed and not _hasMorePages()
	var drained := lastPage and _queue.is_empty()
	nextButton.visible = typed and (not lastPage or not _queue.is_empty() or _pending in [_Pending.NEXT, _Pending.PAGE])
	closeButton.visible = drained and _pending in [_Pending.CLOSE, _Pending.END]
	var wantOptions := drained and _pending == _Pending.OPTIONS
	if wantOptions and options.get_child_count() == 0: _buildOptions()
	optionsScroll.visible = wantOptions
	options.visible = wantOptions
	# as opções não tiram altura do texto (a caixa cresce para cima): senão a
	# pergunta seria cortada, e refazer a página tiraria as opções de novo
	textLabel.custom_minimum_size.y = maxf(_textMinHeight, textLabel.size.y) if wantOptions else _textMinHeight
	nameLabel.visible = nameLabel.text != ''
	_fitOptions()
	# foco para o direcional escolher a opção (o próximo e o fechar não
	# precisam: o ui_accept vai para a caixa)
	if visible and wantOptions: (options.get_child(0) as Button).grab_focus.call_deferred()

## O que, na altura da caixa, não é conteúdo: as bordas e os espaços.
func _gapsHeight() -> float:
	var vbox := textLabel.get_parent() as Control
	var margins := vbox.get_parent() as Control
	return get_theme_stylebox('panel').get_minimum_size().y + margins.get_theme_constant('margin_top') \
		+ margins.get_theme_constant('margin_bottom') + 2 * vbox.get_theme_constant('separation') \
		+ nextButton.get_theme_stylebox('normal').get_minimum_size().y

## As opções que não cabem na tela rolam.
func _fitOptions() -> void:
	if not optionsScroll.visible: return
	optionsScroll.custom_minimum_size.y = 0.0
	var others := get_combined_minimum_size().y - optionsScroll.get_combined_minimum_size().y
	# a mesma folga em cima e embaixo
	var room := get_viewport_rect().size.y + 2.0 * minf(offset_bottom, 0.0) - others
	optionsScroll.custom_minimum_size.y = clampf(options.get_combined_minimum_size().y, 0.0, maxf(room, 0.0))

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
