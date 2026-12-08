class_name NPC_Gismo extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/gismo.conf"
# TMW-BR (eAthena), 007.gat,66,35 (Praia do Porto), área 4x4.
# Autor:
#    Lunovox - The Mana World BR - http://forums.themanaworld.com.br/
# Descrição:
#    Parte da quest Caçador de Necromantes. Gismo paquera as garotas e
#    esnoba os garotos; em troca de 50 Tocos de Madeira, ele conta como
#    reconhecer um necromante.

func _onTalk():
	var cacador := getQuest(Quest.cacadorNecromantes) == 1
	var capitulo := getQuest(Quest.gismoCapitulo)
	if player.isMale():
		if not cacador or capitulo == 2: _esnobaGarotos()
		elif capitulo == 0: await _conversaComGarotos()
		elif capitulo == 1: await _retornoGarotos()
	else:
		if not cacador or capitulo == 2: await _cantaGarotas()
		elif capitulo == 0: await _conversaComGarotas()
		elif capitulo == 1: await _retornoGarotas()

## A previsão do Oráculo: só para quem é caçador, senão o Gismo só paquera.
func _dica() -> String:
	if getQuest(Quest.cacadorNecromantes) != 1: return ''
	match getQuest(Quest.gismoCapitulo):
		0: return g(
			'Você será galanteada exageradamente por um homem na vila dos pescadores que tem informações importantes sobre como encontrar um necromante.',
			'Você será extorquido por um homem na vila dos pescadores que tem informações importantes sobre como encontrar um necromante.',
		)
		1: return g(
			'Você está sendo extorquida e galanteada exageradamente por um homem que precisa de muita madeira.',
			'Você está sendo extorquido por um homem que precisa de muita madeira.',
		)
	return ''

# --- Parte da fala feminina -----------------------------------------------

func _cantaGarotas():
	dialog(
		'Gismo: Fiu! Fiu! Você é muito bonita, {player}!',
		'Gismo: Você é a nora que mamãe pediu a Deus.',
		'Gismo: Quer sair comigo, {player}?',
	)
	await menu([
		op('Não, já tenho namorado.', [
			'Gismo: Tem nada não, {player}!',
			'Gismo: ;] Não sou ciumento!',
		]),
		op('Não saio com garotos feios.', _falaAoContrario),
		'O.o',
	])

func _falaAoContrario():
	dialog(
		'Gismo: Então por que você não faz como eu?',
		'Gismo: XD Fale sempre ao contrário sobre a beleza das pessoas!',
	)
	await select('(o.O?)', 'Ninguém merece!')

func _conversaComGarotas():
	dialog(
		'{player}: Sou uma Caçadora de Criminosos!',
		'{player}: Posso te prender por "desacato à autoridade".',
		'Gismo: Mesmo assim é muito linda! X]',
		'{player}: Cale a boca e escute o que vou te perguntar!',
		'{player}: Você conhece algum criminoso?',
		'Gismo: Conheço sim!',
	)
	await select('Quem?', 'Onde ele está?')
	dialog('Gismo: XD Você!')
	await select('Eu? Por que?', 'Melhor explicar isso logo!')
	dialog(
		'Gismo: Você roubou meu coração e a beleza de todas as garotas do mundo!',
		'{player}: Ou você responde corretamente, ou terei que te prender no chilindró até abrir o bico!',
		'Gismo: Sim, meu amor.',
		'Gismo: Farei o que você sonhar! ;)',
		'Gismo: Não conheço nenhum criminoso.',
		'Gismo: Mas meu pai me disse como saber quem é um Necromante ou não.',
	)
	await select('Desembucha!', 'Diga como.')
	dialog('Gismo: ;]Só digo se você me der um beijinho e 50 [Tocos de Madeira] para terminarmos nossa casinha.')
	await select('Se eu trouxer as 50 [Tocos de Madeira], você abre o bico?')
	dialog(
		'Gismo: Isso e outras coisinhas mais! XD',
		'Gismo: Até mais meu amor.',
		'Gismo: Espero ansioso outra visita sua! ;)',
	)
	setQuest(Quest.gismoCapitulo, 1)

