class_name Markdown extends RefCounted

## Mostra um texto em Markdown numa RichTextLabel: páginas de livro, tabelas,
## tutoriais. As falas dos NPCs seguem em BBCode (DialogBox). O que é aceito
## está em docs/gdmana.md, "Páginas".
##
## Monta a RichTextLabel pela API dela, sem passar por BBCode: o "[img]" abriria
## qualquer recurso com um texto vindo do servidor, e não serve para uma imagem
## que só existe na memória. Um "[b]" no texto aparece escrito.

## Tamanho dos títulos (#, ##, ###...) em relação ao do texto. Os níveis a mais
## usam o último.
var headingScales: Array[float] = [1.6, 1.3, 1.1]
var headingColor := Color('#ffeda1')
var linkColor := Color('#8fc7ff')
var codeColor := Color('#ffc48a')
var quoteColor := Color('#b8b8b8')
var ruleColor := Color(1, 1, 1, 0.3)
## Fundo do cabeçalho das tabelas. O das linhas e a borda são do tema da
## RichTextLabel (table_odd_row_bg, table_even_row_bg e table_border).
var tableHeaderColor := Color(1, 1, 1, 0.18)
var cellPadding := Rect2(8, 4, 8, 4)
## Espaço entre os blocos, em relação ao tamanho do texto.
var blockGap := 0.5
## O tamanho das imagens em relação ao delas.
var imageScale := 1.0
## Dá a imagem de "![texto](alvo)": func(target: String) -> Texture2D. Sem ela,
## ou se ela devolver null, aparece o texto.
var imageOf := Callable()

static var _escaped := RegEx.create_from_string('\\\\([!-/:-@\\[-`{-~])')
static var _heading := RegEx.create_from_string('^(#{1,6})\\s+(.*?)\\s*#*$')
static var _rule := RegEx.create_from_string('^([-*_])(\\s*\\1){2,}$')
static var _item := RegEx.create_from_string('^(\\s*)([-*+]|\\d+[.)])\\s+(.*)$')
static var _tableRule := RegEx.create_from_string('^\\|?\\s*:?-+:?\\s*(\\|\\s*:?-+:?\\s*)*\\|?$')
## As marcas dentro de uma linha. As que abrem não têm espaço depois, e as que
## fecham não têm antes: "3 * 4 * 5" fica como está.
static var _mark := RegEx.create_from_string('|'.join([
	'\\\\(?<escaped>[!-/:-@\\[-`{-~])',
	'`(?<code>[^`]+)`',
	'!\\[(?<alt>[^\\]]*)\\]\\((?<image>[^)\\s]+)\\)',
	'\\[(?<label>(?:\\\\.|!\\[[^\\]]*\\]\\([^)]*\\)|[^\\]\\\\])+)\\]\\((?<link>[^)\\s]+)\\)',
	'\\*\\*(?=\\S)(?<bold>(?:\\\\.|[^\\\\])+?)(?<=\\S)\\*\\*(?!\\*)',
	'\\*(?=[^\\s*])(?<italic>(?:\\\\.|\\*\\*.+?\\*\\*|[^*\\\\])+?)(?<=\\S)\\*',
	'(?<![^\\s(*~])_(?=\\S)(?<italic2>(?:\\\\.|[^_\\\\])+?)(?<=\\S)_(?![^\\s.,;:!?)*~])',
	'~~(?=\\S)(?<strike>.+?)(?<=\\S)~~',
]))
## No lugar do "\|" enquanto a linha da tabela é cortada no "|".
const _PIPE := ''

var _label: RichTextLabel
var _fontSize := 16

## O texto sem as "\" de escape, para um Label (o título da janela).
static func unescape(text: String) -> String:
	return _escaped.sub(text, '$1', true)

## Troca o conteúdo da [param label] pelo [param text].
func render(text: String, label: RichTextLabel) -> void:
	_label = label
	_fontSize = label.get_theme_font_size('normal_font_size')
	label.clear()
	_blocks(text.replace('\r\n', '\n').replace('\t', '    ').split('\n'))
	_label = null

