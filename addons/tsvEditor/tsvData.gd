@tool
extends RefCounted

# Tabela TSV: um cabeçalho e as linhas, todas com o mesmo número de colunas.
# Lê UTF-8 (com ou sem BOM), com LF ou CRLF. Grava UTF-8, LF, sem aspas e com
# quebra de linha no fim. Não depende do editor, para o importador reusar.
#
# Antes do cabeçalho pode haver comentários: linhas que começam com #. Eles
# voltam iguais ao gravar. "# @coluna: texto" descreve uma coluna (várias
# linhas da mesma coluna se juntam com quebra de linha): ver columnDoc().
# Se uma planilha regravou o arquivo, os tabs sobrando no fim e as aspas em
# volta da linha do comentário são tirados.

var header := PackedStringArray()
var rows: Array[PackedStringArray] = []
## os comentários do topo, sem o # do começo (o resto da linha fica como está)
var comments := PackedStringArray()
## linhas que vieram com mais colunas que o cabeçalho (ganharam colunas sem nome)
var longRows := 0

func columnCount() -> int:
	return header.size()

## linha do arquivo (a partir de 1) da linha [param row] da tabela
func lineOf(row: int) -> int:
	return comments.size() + row + 2

## descrição da coluna pelas linhas "# @coluna: texto" ('' se não tem)
func columnDoc(column: String) -> String:
	var out := PackedStringArray()
	for c in comments:
		c = c.strip_edges()
		if c.begins_with("@") and c.get_slice(":", 0).substr(1).strip_edges() == column:
			out.append(c.substr(c.find(":") + 1).strip_edges())
	return "\n".join(out)

## os comentários sem as descrições de coluna
func generalComments() -> String:
	var out := PackedStringArray()
	for c in comments:
		if not c.strip_edges().begins_with("@"):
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
	longRows = 0
	if text.begins_with("﻿"):
		text = text.substr(1)
	var lines := text.split("\n")
	# a quebra de linha do fim deixa linhas vazias
	while not lines.is_empty() and lines[lines.size() - 1].trim_suffix("\r").is_empty():
		lines.remove_at(lines.size() - 1)
	while not lines.is_empty():
		var comment: Variant = commentOf(lines[0].trim_suffix("\r"))
		if comment == null:
			break
		comments.append(comment)
		lines.remove_at(0)
	if lines.is_empty():
		return
	var n := 0
	var cells: Array[PackedStringArray] = []
	for line in lines:
		var c := line.trim_suffix("\r").split("\t")
		cells.append(c)
		n = maxi(n, c.size())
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

## coluna só com números (ignora vazias); precisa de pelo menos um valor
func isNumeric(col: int) -> bool:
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
