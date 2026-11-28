class_name TsvTable
extends Resource
## Uma tabela .tsv importada pelo importador "Tabela TSV" do tsvEditor
## (tableImporter.gd): o cabeçalho, as linhas (como texto) e os comentários #.
## No jogo, carregue com load("res://...tabela.tsv"): o .tsv em si não vai
## na exportação, só o recurso importado.

## os nomes das colunas
@export var header := PackedStringArray()
## as linhas, cada uma com uma célula por coluna (texto, como no arquivo)
@export var rows: Array[PackedStringArray] = []
## os comentários do topo, sem o # (inclui as linhas de dados desativadas)
@export var comments := PackedStringArray()


## o índice da coluna pelo nome (-1 se não tem)
func columnIndex(column: String) -> int:
	return header.find(column)


## a célula da linha [param row] na coluna [param column] ('' se a coluna não existe)
func value(row: int, column: String) -> String:
	var c := columnIndex(column)
	return rows[row][c] if c >= 0 else ''
