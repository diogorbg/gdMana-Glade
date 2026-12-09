## Põe um script (NPC ou uso de item) no mapa. O nome do nó é o `npcId`.
class_name ScriptNode extends Node2D

@export var npc: ScriptRes
## O nome mostrado (o `Gaspar` de `script Gaspar 160,{`). Vazio = o `name` que o
## script do NPC der no _init(), ou o nome do nó.
@export var displayName: String
## Aparência do NPC para o cliente: a classe do eAthena (o número depois do
## nome no cabeçalho do NPC, como o `160` de `script Gaspar 160,{`). Quem sabe
## que sprite é esse é o cliente. -1 = sem aparência (script de item, função).
@export var sprite := -1
## Área de toque, em tiles, em volta do tile do NPC (como a do WarpNode): quem
## entra nela andando roda o _onTouch() do NPC (ver PlayerServer.moveTo).
## (0, 0) = sem área. No eAthena é o xs,ys do cabeçalho vezes 2, mais 1:
## `script Gismo 311,4,4{` = 9x9, `script #regras 0,1,1{` = 3x3.
@export var touchSize := Vector2i.ZERO

## O tile do NPC (o x, y do eAthena).
func cell() -> Vector2i:
	return Map.cellOf(position)

## Os tiles da área de toque (vazia sem touchSize).
func touchArea() -> Rect2i:
	return Map.areaAround(cell(), touchSize)

## Se o tile `at` está na área de toque.
func covers(at: Vector2i) -> bool:
	return touchArea().has_point(at)
