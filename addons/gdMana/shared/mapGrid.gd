class_name MapGrid extends Resource
## O chão de um mapa, tile a tile: onde é parede (o .gat do eAthena). É o que o
## servidor e o cliente precisam saber igual: o Map do servidor a recebe no
## export grid, e o cliente pode montar a dele a partir da camada de colisão.
## Quem monta a partir do mapa do Tiled é o jogo (no TMW-BR, o
## addons/manaGlade/bakeTmx.gd).

## Tamanho do mapa, em tiles.
@export var size := Vector2i.ZERO
## Uma célula por tile, linha a linha (o índice é x + y * size.x): FREE ou WALL.
@export var cells := PackedByteArray()

const FREE := 0
const WALL := 1
## O "nenhum tile" do randomFreeCell.
const NO_CELL := Vector2i(-1, -1)
## Ver Map.TILE_SIZE: fica aqui porque o cliente também o usa.
const TILE_SIZE := 32
## Ver Map.AREA_SIZE: fica aqui porque o cliente também a usa.
const AREA_SIZE := 14
## Quantos sorteios o randomFreeCell tenta (o do pc_randomwarp do eAthena).
const RANDOM_TRIES := 1000

## A grade do findPath (montada na primeira busca; não é salva).
var _astar: AStarGrid2D

## Uma grade de [param mapSize] tiles, toda livre.
static func create(mapSize: Vector2i) -> MapGrid:
	var grid := MapGrid.new()
	grid.size = mapSize
	grid.cells.resize(mapSize.x * mapSize.y)
	return grid

## Ver Map.distance: o cliente conta igual.
static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := (a - b).abs()
	return maxi(d.x, d.y)

## O centro do tile [param cell], em pixels do mapa.
static func centerOf(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE_SIZE

## O tile em que fica o ponto [param point], em pixels do mapa.
static func cellOf(point: Vector2) -> Vector2i:
	return Vector2i((point / TILE_SIZE).floor())

## Se o tile [param cell] está dentro do mapa.
func has(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y

## Se o tile [param cell] é parede. Fora do mapa também é.
func isWall(cell: Vector2i) -> bool:
	return not has(cell) or cells[cell.x + cell.y * size.x] == WALL

## Marca o tile [param cell] como parede (ou livre, com [param wall] false).
func setWall(cell: Vector2i, wall := true) -> void:
	if not has(cell): return
	cells[cell.x + cell.y * size.x] = WALL if wall else FREE
	_astar = null

## Um tile livre sorteado, fora da beirada do mapa (o pc_randomwarp e o
## pc_setpos do eAthena: x de 1 a largura - 2). Tenta RANDOM_TRIES vezes e,
## sem achar, devolve NO_CELL.
func randomFreeCell() -> Vector2i:
	if size.x < 3 or size.y < 3: return NO_CELL
	for i in RANDOM_TRIES:
		var cell := Vector2i(randi_range(1, size.x - 2), randi_range(1, size.y - 2))
		if not isWall(cell): return cell
	return NO_CELL

## Caminho de [param from] até [param to] desviando das paredes, tile a tile
## (o A* da Godot, AStarGrid2D): começa no [param from] e anda em 8 direções,
## mas só corta na diagonal com os dois vizinhos livres (como o can_move do
## tmwa). Se o [param to] é parede ou não tem como chegar, vai até o tile mais
## perto dele. Vazio = grade vazia.
func findPath(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if size == Vector2i.ZERO: return path
	if _astar == null: _buildAstar()
	var last := size - Vector2i.ONE
	path.assign(_astar.get_id_path(from.clamp(Vector2i.ZERO, last), to.clamp(Vector2i.ZERO, last), true))
	return path

## O caminho "fácil" do path_search do tmwa: na diagonal até alinhar com o
## [param to], depois reto, sem o [param from]. Parede no caminho = vazio.
func easyPath(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var step := Vector2i(-1 if to.x < from.x else 1, -1 if to.y < from.y else 1)
	var cell := from
	while cell != to:
		var next := cell
		if cell.x != to.x and cell.y != to.y: next += step
		elif cell.x != to.x: next.x += step.x
		else: next.y += step.y
		if not canMove(cell, next): return []
		path.append(next)
		cell = next
	return path

## O can_move do tmwa: os dois tiles livres e, na diagonal, os dois vizinhos
## também (não corta canto de parede).
func canMove(from: Vector2i, to: Vector2i) -> bool:
	if isWall(from) or isWall(to): return false
	if from.x == to.x or from.y == to.y: return true
	return not isWall(Vector2i(from.x, to.y)) and not isWall(Vector2i(to.x, from.y))

func _buildAstar() -> void:
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	for i in cells.size():
		if cells[i] == WALL:
			@warning_ignore("integer_division")
			_astar.set_point_solid(Vector2i(i % size.x, i / size.x))
