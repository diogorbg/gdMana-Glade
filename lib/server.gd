extends Const
class_name  Server

var maps: Array[Node]

func _ready() -> void:
	for map in get_children():
		print('map: %s' % map.name)
		for npc in map.get_children():
			#if map is not Npc: continue
			(npc as Npc).printHead()
