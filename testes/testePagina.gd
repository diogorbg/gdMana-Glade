extends Control
## Teste da janela de página (PageBox e Markdown), sem servidor, com os textos de
## server-data/pages (<id>.<idioma>.md).
## Rode com F6: um botão por página, e os links entre elas funcionam. No headless,
## confere o conversor e a janela e sai com "N verificação(ões) ok" ou as falhas:
##   godot --headless --path . res://testes/testePagina.tscn

const PASTA := 'res://server-data/pages'
const IDIOMA := 'pt_BR'

@onready var pagina: PageBox = %pageBox
@onready var menu: VBoxContainer = %menu

var falhas := PackedStringArray()
var verificacoes := 0

func _ready() -> void:
	TmwClient.setupContent()
	pagina.markdown.imageOf = GladeContent.pageImage
	pagina.pageRequested.connect(_seguirLink)
	for id in _ids():
		var b := Button.new()
		b.text = id
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_abrir.bind(id))
		menu.add_child(b)
	if DisplayServer.get_name() == 'headless':
		await _verificar()
		return
	# "-- <página>" já abre nela
	var args := OS.get_cmdline_user_args()
	_abrir(args[0] if args else 'livroLilit')

func _ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for arquivo in DirAccess.get_files_at(PASTA):
		if arquivo.ends_with('.%s.md' % IDIOMA): ids.append(arquivo.get_slice('.', 0))
	return ids

func _abrir(id: String) -> void:
	var texto := FileAccess.get_file_as_string(PASTA.path_join('%s.%s.md' % [id, IDIOMA]))
	pagina.open(texto.replace('{player}', 'Jogador'))

func _seguirLink(alvo: String) -> void:
	if alvo.begins_with(DialogChannel.PAGE_LINK): _abrir(alvo.trim_prefix(DialogChannel.PAGE_LINK))
	else: pagina.dismiss() # "op:": quem responde é o script do NPC

# --- verificações ---------------------------------------------------------

func _verificar() -> void:
	_texto('negrito, *itálico* e **os *dois* juntos**', 'negrito, itálico e os dois juntos\n')
	_texto('***tudo*** _sim_ ~~não~~ `a*b*c`', 'tudo sim não a*b*c\n')
	_texto('3 * 4 * 5, nome_de_item e \\*escapado\\*', '3 * 4 * 5, nome_de_item e *escapado*\n')
	_texto('[b]BBCode[/b] [img]res://icon.svg[/img]', '[b]BBCode[/b] [img]res://icon.svg[/img]\n')
	_texto('uma linha\ncontinua  \nquebra\\\noutra', 'uma linha continua\nquebra\noutra\n')
	_texto('um\n\n\ndois', 'um\n\ndois\n')
	_texto('## Título ##\ntexto', 'Título\n\ntexto\n')
	_texto('#semEspaço', '#semEspaço\n')
	_texto('> citação\n> junta', '\tcitação junta\n')
	_texto('um [link *aqui*](page:x).', 'um link aqui.\n')
	_texto('sem **fechar e [sem](alvo', 'sem **fechar e [sem](alvo\n')
	ErrosEsperados.inicio()
	_texto('![Maçã](outra:1)', 'Maçã\n')
	_confere(ErrosEsperados.fim(['imagem não encontrada: outra:1']), 'a imagem não encontrada avisa')
	_texto('', '')
	_texto('a | b sem tabela', 'a | b sem tabela\n')
	var tabela := _render('| A | B |\n|---|--:|\n| a\\|b | 2 | sobra |\n| só |\nfim')
	for parte: String in ['A', 'B', 'a|b', '2', 'só', 'fim']:
		_confere(tabela.contains(parte), 'a tabela tem "%s": %s' % [parte, tabela.c_escape()])
	_confere(not tabela.contains('sobra') and not tabela.contains('---'), 'a tabela sem o que sobra')
	var lista := _render('1. um\n   continua\n2. dois\n   - dentro\n\n3. três\n\nfim')
	for parte: String in ['um continua', 'dois', 'dentro', 'três', 'fim']:
		_confere(lista.contains(parte), 'a lista tem "%s": %s' % [parte, lista.c_escape()])

	# o que o servidor escapa aparece como está
	var nome := '[b]*a_b*[/b] | `x` \\ ~~# <1.>!'
	_texto(DialogChannel.escapeMarkdown(nome), nome + '\n')
	for inicio: String in ['# a', '- a', '1. a', '> a', '---', '[a](page:b)', '![a](item:535)']:
		_texto(DialogChannel.escapeMarkdown(inicio), inicio + '\n')
	pagina.open('# ' + DialogChannel.escapeMarkdown(nome))
	_confere(pagina.titleLabel.text == nome, 'o título sem os escapes: ' + pagina.titleLabel.text)

	# o que o script monta: o String é texto puro, e o MarkdownText, Markdown
	var mau := 'a|b](page:x) **c**'
	var montada := MarkdownText.table(['Nº', 'Nome'], [[1, mau], [2, MarkdownText.new('**d|e**')]]).text
	_confere(montada.begins_with('| Nº | Nome |\n| --: | --- |\n'), 'só a coluna de números à direita: ' + montada)
	var tela := _render(montada)
	_confere(_render(MarkdownText.table(['GP'], [['1.234.567'], ['999']]).text).contains('1.234.567'), 'o número do formatNumber sai sem os escapes')
	_confere(tela.contains(mau) and tela.contains('d|e') and not tela.contains('**d'), 'as células: ' + tela.c_escape())
	_confere(not montada.contains('](page:x)'), 'um nome não cria link')
	tela = _render(MarkdownText.list(['- um', MarkdownText.new('*dois*')]).text)
	_confere(tela.contains('- um') and tela.contains('dois') and not tela.contains('*'), 'a lista: ' + tela.c_escape())
	for alvo: String in ['page:a', 'op:sim']: _confere(DialogChannel.isPageLink(alvo), alvo + ' é do servidor')
	for alvo: String in ['op:', 'op:a b', 'op:a)', 'http://x']: _confere(not DialogChannel.isPageLink(alvo), alvo + ' não é')

	var fechou := [0]
	pagina.closed.connect(func() -> void: fechou[0] += 1)
	for id in _ids():
		_abrir(id)
		await get_tree().process_frame
		_confere(pagina.visible and pagina.titleLabel.text != '', '%s abre com título' % id)
		_confere(pagina.textLabel.get_content_height() > 0, '%s tem texto' % id)
	_confere(fechou[0] == 0, 'trocar de página não fecha')
	pagina.textLabel.meta_clicked.emit('page:itens')
	_confere(pagina.titleLabel.text == 'Bebidas e poções', 'o link abre a outra página')
	pagina.pageRequested.disconnect(_seguirLink) # como se a resposta demorasse
	pagina.textLabel.meta_clicked.emit('page:tutorial')
	pagina.close()
	_confere(pagina.visible, 'esperando a outra página, não fecha')
	_abrir('tutorial')
	var esc := InputEventAction.new()
	esc.action = 'ui_cancel'
	esc.pressed = true
	get_viewport().push_input(esc)
	_confere(not pagina.visible and fechou[0] == 1, 'o Esc fecha')
	pagina.open('sem título')
	_confere(pagina.titleLabel.text == '' and pagina.textLabel.get_parsed_text() == 'sem título\n', 'página sem título')

	await _verificarArrasto()

	for f in falhas: printerr('FALHOU: ', f)
	print('%d verificação(ões) ok' % verificacoes if not falhas else '%d falha(s)' % falhas.size())
	get_tree().quit(1 if falhas else 0)

