## Um spawn de monstros (o `monster` dos _mobs.txt do eAthena): o Map cria
## `amount` monstros da classe `mobClass` na área. A posição é o canto do tile,
## como no WarpNode.
##   007.gat,140,100,31,17	monster	Verme (10)	1002,10,0,0,Mob007::On1002
##   → nó em (4480, 3200), mobClass 1002, amount 10, size (31, 17), e o
##     Mob007::On1002 vira npc + event (uma função do NPC Mob007)
class_name MobSpawnNode extends Node2D

@export var mobClass := 0
@export var amount := 1
## O xs,ys do eAthena: o monstro nasce num tile sorteado de cell - size / 2 a
## cell + size / 2. No tile (0, 0), o mapa todo.
@export var size := Vector2i.ZERO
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
