extends Control
## Teste da janela de página (PageBox e Markdown), com os textos de testes/paginas.
## Rode com F6: um botão por página, e os links entre elas funcionam. No headless,
## confere o conversor e a janela e sai com "N verificação(ões) ok" ou as falhas:
##   godot --headless --path . res://testes/testePagina.tscn

const PASTA := 'res://testes/paginas'

@onready var pagina: PageBox = %pageBox
@onready var menu: VBoxContainer = %menu

var falhas := PackedStringArray()
var verificacoes := 0

func _ready() -> void:
	pagina.markdown.imageOf = _imagem
	pagina.linkClicked.connect(_seguirLink)
	for arquivo in DirAccess.get_files_at(PASTA):
		if arquivo.get_extension() != 'md': continue
		var b := Button.new()
		b.text = arquivo.get_basename()
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_abrir.bind(arquivo.get_basename()))
		menu.add_child(b)
	if DisplayServer.get_name() == 'headless':
		await _verificar()
		return
	# "-- <página>" já abre nela
	var args := OS.get_cmdline_user_args()
	_abrir(args[0] if args else 'livroLilit')

func _abrir(id: String) -> void:
	pagina.open(FileAccess.get_file_as_string(PASTA.path_join(id + '.md')))

func _seguirLink(alvo: String) -> void:
	if alvo.begins_with('page:'): _abrir(alvo.trim_prefix('page:'))

func _imagem(alvo: String) -> Texture2D:
	return TmwItems.iconOf(int(alvo.trim_prefix('item:'))) if alvo.begins_with('item:') else null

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
	_texto('![Maçã](outra:1)', 'Maçã\n')
	_texto('', '')
	_texto('a | b sem tabela', 'a | b sem tabela\n')
	var tabela := _render('| A | B |\n|---|--:|\n| a\\|b | 2 | sobra |\n| só |\nfim')
	for parte: String in ['A', 'B', 'a|b', '2', 'só', 'fim']:
		_confere(tabela.contains(parte), 'a tabela tem "%s": %s' % [parte, tabela.c_escape()])
	_confere(not tabela.contains('sobra') and not tabela.contains('---'), 'a tabela sem o que sobra')
	var lista := _render('1. um\n   continua\n2. dois\n   - dentro\n\n3. três\n\nfim')
	for parte: String in ['um continua', 'dois', 'dentro', 'três', 'fim']:
		_confere(lista.contains(parte), 'a lista tem "%s": %s' % [parte, lista.c_escape()])

	var fechou := [0]
	pagina.closed.connect(func() -> void: fechou[0] += 1)
	for arquivo in DirAccess.get_files_at(PASTA):
		if arquivo.get_extension() != 'md': continue
		_abrir(arquivo.get_basename())
		await get_tree().process_frame
		_confere(pagina.visible and pagina.titleLabel.text != '', '%s abre com título' % arquivo)
		_confere(pagina.textLabel.get_content_height() > 0, '%s tem texto' % arquivo)
	_confere(fechou[0] == 0, 'trocar de página não fecha')
	pagina.textLabel.meta_clicked.emit('page:itens')
	_confere(pagina.titleLabel.text == 'Bebidas e poções', 'o link abre a outra página')
	var esc := InputEventAction.new()
	esc.action = 'ui_cancel'
	esc.pressed = true
	get_viewport().push_input(esc)
	_confere(not pagina.visible and fechou[0] == 1, 'o Esc fecha')
	pagina.open('sem título')
	_confere(pagina.titleLabel.text == '' and pagina.textLabel.get_parsed_text() == 'sem título\n', 'página sem título')

	for f in falhas: printerr('FALHOU: ', f)
	print('%d verificação(ões) ok' % verificacoes if not falhas else '%d falha(s)' % falhas.size())
	get_tree().quit(1 if falhas else 0)

func _render(markdown: String) -> String:
	pagina.markdown.render(markdown, pagina.textLabel)
	return pagina.textLabel.get_parsed_text()

func _texto(markdown: String, esperado: String) -> void:
	var saiu := _render(markdown)
	_confere(saiu == esperado, '"%s" → "%s", e não "%s"' % [markdown.c_escape(), saiu.c_escape(), esperado.c_escape()])

func _confere(ok: bool, oQue: String) -> void:
	verificacoes += 1
	if not ok: falhas.append(oQue)
