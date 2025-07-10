extends NpcRes
class_name  NpcTestesBase

func _onInit():
	print('olá mundo... %s' % name)

func _onTalk():
	print('### %s ###' % name)
	print('Olá %s' % player.playerName)
