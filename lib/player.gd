extends Const
class_name PlayerServer

@export var playerName: String
@export var hp: int = 100
@export var maxHp: int = 100

@export var items_data: Dictionary[TItem, int] = {
	TItem.gold: 500,
	TItem.slimeSoap: 3,
}

func _ready() -> void:
	if not playerName: playerName = name

func talkNpc(npc: Npc):
	npc.talk(self)
