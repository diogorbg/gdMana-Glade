class_name MarkdownText extends RefCounted

## Um pedaço de Markdown montado pelo script, para as páginas (docs/gdmana.md,
## "Páginas dinâmicas"). Nas {vars} da página, nas tabelas e nas listas, o que é
## MarkdownText entra como está, e o resto (o nome de um jogador) entra como
## texto puro. Nos scripts, quem cria são os atalhos md...() do ScriptRes.

## "|" sem "\" antes: dentro de uma célula, ele abriria outra coluna.
static var _pipe := RegEx.create_from_string('(?<!\\\\)\\|')

var text: String

@warning_ignore("shadowed_variable")
func _init(text := '') -> void: self.text = text

func _to_string() -> String: return text

## O [param value] em Markdown: o MarkdownText como está, o resto escapado.
static func from(value: Variant) -> String:
	if value is MarkdownText: return (value as MarkdownText).text
	return DialogChannel.escapeMarkdown(str(value))

## Tabela com os títulos [param header] e uma lista de células por linha. A
## coluna só com números fica à direita.
static func table(header: Array, rows: Array) -> MarkdownText:
	var rules := []
	for c in header.size():
		var numeric := not rows.is_empty()
		for row: Array in rows:
			if c >= row.size() or not _isNumber(row[c]): numeric = false
		rules.append('--:' if numeric else '---')
	var lines := PackedStringArray([_row(header), '| %s |' % ' | '.join(rules)])
	for row: Array in rows: lines.append(_row(row))
	return MarkdownText.new('\n'.join(lines))

## Lista com marcadores, ou numerada.
static func list(items: Array, numbered := false) -> MarkdownText:
	var lines := PackedStringArray()
	for i in items.size():
		lines.append(('%d. ' % (i + 1) if numbered else '- ') + from(items[i]).replace('\n', ' '))
	return MarkdownText.new('\n'.join(lines))

## Um número, ou o texto de um (o do formatNumber).
static func _isNumber(value: Variant) -> bool:
	if value is String: return (value as String).replace('.', '').replace(',', '').is_valid_int()
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]

static func _row(cells: Array) -> String:
	var out := PackedStringArray()
	for cell: Variant in cells:
		out.append(_pipe.sub(from(cell).replace('\n', ' '), '\\|', true))
	return '| %s |' % ' | '.join(out)