## Segurar e arrastar rola, sem clicar no link de baixo do ponteiro.
func _verificarArrasto() -> void:
	get_window().size = Vector2i(1280, 720) # no headless, a janela nasce com 64x64
	var links := PackedStringArray()
	pagina.linkClicked.connect(func(alvo: String) -> void: links.append(alvo))
	var barra := pagina.textLabel.get_v_scroll_bar()
	pagina.open('[um link](outro:x)' + '\n\ntexto'.repeat(100))
	await _quadros(3)
	var noLink := pagina.textLabel.get_global_rect().position + Vector2(20, 15)
	_botao(noLink, true)
	_mover(noLink, Vector2(0, -3))
	_botao(noLink + Vector2(0, -3), false)
	_confere(links.size() == 1 and barra.value == 0.0, 'o clique tremido ainda é clique: %s' % links)

	var y := await _arrastar(noLink + Vector2(0, 300), -10.0, 20)
	_confere(barra.value > 150.0, 'arrastar para cima rola o texto: %s' % barra.value)
	var antes := barra.value
	_botao(y, false)
	await _quadros(5)
	_confere(barra.value > antes, 'e ele segue no embalo')
	_botao(y, true)
	antes = barra.value
	await _quadros(5)
	_confere(barra.value == antes, 'que para com um toque')
	_botao(y, false)

	barra.value = 0.0
	y = await _arrastar(noLink, 2.0, 10)
	_botao(y, false)
	_confere(links.size() == 1 and barra.value == 0.0, 'arrastar a partir do link não clica: %s' % links)

	await _quadros(2)
	y = await _arrastar(noLink + Vector2(0, 300), -10.0, 10)
	_botao(y, false)
	barra.value = 700.0
	await _quadros(5)
	_confere(barra.value == 700.0, 'a barra vale mais que o embalo: %s' % barra.value)
	y = await _arrastar(noLink + Vector2(0, 300), -10.0, 10)
	pagina.open('texto' + '\n\ntexto'.repeat(100))
	_mover(y, Vector2(0, -50))
	await _quadros(5)
	_confere(barra.value == 0.0, 'a página nova começa parada: %s' % barra.value)
	_botao(y, false)

## Aperta em [param de] e anda [param passo] por quadro. Devolve onde parou, ainda apertado.
func _arrastar(de: Vector2, passo: float, vezes: int) -> Vector2:
	_botao(de, true)
	for i in vezes:
		_mover(de, Vector2(0, passo))
		de.y += passo
		await get_tree().process_frame
	return de

func _botao(onde: Vector2, apertado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apertado
	e.position = onde
	e.global_position = onde
	get_viewport().push_input(e, true)

func _mover(de: Vector2, quanto: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = de + quanto
	e.global_position = e.position
	e.relative = quanto
	get_viewport().push_input(e, true)

func _quadros(n: int) -> void:
	for i in n: await get_tree().process_frame

func _render(markdown: String) -> String:
	pagina.markdown.render(markdown, pagina.textLabel)
	return pagina.textLabel.get_parsed_text()

func _texto(markdown: String, esperado: String) -> void:
	var saiu := _render(markdown)
	_confere(saiu == esperado, '"%s" → "%s", e não "%s"' % [markdown.c_escape(), saiu.c_escape(), esperado.c_escape()])

func _confere(ok: bool, oQue: String) -> void:
	verificacoes += 1
	if not ok: falhas.append(oQue)
