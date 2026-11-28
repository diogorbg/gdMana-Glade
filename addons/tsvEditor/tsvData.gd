@tool
extends RefCounted

# Tabela TSV: um cabeçalho e as linhas, todas com o mesmo número de colunas.
# Lê UTF-8 (com ou sem BOM), com LF ou CRLF. Grava UTF-8, LF, sem aspas e com
# quebra de linha no fim. Não depende do editor, para o importador reusar.
#
# Comentários são as linhas que começam com # (ex.: uma linha de dados
# desativada) e ficam no topo, antes do cabeçalho. Achados em outro lugar,
# eles vão para o fim dos comentários do topo, na ordem em que aparecem, e é
# lá que são gravados. Fora isso, voltam iguais ao gravar. "# @coluna: texto"
# descreve uma coluna (várias linhas da mesma coluna se juntam com quebra de
# linha): ver columnDoc(). Ela também pode dar o tipo da coluna, entre
# parênteses: "# @speed(int): texto" (ver TYPES e columnType()). O enum e o
# flags levam as opções, separadas por vírgula, com o valor gravado na tabela
# antes do = e o rótulo depois (sem o =, o rótulo é o próprio valor):
# "# @race(enum 0=sem forma, 1=mortos-vivos): texto" e
# "# @mode(flags 1=anda, 2=pega itens): texto". No flags, os valores são os
# bits (1, 2, 4...) e a célula guarda a soma deles. Os rótulos não podem ter
# vírgula. Se uma planilha regravou o arquivo, os tabs sobrando no fim e as
# aspas em volta da linha do comentário são tirados.

## os tipos de coluna: célula vazia vale em todos. bool aceita os mesmos
## valores do importador de itens (1/0, true/false, sim/não).
const TYPES := ["int", "float", "bool", "string", "enum", "flags"]
const BOOL_VALUES := ["0", "1", "false", "true", "não", "nao", "sim"]

## o tipo de uma coluna: o nome (um dos TYPES, ou '' = sem tipo) e, no enum e
## no flags, as opções [valor, rótulo], na ordem da descrição
class ColumnType:
	var name := ""
	var options: Array[PackedStringArray] = []

	## o rótulo do valor ('' se não é uma das opções)
	func labelOf(value: String) -> String:
		for o in options:
			if o[0] == value:
				return o[1]
		return ""

	## o índice da opção com o valor (-1 se não tem)
	func indexOf(value: String) -> int:
		for i in options.size():
			if options[i][0] == value:
				return i
		return -1

	## como a opção aparece: "valor = rótulo", ou só o valor se é igual
	func optionText(i: int) -> String:
		var o := options[i]
		return o[0] if o[0] == o[1] else "%s = %s" % [o[0], o[1]]

	## a soma dos bits que têm nome (flags)
	func mask() -> int:
		var m := 0
		for o in options:
			m |= o[0].to_int()
		return m

	## os rótulos dos bits ligados no valor (flags), na ordem da descrição
	func flagLabels(value: int) -> PackedStringArray:
		var out := PackedStringArray()
		for o in options:
			var bit := o[0].to_int()
			if bit != 0 and value & bit == bit:
				out.append(o[1])
		return out

	## o que há de errado no valor ('' = serve; vazio sempre serve)
	func error(text: String) -> String:
		if text.is_empty():
			return ""
		match name:
			"int":
				return "" if text.is_valid_int() else "não é um número inteiro"
			"float":
				return "" if text.is_valid_float() else "não é um número"
			"bool":
				return "" if text.to_lower() in BOOL_VALUES else "não é sim/não (1/0, true/false, sim/não)"
			"enum":
				return "" if indexOf(text) >= 0 else "não é uma das opções"
			"flags":
				if not text.is_valid_int() or text.to_int() < 0:
					return "não é uma soma de flags (número inteiro)"
				var extra := text.to_int() & ~mask()
				return "" if extra == 0 else "tem bits sem nome (%d)" % extra
		return ""

