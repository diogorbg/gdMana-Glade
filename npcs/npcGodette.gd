extends NpcRes
class_name  NpcGodette

var num = 0

func _onInit():
	num += 1
	setDialogVar('Godette', name)
	dialog('{Godette}: Olá mundo... %d' % num)
	close()

func _onTalk():
	num += 1
	var _player = player.playerName
	setDialogVar('Godette', name)
	dialog([
		"{Godette}: Olá '{player}' == '%s' == '%s'." % [_player, player.playerName],
		'{Godette}: Você clicou %dx... e o npcMap.num continua %dx.' % [num, npcMap.num],
	])
	if (player.name == 'p1'):
		next()
		opcoes()
	if (num < 2):
		next()
		await map.createTimer(1).timeout
		dialog("{Godette}: Ainda está aí '{player}' == %s' == '%s'?" % [_player, player.playerName])
	close()

func opcoes():
	var resp1 = await response([
		'Uma opçao', #resp 0
		'Outra opção', #resp 1
		op('Com resposta', '{Godette}: Já posso responder aqui.'), #resp 2
		op('Com várias respostas', [ #resp 3
			'{Godette}: Posso responder com esta linha.',
			'{Godette}: E mais esta outra.'
		]),
		opif(false, 'Nem mostro esta opção', [ #resp 4
			'{Godette}: Com opif você pode ativar/desativar opções.',
		]),
		op('Opção id: 5', [ # resp 5
			'{Godette}: Esta é a resposta id 5. Mesmo que a opção id 4 não exista.',
		]),
		op('Esta opção usa uma key customizada de retorno.', null, 'minhaKey'), # resp 'minhaKey'
		op('Esta opção executa uma função.', null, funcResp), #resp funcResp()
		op('A última opção. Toquem os tambores. \\o/', [ # resp 7
			'{Godette}: Agora vou mostrar uma pausa dramática!', NEXT,
			'{Godette}: ...', NEXT,
			'{Godette}: ..........', NEXT,
			'{Godette}: ......................... !!!', NEXT,
			'{Godette}: MUITO dramática... não acha?'
		])
	])
	print(resp1)
	next()
	var resp = await response([
		op('Quem é você?', [
			'{Godette}: Eu sou a {Godette} e estou aqui para te ajudar!'
		], naoConhece),
		opif(false, 'Não perguntar isso.'),
		op('De onde você veio?', [
			'{Godette}: Eu vim direto da comuninade Godot.'
		], naoConhece),
		opif(true, 'Porque está aqui?', [
			'{Godette}: Assim como você, eu gosto muito de jogos.'
		], naoConhece),
		op('Espere aí, eu te conheço...', [
			'[player]: Espere aí, eu te conheço! Você é a {Godette} da Comunidade Godot. Certo?!',
			'{Godette}: Exato! Sou eu mesma! E estou aqui para te ajudar.'
		], conhece),
		op('Bom dia {Godette}!', null, conhece),
	])
	prints('resp:', resp)

func funcResp():
	num += 1
	dialog([
		'{Godette}: A função funcResp() é executada quando o jogador escolher esta opção',
		'{Godette}: Nossa variável agora vale %d.' % num
	])
	# posso retornar qualquer valor para o response... ele se torna a key
	return true

func naoConhece():
	dialog('{Godette}: Não nos conhecemos ainda... mas seremos melhores amigos!')
	return false

func conhece():
	dialog('{Godette}: Agora sim! Tenho certeza que seremos melhores amigos!')
	return true