# --- blocos ---------------------------------------------------------------

## Cada bloco termina com uma quebra de linha.
func _blocks(lines: PackedStringArray) -> void:
	var i := 0
	var first := true
	while i < lines.size():
		var line := lines[i].strip_edges()
		if not line:
			i += 1
			continue
		if not first: _gap()
		first = false
		var heading := _heading.search(line)
		if heading:
			_addHeading(heading.get_string(1).length(), heading.get_string(2))
			i += 1
		elif _rule.search(line):
			_label.add_hr(100, 2, ruleColor)
			_label.newline()
			i += 1
		elif line.begins_with('>'):
			var quote := PackedStringArray()
			while i < lines.size() and lines[i].strip_edges().begins_with('>'):
				quote.append(lines[i].strip_edges(true, false).substr(1).trim_prefix(' '))
				i += 1
			_label.push_indent(1)
			_label.push_color(quoteColor)
			_blocks(quote)
			_label.pop()
			_label.pop()
		elif _isTable(lines, i):
			var rows: Array[PackedStringArray] = []
			while i < lines.size() and lines[i].contains('|'):
				rows.append(_cells(lines[i]))
				i += 1
			_addTable(rows)
		elif _item.search(lines[i]):
			i = _addLists(lines, i)
		else:
			var paragraph := ''
			while i < lines.size() and (not paragraph or not _startsBlock(lines, i)):
				paragraph += _joinable(lines[i])
				i += 1
			_inline(paragraph.strip_edges())
			_label.newline()

func _startsBlock(lines: PackedStringArray, i: int) -> bool:
	var line := lines[i].strip_edges()
	return not line or line.begins_with('>') or _heading.search(line) != null \
		or _rule.search(line) != null or _item.search(lines[i]) != null or _isTable(lines, i)

## As linhas seguidas formam um parágrafo só. Dois espaços ou uma "\" no fim
## quebram a linha.
func _joinable(line: String) -> String:
	if line.ends_with('  '): return line.strip_edges() + '\n'
	if line.ends_with('\\'): return line.trim_suffix('\\').strip_edges() + '\n'
	return line.strip_edges() + ' '

func _gap() -> void:
	_label.push_font_size(maxi(1, roundi(_fontSize * blockGap)))
	_label.newline()
	_label.pop()

func _addHeading(level: int, text: String) -> void:
	var scale := headingScales[mini(level, headingScales.size()) - 1]
	_label.push_font_size(roundi(_fontSize * scale))
	_label.push_color(headingColor)
	_styled(text, true, false)
	_label.newline()
	_label.pop()
	_label.pop()

# --- listas ---------------------------------------------------------------

## As listas a partir da linha [param i]; devolve a primeira linha depois delas.
func _addLists(lines: PackedStringArray, i: int) -> int:
	var items: Array[Dictionary] = []
	while i < lines.size():
		var found := _item.search(lines[i])
		if found and not _rule.search(lines[i].strip_edges()):
			items.append({'indent': found.get_string(1).length(), 'text': found.get_string(3),
				'ordered': found.get_string(2).length() > 1})
		elif not lines[i].strip_edges():
			# a linha em branco só continua a lista se vier outro item
			if i + 1 >= lines.size() or not _item.search(lines[i + 1]): break
		elif _startsBlock(lines, i):
			break
		else:
			items[-1].text += ' ' + lines[i].strip_edges()
		i += 1
	var at := 0
	while at < items.size():
		at = _addList(items, at, 1)
	return i

## A lista que começa no item [param at], com as de dentro; devolve o próximo.
func _addList(items: Array[Dictionary], at: int, level: int) -> int:
	var indent: int = items[at].indent
	var ordered: bool = items[at].ordered
	_label.push_list(level, RichTextLabel.LIST_NUMBERS if ordered else RichTextLabel.LIST_DOTS, false)
	while at < items.size() and items[at].indent >= indent:
		if items[at].indent > indent:
			at = _addList(items, at, level + 1)
			continue
		if items[at].ordered != ordered: break
		_inline(items[at].text)
		_label.newline()
		at += 1
	_label.pop()
	return at

