extends Resource
class_name  NpcRes

var npcMap: NpcRes = self
var player: PlayerServer
var npcs: Dictionary[String, NpcRes]

@export var name: String
@export_multiline var desc: String

func _onInit(): print('%s._onInit()' % name)
func _onStart(): print('%s._onStart()' % name)
func _onTalk(): print('%s._onTalk()' % name)

func listNpcs():
	for key in npcs.keys():
		print("| '%s' '%s'" % [key, npcs[key].name])

func talk(_player: PlayerServer):
	var _npc = NpcTestesBase.new()
	npcs.get_or_add('id#'+_player.playerName, _npc)
	_npc.name = name
	_npc.npcMap = self
	_npc.player = _player
	_npc._onStart()
	_npc._onTalk()
