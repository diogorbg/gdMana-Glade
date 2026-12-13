class_name TmwFloorItem
extends TmwBeing
## Item no chão do TMW no cliente (o FloorItem do ManaVerse): o ícone do item
## [member item] (do items.xml, pelo [TmwItems]) no tile, um pouco fora do
## centro, com o nome (e a quantidade) quando o mouse está em cima. Quem põe e
## tira é o servidor (o [TmwWorld] cria e apaga o nó pelos avisos dele, com o
## [member floorId]); o clique é do TmwControl, que pergunta o [member hovered]. Ponha
## no mapa com [method TmxMap.addBeing] e chame [method place]: na ordem por
## Y, o item fica atrás dos seres do mesmo tile, como lá.

## O id do item e a quantidade.
@export var item := 0
@export var amount := 1
## O id do item no chão no servidor (o que o pedido de pegar leva).
var floorId := 0
## O tile em que ele está (ver [method place]).
var cell := Vector2i.ZERO

## O ícone fica abaixo da origem, que é o alto do tile (para a ordem por Y),
## com o centro neste tanto de pixels. Lá, o item é ordenado pelo alto do tile
## (o mYDiff 31); aqui, a ordem é pelo tile (docs/cliente-tmwBr.md, "Ordem na
## fringe"), e o alto do tile põe o item atrás dos seres do mesmo tile.
const ICON_Y := 15
## O quadrado do item sem ícone: a cor e o lado, em pixels.
const NO_ICON := Color(0.9, 0.8, 0.3, 0.9)
const NO_ICON_SIZE := 10
## O fantasma: o ícone de novo, por cima do mapa, num xadrez de pixels, para o
## item encoberto pelo cenário aparecer (docs/cliente-tmwBr.md, "Seres").
const GHOST := preload('res://addons/manaGlade/ghost.tres')
const GHOST_Z := 1


## Põe o item no [param tile] do [param map], deslocado pelo [param sub] que
## o servidor sorteou (o subx e o suby do eAthena: 3, 6, 9 ou 12). Como o
## ManaVerse com o tmwAthena, o deslocamento é o sub - 8 (de -5 a 4 pixels).
## Lá, o item é ordenado pelo alto do tile (o mYDiff 31).
func place(map: TmxMap, tile: Vector2i, sub: Vector2i) -> void:
	cell = tile
	position = map.cellCenter(tile) + Vector2(sub - Vector2i(8, 8)) - Vector2(0, ICON_Y)


## O pé do item é a base do ícone (o espelho 3D o põe de pé ali).
func foot() -> Vector2:
	return Vector2(0, _rect.end.y)


func _ready() -> void:
	if not displayName:
		displayName = TmwItems.displayNameOf(item) + (' x%d' % amount if amount > 1 else '')
	var icon := TmwItems.iconOf(item)
	var rect := Rect2()
	if icon:
		var sprite := Sprite2D.new()
		sprite.texture = icon
		sprite.position = Vector2(0, ICON_Y)
		add_child(sprite)
		_addGhost(sprite)
		rect = Rect2(sprite.position - icon.get_size() / 2.0, icon.get_size())
	else:
		# sem ícone (ex.: os itens de teste, fora do items.xml): um quadrado,
		# para ainda dar para ver e clicar
		var box := ColorRect.new()
		box.color = NO_ICON
		box.size = Vector2(NO_ICON_SIZE, NO_ICON_SIZE)
		box.position = Vector2(-NO_ICON_SIZE / 2.0, ICON_Y - NO_ICON_SIZE / 2.0)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)
		_addGhost(box)
		rect = Rect2(box.position, box.size)
	# o nome embaixo do ícone (o foot)
	_setupBeing(rect)
	_label.z_index = GHOST_Z + 1  # o nome também não some atrás do cenário


func _addGhost(icon: CanvasItem) -> void:
	var ghost := icon.duplicate() as CanvasItem
	ghost.name = 'ghost'
	ghost.material = GHOST
	ghost.z_index = GHOST_Z
	add_child(ghost)