func _retornoGarotas():
	dialog('Gismo: Olá meu amor! Conseguiu os 50 [Tocos de Madeira]?')
	if not hasItem(Item.tocoMadeira, 50):
		await select('Tenho só %d [Tocos de Madeira], serve?' % countItem(Item.tocoMadeira), 'Não tenho todas as madeiras! E agora?')
		dialog('Gismo: =] Eu digo se você casar comigo!')
		await select('Não! Deixa que eu vou pegar o restante!', 'Prefiro ir pegar [Tocos de Madeira]!')
		return
	dialog(
		'{player}: Tenho todas as madeiras que você precisa.',
		'{player}: Agora, me diga de uma vez como saber quem é Necromante!',
		'Gismo: Está faltando meu beijinho. X*',
	)
	await select('Nada de beijinhos. (-_-#)', 'Ou você abre o bico de uma vez ou te mato!')
	dialog(
		'Gismo: É tão bonita quanto é violenta! O_O',
		'Gismo: ¬_¬ Está certo! Eu falo!',
		'Gismo: Meu falecido pai me disse, quando eu era pequeno, que se eu visse alguém portando uma caveira com uma cruz marcada com sangue na testa, era para eu sair fugindo. O.O',
		'Gismo: O.O Pois quando um necromante estiver por perto, alguém vai perder sua alma.',
	)
	await select('Certo! Eu só precisava disto mesmo!', 'Porque não disse isso antes?', 'Até nunca mais!')
	delItem(Item.tocoMadeira, 50)
	setQuest(Quest.gismoCapitulo, 2)

# --- Parte da fala masculina ----------------------------------------------

func _esnobaGarotos():
	dialog(
		'Gismo: O que você quer, {player}?',
		'Gismo: Não está vendo que eu estou tentando paquerar garotas?',
	)

func _conversaComGarotos():
	dialog(
		'{player}: Sou um Caçador de Criminosos!',
		'{player}: Você conhece algum criminoso?',
		'Gismo: ¬-¬ Não conheço nenhum criminoso.',
		'Gismo: Mas meu pai me ensinou como descobrir se alguém é um Necromante.',
	)
	await select('Então me diga como.', 'Desembucha de uma vez, homem de Deus!')
	dialog('Gismo: ¬-¬ Só digo se você conseguir 50 [Tocos de Madeira] para terminar minha casinha.')
	await select('Esta certo vou pegar!', 'Só isso! Fácil demais!')
	setQuest(Quest.gismoCapitulo, 1)

func _retornoGarotos():
	dialog('Gismo: Conseguiu os 50 [Tocos de Madeira]?')
	if not hasItem(Item.tocoMadeira, 50):
		await select('Tenho só %d [Tocos de Madeira], serve?' % countItem(Item.tocoMadeira))
		dialog(
			'Gismo: ¬-¬ Infelizmente não serve, não!',
			'Gismo: Só serve se for 50 [Tocos de Madeira].',
		)
		await select('Vou pegar o restante!', '(¬-¬ Ele está abusando da minha boa vontade.)')
		return
	dialog(
		'{player}: Tenho todas as madeiras que você precisa.',
		'{player}: Agora, me diga de uma vez como saber quem é Necromante!',
		'Gismo: ¬_¬ Meu falecido pai me disse, quando eu era pequeno, que se eu visse alguém portando uma caveira com uma cruz marcada com sangue na testa, era para eu sair correndo.',
		'Gismo: Pois quando um necromante estiver por perto, alguém vai perder sua alma! O.O',
	)
	await select('Certo! Eu só preciso disto mesmo!', 'Porque não disse isso antes?', 'Até nunca mais!')
	delItem(Item.tocoMadeira, 50)
	setQuest(Quest.gismoCapitulo, 2)

# --- OnTouch: quando o jogador se aproxima do NPC -------------------------

# descobrir o comportamento destas funções (área de toque 9x9 na cena)
func _onTouch():
	if player.isMale(): return
	#npctalk(any(
		#"Fiu! Fiu! Que garota mais bonita!?",
		#"##6"+strcharinfo(0) +"##0, te dou casa, comida e 3kkGP por mês se você for minha esposa. Quer?",
		#"Fiu! Fiu! ##6"+ strcharinfo(0) +"##0 é a nora que mamãe pediu a Deus!",
	#))