## lê o que está nos parênteses de "@coluna(tipo): texto"
static func parseType(spec: String) -> ColumnType:
	var t := ColumnType.new()
	spec = spec.strip_edges()
	t.name = spec.get_slice(" ", 0).to_lower()
	for part in spec.substr(t.name.length()).split(",", false):
		part = part.strip_edges()
		if part.is_empty():
			continue
		if part.contains("="):
			t.options.append(PackedStringArray([part.get_slice("=", 0).strip_edges(), part.substr(part.find("=") + 1).strip_edges()]))
		else:
			t.options.append(PackedStringArray([part, part]))
	return t

var header := PackedStringArray()
var rows: Array[PackedStringArray] = []
## os comentários, sem o # do começo (o resto da linha fica como está)
var comments := PackedStringArray()
## quantos comentários estavam fora do topo (vão para o topo ao gravar)
var movedComments := 0
## linhas que vieram com mais colunas que o cabeçalho (ganharam colunas sem nome)
var longRows := 0
## a linha do arquivo lido (a partir de 1) de cada linha da tabela
var _rowLines := PackedInt32Array()

func columnCount() -> int:
	return header.size()

## linha do arquivo lido (a partir de 1) da linha [param row] da tabela
func lineOf(row: int) -> int:
	if row < _rowLines.size():
		return _rowLines[row]
	return comments.size() + row + 2

## descrição da coluna pelas linhas "# @coluna: texto" ('' se não tem)
func columnDoc(column: String) -> String:
	var out := PackedStringArray()
	for c in comments:
		var doc := docOf(c)
		if doc and doc[0] == column:
			out.append(doc[2])
	return "\n".join(out)

## nome do tipo da coluna, de "# @coluna(tipo): texto" ('' se não tem: não confere)
func columnType(column: String) -> String:
	return columnTypeInfo(column).name

## o tipo da coluna com as opções (o primeiro "@coluna(tipo):" vale)
func columnTypeInfo(column: String) -> ColumnType:
	for c in comments:
		var doc := docOf(c)
		if doc and doc[0] == column and doc[1]:
			return parseType(doc[1])
	return ColumnType.new()

## os problemas nos tipos: coluna → mensagem (tipo desconhecido, enum ou
## flags sem opções, flag que não é um bit)
func typeProblems() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for c in comments:
		var doc := docOf(c)
		if not doc or not doc[1]:
			continue
		var t := parseType(doc[1])
		if t.name not in TYPES:
			out[doc[0]] = "tipo desconhecido '%s' (use %s)" % [t.name, ", ".join(TYPES)]
		elif t.name in ["enum", "flags"] and t.options.is_empty():
			out[doc[0]] = "%s sem opções" % t.name
		elif t.name == "flags":
			for o in t.options:
				var bit := o[0].to_int()
				if not o[0].is_valid_int() or bit <= 0 or bit & (bit - 1) != 0:
					out[doc[0]] = "flag '%s' não é um bit (1, 2, 4, 8...)" % o[0]
	return out

## a descrição de uma linha de comentário: [coluna, tipo, texto], ou [] se
## ela não começa com @coluna: (o tipo vai até o "):", então os rótulos do
## enum podem ter : e parênteses)
static func docOf(comment: String) -> Array:
	var c := comment.strip_edges()
	var colon := c.find(":")
	if not c.begins_with("@") or colon < 0:
		return []
	var open := c.find("(")
	if open >= 0 and open < colon:
		var close := c.find("):", open)
		if close < 0:
			return []
		return [c.substr(1, open - 1).strip_edges(), c.substr(open + 1, close - open - 1).strip_edges(), c.substr(close + 2).strip_edges()]
	return [c.substr(1, colon - 1).strip_edges(), "", c.substr(colon + 1).strip_edges()]

