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
# parênteses: "# @speed(int): texto" (ver TYPES e columnType()). Se uma
# planilha regravou o arquivo, os tabs sobrando no fim e as aspas em volta da
# linha do comentário são tirados.

## os tipos de coluna: célula vazia vale em todos. bool aceita os mesmos
## valores do importador de itens (1/0, true/false, sim/não).
const TYPES := ["int", "float", "bool", "string"]
const BOOL_VALUES := ["0", "1", "false", "true", "não", "nao", "sim"]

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

## tipo da coluna, de "# @coluna(tipo): texto" ('' se não tem: não confere)
func columnType(column: String) -> String:
	for c in comments:
		var doc := docOf(c)
		if doc and doc[0] == column and doc[1]:
			return doc[1]
	return ""

## os tipos que não estão em TYPES: coluna → tipo
func unknownTypes() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for c in comments:
		var doc := docOf(c)
		if doc and doc[1] and doc[1] not in TYPES:
			out[doc[0]] = doc[1]
	return out

## o que há de errado no valor para o tipo ('' = serve; vazio sempre serve)
static func cellError(type: String, text: String) -> String:
	if text.is_empty():
		return ""
	match type:
		"int":
			return "" if text.is_valid_int() else "não é um número inteiro"
		"float":
			return "" if text.is_valid_float() else "não é um número"
		"bool":
			return "" if text.to_lower() in BOOL_VALUES else "não é sim/não (1/0, true/false, sim/não)"
	return ""

## a descrição de uma linha de comentário: [coluna, tipo, texto], ou [] se
## ela não começa com @coluna:
static func docOf(comment: String) -> Array:
	var c := comment.strip_edges()
	if not c.begins_with("@") or not c.contains(":"):
		return []
	var column := c.get_slice(":", 0).substr(1).strip_edges()
	var type := ""
	if column.ends_with(")") and column.contains("("):
		type = column.get_slice("(", 1).trim_suffix(")").strip_edges().to_lower()
		column = column.get_slice("(", 0).strip_edges()
	return [column, type, c.substr(c.find(":") + 1).strip_edges()]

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
	if columnType(header[col]) in ["int", "float"]:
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
