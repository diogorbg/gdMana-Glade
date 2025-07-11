extends Npc
class_name NpcTestes

func onStart():
	print(npcName)
	print('Olá mundo... estarei aqui, caso alguém precise')
	print()

func onTalk():
	mesName(npcName)
	var _player = getName()
	mesq('Olá %s == %s' % [_player, getName()], '...')
	await map.get_tree().create_timer(1).timeout
	mesq('Ainda etá aí %s == %s?' % [_player, getName()])
