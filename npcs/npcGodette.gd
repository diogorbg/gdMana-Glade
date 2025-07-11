extends NpcRes
class_name  NpcGodette

var num = 0

func _onInit():
	num += 1
	dialog('%s: Olá mundo... %d' % [name, num])
	close()

func _onTalk():
	num += 1
	var _player = player.playerName
	dialog(
		"%s: Olá '%s' == '%s'." % [name, _player, player.playerName],
		'%s: Você clicou %dx... mas o npcMap.num continua %dx.' % [name, num, npcMap.num],
	)
	if (num < 2):
		next()
		await map.createTimer(1).timeout
		dialog("%s: Ainda está aí '%s' == '%s'?" % [name, _player, player.playerName])
	close()
