extends Const
class_name PlayerServer

@export var playerName: String
@export var hp: int = 100
@export var maxHp: int = 100

@export var items_data: Dictionary[Item, int] = {
	Item.gold: 500,
	Item.slimeSoap: 3,
}

func _ready() -> void:
	if not playerName: playerName = name

func talkNpc(npc: Npc):
	npc.talk(self)