## os comentários sem as descrições de coluna
func generalComments() -> String:
	var out := PackedStringArray()
	for c in comments:
		if not docOf(c):
			out.append(c.trim_prefix(" "))
	return "\n".join(out).strip_edges()

## a linha é um comentário (já sem o \r); devolve o texto sem o #, ou null
static func commentOf(line: String) -> Variant:
	line = line.rstrip("\t")
	# a planilha põe aspas em volta da célula que tem aspas
	if line.begins_with("\"#") and line.ends_with("\"") and line.length() > 2:
		line = line.substr(1, line.length() - 2).replace("\"\"", "\"")
	if line.begins_with("#"):
		return line.substr(1)
	return null

func fromText(text: String) -> void:
	header = PackedStringArray()
	rows.clear()
	comments = PackedStringArray()
	movedComments = 0
	longRows = 0
	_rowLines = PackedInt32Array()
	if text.begins_with("﻿"):
		text = text.substr(1)
	var lines := text.split("\n")
	# a quebra de linha do fim deixa linhas vazias
	while not lines.is_empty() and lines[lines.size() - 1].trim_suffix("\r").is_empty():
		lines.remove_at(lines.size() - 1)
	var n := 0
	var cells: Array[PackedStringArray] = []  # o cabeçalho e as linhas
	for i in lines.size():
		var line := lines[i].trim_suffix("\r")
		var comment: Variant = commentOf(line)
		if comment != null:
			comments.append(comment)
			if not cells.is_empty():
				movedComments += 1
			continue
		var c := line.split("\t")
		cells.append(c)
		n = maxi(n, c.size())
		if cells.size() > 1:
			_rowLines.append(i + 1)
	if cells.is_empty():
		return
	header = cells[0]
	for i in range(1, cells.size()):
		if cells[i].size() > header.size():
			longRows += 1
		rows.append(cells[i])
	# linhas curtas (tabs do fim apagados por algum editor) = células vazias
	header.resize(n)
	for i in rows.size():
		var r := rows[i]
		r.resize(n)
		rows[i] = r

func toText() -> String:
	var out := PackedStringArray()
	for c in comments:
		out.append("#" + c)
	out.append("\t".join(header))
	for r in rows:
		out.append("\t".join(r))
	return "\n".join(out) + "\n"

func loadFile(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(path)
	var err := FileAccess.get_open_error()
	if err != OK:
		return err
	fromText(text)
	return OK

func saveFile(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(toText())
	f.close()
	return OK

## tira o que quebraria o formato (tab e quebra de linha)
static func clean(value: String) -> String:
	return value.replace("\t", " ").replace("\r", "").replace("\n", " ")

func setCell(row: int, col: int, value: String) -> void:
	var r := rows[row]
	r[col] = clean(value)
	rows[row] = r

func emptyRow() -> PackedStringArray:
	var r := PackedStringArray()
	r.resize(header.size())
	return r

## coluna só com números (ignora vazias); precisa de pelo menos um valor.
## Com tipo int ou float, é numérica pelo tipo.
func isNumeric(col: int) -> bool:
	if columnType(header[col]) in ["int", "float", "flags"]:
		return true
	var any := false
	for r in rows:
		if r[col].is_empty():
			continue
		if not r[col].is_valid_float():
			return false
		any = true
	return any

## próximo inteiro da coluna (maior + 1), ou -1 se ela não é só de inteiros
func nextInt(col: int) -> int:
	var top := 0
	for r in rows:
		if r[col].is_empty():
			continue
		if not r[col].is_valid_int():
			return -1
		top = maxi(top, r[col].to_int())
	return top + 1

## valores repetidos da coluna (sem os vazios) → quantas vezes aparecem
func duplicates(col: int) -> Dictionary[String, int]:
	var count: Dictionary[String, int] = {}
	for r in rows:
		if not r[col].is_empty():
			count[r[col]] = count.get(r[col], 0) + 1
	var out: Dictionary[String, int] = {}
	for v in count:
		if count[v] > 1:
			out[v] = count[v]
	return out
