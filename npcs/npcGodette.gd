class_name NPC_Godette extends NpcBase

var num = 0

func _onInit():
	num += 1
	setDialogVar('Godette', name)
	dialog('{Godette}: Olá mundo... %d' % num)

func _onTalk():
	num += 1
	var _player = player.playerName
	setDialogVar('Godette', name)
	dialog(
		"{Godette}: Olá '{player}' == '%s' == '%s'." % [_player, player.playerName],
		'{Godette}: Você clicou %dx... e o original.num continua %dx.' % [num, original.num],
	)
	if (player.name == 'p1'):
		await opcoes()
	if (num < 2):
		if hasUnread(): await close() # o timer só começa depois que o jogador leu
		await map.createTimer(1).timeout
		dialog("{Godette}: Ainda está aí '{player}' == '%s' == '%s'?" % [_player, player.playerName])

func opcoes():
	var resp1 = await response(
		'Uma opçao', #resp 0
		'Outra opção', #resp 1
		op('Com resposta', [ #resp 2
			'{Godette}: Já posso responder aqui.'
		]),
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
		op('Esta opção usa uma key customizada de retorno.', '_minhaKey'), # resp '_minhaKey'
		op('Esta opção executa uma função.', funcResp), #resp funcResp()
		op('A última opção. Toquem os tambores. \\o/', [ # resp 8
			'{Godette}: Agora vou mostrar uma pausa dramática!',
			'{Godette}: ...',
			'{Godette}: ..........',
			'{Godette}: ......................... !!!',
			'{Godette}: MUITO dramática... não acha?'
		])
	)
	print(resp1)

func funcResp():
	num += 1
	dialog(
		'{Godette}: A função funcResp() é executada quando o jogador escolher esta opção',
		'{Godette}: Nossa variável agora vale %d.' % num
	)
	# posso retornar qualquer valor para o response... ele se torna a key
	return true
