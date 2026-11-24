extends Node2D
class_name  Server

var maps: Array[Node]
var players: Array[PlayerServer]

#func _ready() -> void:
	#if not visible: return
	#for map in get_children():
		#print('map: %s' % map.name)
		#for npc in map.get_children():
			##if map is not Npc: continue
			#(npc as Npc).printHead()
