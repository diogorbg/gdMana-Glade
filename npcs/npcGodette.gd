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
	if (player.name == 'p1'):
		next()
		opcoes()
	if (num < 2):
		next()
		await map.createTimer(1).timeout
		dialog("%s: Ainda está aí '%s' == '%s'?" % [name, _player, player.playerName])
	close()

func opcoes():
	## fixme opção setDialogVars()... para simplificar esse name... name... name...
	var resp = await response([
		op('Quem é você?', [
			'%s: Eu sou a %s e estou aqui para te ajudar!' % [name, name]
		], naoConhece),
		opif(false, 'Não perguntar isso.'),
		op('De onde você veio?', [
			'%s: Eu vim direto da comuninade Godot.' % name
		], naoConhece),
		opif(true, 'Porque está aqui?', [
			'%s: Assim como você, eu gosto muito de jogos.' % name
		], naoConhece),
		op('Espere aí, eu te conheço...', [
			'[player]: Espere aí, eu te conheço! Você é a %s da Comunidade Godot. Certo?!' % name,
			'%s: Exato! Sou eu mesma! E estou aqui para te ajudar.' % name
		], conhece),
		op('Bom dia Godette!', null, conhece),
	])
	prints('resp:', resp)

func naoConhece():
	dialog('Godette: Não nos conhecemos ainda... mas seremos melhores amigos!')
	return false

func conhece():
	dialog('Godette: Agora sim! Tenho certeza que seremos melhores amigos!')
	return true
