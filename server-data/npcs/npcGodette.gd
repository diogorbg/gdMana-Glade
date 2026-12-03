class_name NPC_Godette extends NpcBase

var num = 0

func _onInit():
	num += 1
	setTextVars({'Godette': name})
	dialog('{Godette}: Olá mundo... %d' % num)

# Uma vez por cópia (por jogador): as variáveis ficam para todas as conversas.
func _onStart():
	setTextVars({'Godette': name})

func _onTalk():
	num += 1
	var _player = player.playerName
	dialog(
		"{Godette}: Olá '{player}' == '%s' == '%s'." % [_player, player.playerName],
		'{Godette}: Você clicou %dx... e o original.num continua %dx.' % [num, original.num],
		'{Godette}: Seja %s!' % g('bem-vinda', 'bem-vindo'), # g(feminino, masculino), como no ML
	)
	if (player.name == 'p1'):
		await opcoes()
	if (num < 2):
		if hasUnread(): await close() # o timer só começa depois que o jogador leu
		await sleep(1000)
		dialog("{Godette}: Ainda está aí '{player}' == '%s' == '%s'?" % [_player, player.playerName])

func opcoes():
	var resp1 := await menu([
		'Uma opçao', #resp 0
		'Outra opção', #resp 1
		op('Com resposta', [ #resp 2
			'{Godette}: Já posso responder aqui.'
		]),
		op('Com várias respostas', [ #resp 3
			'{Godette}: Posso responder com esta linha.',
			'{Godette}: E mais esta outra.'
		]),
		opIf(false, 'Nem mostro esta opção', [ #resp 4
			'{Godette}: Com opIf você pode ativar/desativar opções.',
		]),
		op('Opção id: 5', [ # resp 5
			'{Godette}: Esta é a resposta id 5. Mesmo que a opção id 4 não exista.',
		]),
		op('Esta opção executa uma função.', funcResp), #resp 6
		op('A última opção. Toquem os tambores. \\o/', [ # resp 7
			'{Godette}: Agora vou mostrar uma pausa dramática!',
			'{Godette}: ...[page]..........[page]......................... !!!',
			'{Godette}: MUITO dramática... não acha?'
		]),
		op('Esta função pausa e pergunta de novo.', funcPausa), # resp 8
	])
	print(resp1)

func funcResp():
	num += 1
	dialog(
		'{Godette}: A função funcResp() é executada quando o jogador escolher esta opção',
		'{Godette}: Nossa variável agora vale %d.' % num
	)

# A função da opção pode pausar e abrir outro menu()/select(): o menu() de
# fora só continua quando ela termina.
func funcPausa():
	dialog('{Godette}: Leia isto antes de eu mexer na variável.')
	await next() # pausa antes do efeito, não para separar falas
	num += 10
	dialog('{Godette}: Pronto, agora ela vale %d.' % num)
	match await select('Legal!', 'Nem tanto.'):
		0: dialog('{Godette}: Que bom!')
		1: dialog('{Godette}: Poxa...')
