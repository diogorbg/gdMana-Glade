@tool
## Um spawn de monstros (o `monster` dos _mobs.txt do eAthena): o Map cria
## `amount` monstros da classe `mobClass` na área. A posição é o canto do tile,
## como no WarpNode. No editor, desenha a área (a cor é pela classe).
##   007.gat,140,100,31,17	monster	Verme (10)	1002,10,0,0,Mob007::On1002
##   → nó em (4480, 3200), mobClass 1002, amount 10, size (31, 17), e o
##     Mob007::On1002 vira npc + event (uma função do NPC Mob007)
class_name MobSpawnNode extends Node2D

@export var mobClass := 0:
	set(value):
		mobClass = value
		queue_redraw()
@export var amount := 1:
	set(value):
		amount = value
		queue_redraw()
## O xs,ys do eAthena: o monstro nasce num tile sorteado de cell - size / 2 a
## cell + size / 2. No tile (0, 0), o mapa todo.
@export var size := Vector2i.ZERO:
	set(value):
		size = value
		queue_redraw()
## Em ms: o monstro renasce no mínimo delay1 depois de nascer e delay2 depois
## de morrer (e nunca antes de Mob.RESPAWN_MIN).
@export var delay1 := 0
@export var delay2 := 0
## O evento de morte (o Mob007::On1002): a função `event` do NPC `npc` roda na
## cópia de quem matou e recebe o Mob morto (docs/combate.md, "Monstros nos
## scripts"). Sem `npc`, nenhum.
@export var npc: ScriptNode
@export var event: StringName
## Os monstros de script (Map.monster) não renascem: morrem e saem do mapa.
var temporary := false

func cell() -> Vector2i:
	return Map.cellOf(position)

## Os tiles em que o monstro pode nascer (os do Mob._randomSpawnCell); no tile
## (0, 0), o mapa de [param mapSize] tiles sem a borda.
func area(mapSize: Vector2i) -> Rect2i:
	var at := _at()
	if at == Vector2i.ZERO: return Rect2i(Vector2i.ONE, mapSize - Vector2i(2, 2))
	@warning_ignore("integer_division")
	return Rect2i(at - size / 2, size + Vector2i.ONE)

# O cell(), sem o Map, que não roda no editor.
func _at() -> Vector2i:
	return Vector2i((position / MapGrid.TILE_SIZE).floor())

func _notification(what: int) -> void:
	if what == NOTIFICATION_PATH_RENAMED: queue_redraw()

# Só no editor: o Map não é @tool, então a grade vem pelo get.
func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var grid: Resource = get_parent().get('grid') if get_parent() else null
	var r := area(grid.get('size') if grid else Vector2i.ZERO)
	if not r.has_area(): return
	var rect := Rect2(Vector2(r.position * MapGrid.TILE_SIZE) - position, Vector2(r.size * MapGrid.TILE_SIZE))
	var color := Color.from_hsv(fposmod(mobClass * 0.618034, 1.0), 0.75, 1.0)
	if _at() != Vector2i.ZERO: draw_rect(rect, Color(color, 0.15))
	draw_rect(rect, color, false, 2.0)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(4, 18), '%s (%d)' % [name, amount],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
