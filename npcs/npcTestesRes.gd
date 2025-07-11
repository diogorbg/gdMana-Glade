extends NpcRes
class_name  NpcTestesRes

var num = 0

func _onInit():
	num += 1
	print('olá mundo... %s %d' % [name, num])

func _onTalk():
	num += 1
	var _player = player.playerName
	print('### %s ###' % name)
	print('Olá %s==%s. clicou %d. npcMap.%d' % [_player, player.playerName, num, npcMap.num])
	print('...')
	if (num < 2):
		await map.createTimer(1).timeout
		print('Ainda etá aí %s == %s?' % [_player, player.playerName])
