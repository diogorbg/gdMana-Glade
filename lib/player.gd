extends Node2D
class_name PlayerServer

@export var playerName: String
@export var hp: int = 100
@export var maxHp: int = 100

var flag_data = []
var quest_data: Dictionary = {}

var items_data: Dictionary[Const.TItem, int] = {
	Const.TItem.gold: 500,
	Const.TItem.slimeSoap: 3,
}

func _ready() -> void:
	if not playerName: playerName = name
#
func talkNpc(npcName: String):
	var _npc2 = (get_parent() as Map).getNpc(npcName)
	_npc2.talk(self)

func debugVar(s): print_rich('[color=#a1ffe0]%s[/color]' % s)

func hasq(quest: Const.TQuest) -> bool:
	var qName = Const.TQuest.find_key(quest)
	var bSet = qName in quest_data
	if bSet: debugVar('%s is set' % qName)
	else: debugVar('%s ... ?' % qName)
	return bSet

func getq(quest: Const.TQuest, def=0):
	var qName = Const.TQuest.find_key(quest)
	if qName in quest_data:
		debugVar('%s -> %s' % [qName, quest_data[qName]])
		return quest_data[qName]
	debugVar('%s -> def %s' % [qName, def])
	return def

func setq(quest: Const.TQuest, value):
	var qName = Const.TQuest.find_key(quest)
	quest_data[qName] = value
	debugVar('set %s: %s' % [qName, value])
	return value

func delq(quest: Const.TQuest):
	var qName = Const.TQuest.find_key(quest)
	if quest_data.erase(qName):
		debugVar('%s deleted' % qName)
	else:
		debugVar('del %s ... ?' % qName)
