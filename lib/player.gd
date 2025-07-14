extends Node2D
class_name PlayerServer

@export var playerName: String
@export var hp: int = 100
@export var maxHp: int = 100

var flag_data = []
var quest_data: Dictionary = {}

var items_data: Dictionary[Const.Item, int] = {
	Const.Item.gold: 500,
	Const.Item.slimeSoap: 3,
}

func _ready() -> void:
	if not playerName: playerName = name
#
func talkNpc(npcName: String):
	var _npc = (get_parent() as Map).getNpc(npcName)
	_npc.talk(self)

func useItem(itemName: String):
	var _npc = (get_parent() as Map).getNpc(itemName)
	_npc.use(self)

func debugVar(s): print_rich('[color=#a1ffe0]%s[/color]' % s)

func hasq(quest: Const.Quest) -> bool:
	var qName = Const.Quest.find_key(quest)
	var bSet = qName in quest_data
	if bSet: debugVar('%s is set' % qName)
	else: debugVar('%s ... ?' % qName)
	return bSet

func getq(quest: Const.Quest, def=0):
	var qName = Const.Quest.find_key(quest)
	if qName in quest_data:
		debugVar('%s -> %s' % [qName, quest_data[qName]])
		return quest_data[qName]
	debugVar('%s -> def %s' % [qName, def])
	return def

func setq(quest: Const.Quest, value):
	var qName = Const.Quest.find_key(quest)
	quest_data[qName] = value
	debugVar('set %s: %s' % [qName, value])
	return value

func delq(quest: Const.Quest):
	var qName = Const.Quest.find_key(quest)
	if quest_data.erase(qName):
		debugVar('%s deleted' % qName)
	else:
		debugVar('del %s ... ?' % qName)