# --- tabelas --------------------------------------------------------------

func _isTable(lines: PackedStringArray, i: int) -> bool:
	return i + 1 < lines.size() and lines[i].contains('|') and lines[i + 1].contains('|') \
		and _tableRule.search(lines[i + 1].strip_edges()) != null

func _cells(line: String) -> PackedStringArray:
	line = line.strip_edges().replace('\\|', _PIPE).trim_prefix('|').trim_suffix('|')
	var cells := PackedStringArray()
	for cell in line.split('|'):
		cells.append(cell.strip_edges().replace(_PIPE, '\\|'))
	return cells

## [param rows]: o cabeçalho, a linha dos traços (o alinhamento) e as outras. A
## linha com células a menos é completada, e as a mais são ignoradas.
func _addTable(rows: Array[PackedStringArray]) -> void:
	var columns := rows[0].size()
	var aligns: Array[HorizontalAlignment] = []
	for c in columns:
		var rule := rows[1][c] if c < rows[1].size() else ''
		if not rule.ends_with(':'): aligns.append(HORIZONTAL_ALIGNMENT_LEFT)
		elif rule.begins_with(':'): aligns.append(HORIZONTAL_ALIGNMENT_CENTER)
		else: aligns.append(HORIZONTAL_ALIGNMENT_RIGHT)
	rows.remove_at(1)
	_label.push_table(columns)
	for r in rows.size():
		for c in columns:
			_label.push_cell()
			_label.set_cell_padding(cellPadding)
			if r == 0: _label.set_cell_row_background_color(tableHeaderColor, tableHeaderColor)
			_label.push_paragraph(aligns[c])
			_styled(rows[r][c] if c < rows[r].size() else '', r == 0, false)
			_label.pop()
			_label.pop()
	_label.pop()
	_label.newline()

# --- dentro da linha ------------------------------------------------------

## Texto todo em negrito e/ou itálico.
func _styled(text: String, bold: bool, italic: bool) -> void:
	if bold and italic: _label.push_bold_italics()
	elif bold: _label.push_bold()
	else: _label.push_italics() if italic else _label.push_normal()
	_inline(text, bold, italic)
	_label.pop()

func _inline(text: String, bold := false, italic := false) -> void:
	var at := 0
	for found in _mark.search_all(text):
		_label.add_text(text.substr(at, found.get_start() - at))
		at = found.get_end()
		if found.names.has('escaped'):
			_label.add_text(found.get_string('escaped'))
		elif found.names.has('code'):
			_label.push_mono()
			_label.push_color(codeColor)
			_label.add_text(found.get_string('code'))
			_label.pop()
			_label.pop()
		elif found.names.has('image'):
			_addImage(found.get_string('image'), found.get_string('alt'))
		elif found.names.has('link'):
			_label.push_meta(found.get_string('link'))
			_label.push_color(linkColor)
			_inline(found.get_string('label'), bold, italic)
			_label.pop()
			_label.pop()
		elif found.names.has('bold'):
			_styled(found.get_string('bold'), true, italic)
		elif found.names.has('italic'):
			_styled(found.get_string('italic'), bold, true)
		elif found.names.has('italic2'):
			_styled(found.get_string('italic2'), bold, true)
		else:
			_label.push_strikethrough()
			_inline(found.get_string('strike'), bold, italic)
			_label.pop()
	_label.add_text(text.substr(at))

func _addImage(target: String, alt: String) -> void:
	var image: Texture2D = imageOf.call(target) if imageOf.is_valid() else null
	if image:
		var size := (image.get_size() * imageScale).round()
		_label.add_image(image, size.x, size.y, Color.WHITE, INLINE_ALIGNMENT_CENTER, Rect2(), null, false, alt,
			RichTextLabel.IMAGE_UNIT_PIXEL, RichTextLabel.IMAGE_UNIT_PIXEL, alt)
		return
	if imageOf.is_valid(): ManaLog.warning('Markdown: imagem não encontrada: %s' % target)
	_label.add_text(alt)
