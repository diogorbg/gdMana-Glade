## Um warp do mapa (o `warp` dos _warps.txt do eAthena): quem entra na área
## dele andando vai para o tile `destCell` do mapa `destMap`. O nome do nó é o
## nome do warp, e a posição é o canto do tile, como no ScriptNode
## (x * Map.TILE_SIZE, y * Map.TILE_SIZE). Desligado (visible = false), não leva.
##   007-4.gat,100,32 warp sairHospital -1,-1,007.gat,63,29
##   → nó "sairHospital" em (3200, 1024), destMap = '007', destCell = (63, 29)
class_name WarpNode extends Node2D

## Mapa de destino: o id do Map (ex.: '007-4'), irmão do mapa do warp. Numa
## instância, a cópia dela, se houver (Map.getMap).
@export var destMap := ''
## Tile de destino no mapa `destMap`.
@export var destCell := Vector2i.ZERO
## Tamanho da área, em tiles. Como no eAthena, ela fica em volta do tile do
## warp: 1 = só o tile, 5 = dois para cada lado; num tamanho par, sobra um a
## mais para a esquerda (ou para cima). No _warps.txt é o xs,ys mais 2
## (-1,-1 = 1x1, 3,-1 = 5x1).
@export var size := Vector2i.ONE

## O tile do warp (o x, y do eAthena).
func cell() -> Vector2i:
	return Map.cellOf(position)

## Os tiles que levam ao destino.
func area() -> Rect2i:
	return Map.areaAround(cell(), size)

## Se o tile `at` está na área do warp.
func covers(at: Vector2i) -> bool:
	return area().has_point(at)
