class_name NPC_Espada extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/espada007.conf"
# TMW-BR (eAthena), 007.gat,180,44 (Praia do Porto).
# Autor:
#    alastrim (Quest Zambacutou)
# Descrição:
#    Uma espada milenar cravada na rocha. Só quem tem força e vitalidade
#    altas, com Setzer e Escudo de Aço, consegue arrancar um pedaço da rocha.

## Combinação do equipamento e dos atributos (o @EQUIP e o @STATS do original):
## 0 = nenhum, 1 = só o segundo (escudo / vitalidade), 2 = só o primeiro
## (Setzer / força), 3 = os dois.
const NADA := 0
const TUDO := 3

func _onTalk():
	match getQuest(Quest.espada):
		1:
			narrator(
				'Você não se sente ameaçado pelo poder da espada.',
				'Na verdade, algo em você parece ter mudado. A energia que outrora era uma ameaça aterrorizante, agora parece fazer parte de você.',
				'Até mesmo sua Setzer não parece ser a mesma... Intrigado, você não sabe explicar o que aconteceu.',
				'Neste momento você se arrepende de não ser um especialista em magia ou alquimia, pois somente assim poderia entender o que de fato aconteceu',
			)
			return
		2:
			narrator('A espada milenar jaz calma e imponente em seu abrigo eterno.')
			return
		3:
			narrator('Na sua presença a espada milenar simplesmente não emana a sua energia desafiadora. É como se ela respeitasse o seu poder.')
			return

	narrator('Você se depara com uma espada cravada em uma rocha. Esta espada não parece ser um equipamento comum. Ela emana um tipo estranho de energia, algo que você nunca viu antes, um poder incrível. O que você gostaria de fazer?')
	match await select('Analisar a espada.', 'Retirar a espada da rocha.', 'Destruir a espada.', 'Não fazer nada.'):
		0:
			narrator(
				'Olhando de perto você percebe que realmente não se trata de uma espada qualquer. Com absoluta certeza ela não é feita de aço comum...',
				'Após uma análise mais detida você nota uma interessante semelhança entre o material da espada e a própria rocha... elas parecem estar ligadas há milênios!',
				"Ao examinar a base da rocha você percebe uma inscrição. Letras quase apagadas, provavelmente cravadas na rocha há seculos... Com dificuldade, você finalmente entende a inscrição, que diz: 'BRAVO GUERREIRO, PROTEJA-SE COM AÇO E MERGULHE SUA LANÇA EM ESSENCIA DE MONSTRO. MUITO CUIDADO E BOA SORTE.'",
			)
		1:
			##fixme: o PlayerServer ainda não tem nível (BaseLevel)
			#if player.baseLevel >= 80:
				#narrator('Você é incapaz de retirar a espada, mas sente que possui o potencial necessário para superá-la.')
				#return
			narrator('A espada está definitivamente cravada na rocha. Você é absolutamente incapaz de retirá-la.')
		2:
			await _destruir()

## L_DEST
func _destruir():
	# descobrir o comportamento destas funções
	##fixme: o PlayerServer ainda não tem atributos nem equipamento (readparam, getequipid)
	var equip := NADA
	var stats := NADA
	#var escudo := getequipid(equip_hand2) == Item.escudoAco
	#var setzer := getequipid(equip_hand1) == Item.setzer
	#equip = int(setzer) * 2 + int(escudo)
	#var forte := readparam(bStr) >= 90
	#var saudavel := readparam(bVit) >= 94
	#stats = int(forte) * 2 + int(saudavel)
	narrator('Você assume uma posição ofensiva e se prepara investir contra a espada.')

	if stats == TUDO and equip == TUDO:
		await _fim()
		return
	# Só força ou só vitalidade, sem nenhum equipamento: o original não trata e só fecha.
	if equip == NADA and stats in [1, 2]: return

	#var arma := getequipid(equip_hand1)
	#setTextVars({'arma': getItemName(arma) if arma != -1 else 'apenas sua coragem e sem qualquer arma'})
	setTextVars({'arma': 'apenas sua coragem e sem qualquer arma'})
	narrator('Com {arma} em mãos, você tenta destruir a espada.')
	var x := rand(162, 170) # para onde a espada empurra o jogador
	var y := rand(44, 46)

	match [stats, equip]:
		[0, 0]: # L_LONGE
			narrator(
				'Mas ela te supera em todos os sentidos.',
				'Neste momento o poder da espada é tão superior que te puxa violentamente em direção ao centro de sua energia e te lança para o outro lado do lago!',
			)
			await close()
			##fixme: o mapa 008 ainda não está no servidor
			#player.warp("008", 30, 43)
			#message(strcharinfo(0), "Você bateu a cabeça em cheio na árvore!")
			player.percentHeal(-100, 0)
		[0, 3]: # L_STATS
			narrator(
				'Você se sente bem protegido com seu equipamento e sua arma parece ser capaz de causar dano à estrutura da espada',
				'Mas mesmo usando toda sua força, você consegue dar apenas um leve toque na espada, incapaz de causar qualquer estrago. E ao atingir a espada uma grande quantidade de energia parece vir em sua direção...',
			)
			await close()
			player.warp("007", x, y)
			player.percentHeal(-60, 0)
			#message(strcharinfo(0), "Você ainda é pouco saudável, e toda aquela energia não faz mais do que te machucar, te empurrando vários metros para trás!")
		[1, 3]: # L_STR
			# No original, as falas vêm depois do close2 (a caixa reabre).
			await close()
			narrator(
				'Você se sente bem protegido com seu equipamento e tem confiança de que pode aguentar até os mais fortes golpes infligidos pelos mais terríveis monstros do mundo de Mana.',
				'No entanto, ao realizar o ataque contra o seu alvo, você não é capaz de causar qualquer dano... Diante de seu atual adversário você se sente com a força de um verme!',
			)
		[2, 3]: # L_VIT
			narrator(
				'Você se sente bem protegido com seu equipamento e sua arma parece ser capaz de causar dano à estrutura da espada. Você se sente forte o bastante para causar um belo estrago!',
				'No entanto, poucos centímetros antes de atingir o seu alvo, suas mãos ficam paralizadas!',
			)
			await close()
			player.percentHeal(-40, 0)
			player.warp("007", x, y)
			#message(strcharinfo(0), "Aproveitando-se de sua fragilidade e falta de saúde, a força de reação da espada conseguiu impedir seu movimento, te atingindo em cheio e te lançando vários metros para trás...")
		[3, 0]: # L_EQUIP
			narrator('Você se sente forte o bastante para quebrar a espada em vários pedaços e suficientemente saudável para suportar sua reação!')
			await close()
			player.percentHeal(-80, 0)
			#message(strcharinfo(0), "No entanto, por mais saudável e mais forte que você se sinta, sua arma parece titubear e tremer involuntáriamente diante do alvo, e a sua reação praticamente destrói seus precários equipamentos de proteção!")
		[3, 1]: # L_SET
			narrator(
				'Você se sente forte o bastante para quebrar a espada em vários pedaços e suficientemente saudável para suportar sua reação!',
				'No entanto, apesar de suportar facilmente a reação da espada e investir contra ela com toda sua força, sua arma parece titubear e tremer involuntáriamente diante do alvo.',
			)
		[3, 2]: # L_ESC
			narrator('Você se sente forte o bastante para quebrar a espada em vários pedaços e suficientemente saudável para suportar sua reação!')
			await close()
			player.percentHeal(-70, 0)
			#message(strcharinfo(0), "No entanto, por mais saudável e mais forte que você se sinta, a reação da espada praticamente destrói seus equipamentos de proteção!")
		[0, 1]: # L_SETSTATS
			narrator('Você se sente protegido com seu equipamento e isso te deixa bastante confiante.')
			await close()
			player.warp("007", x, y)
			player.percentHeal(-60, 0)
			#message(strcharinfo(0), "Mas ao receber a reação da espada você é empurrado com violência e percebe que não é suficientemente forte e saudável! E sua arma? Ela pareceu tomar vida própria, tremendo e se movimentando estranhamente à medida em que se aproximava do alvo.")
		[0, 2]: # L_ESCSTATS
			narrator('Você sente bastante confiança em sua arma, pois sabe que ela atingirá o seu destino sem misericórdia.')
			await close()
			player.warp("007", x, y)
			player.percentHeal(-80, 0)
			#message(strcharinfo(0), "Ao sentir a reação da espada você é empurrado com violência e percebe que não é suficientemente forte e saudável... Até mesmo seu equipamento de proteção parece ter sofrido as conseqüencias, não sendo completamente destruído por muito pouco!")
		[1, 1]: # L_STRSET
			narrator(
				'Você se sente protegido por seu equipamento e tem bastante confiança em sua defesa, mas ainda assim se dirige com cautela em direção ao seu alvo, temendo uma reação fatal!',
				'Mas apesar de não sofrer dano por parte da espada, todo seu esforço é inútil. Sua arma parece tomar vida própria, executando movimentos estranhos, diferentes daqueles que você pretende executar...',
				'Além disso, você se sente sem força e não acredita que seja capaz de causar dano à espada, mesmo se seu equipamento o obedecesse',
			)
		[1, 2]: # L_STRESC
			narrator(
				'Você tem bastante confiança em sua defesa, e sabe que sua arma não vai te decepcionar!',
				'Mas, ao investir com todo seu esforço contra a espada, você é incapaz de causar qualquer dano, como se não golpeasse com força suficiente.',
			)
			await close()
			player.percentHeal(-70, 0)
			#message(strcharinfo(0), "Você também percebe que mesmo com uma boa defesa, a poder de reação da espada praticamente destrói seus frágeis equipamentos de proteção, causando graves ferimentos em seu corpo")
		[2, 1]: # L_VITSET
			narrator('Você se sente protegido por seu equipamento e tem bastante confiança em sua força bruta, por isso parte para cima do seu alvo sem misericórdia!')
			await close()
			player.warp("007", x, y)
			player.percentHeal(-60, 0)
			#message(strcharinfo(0), "Mas, ao tentar se defender da reação da espada, você é violentamente empurrado e percebe que mesmo com seu bom equipamento o dano ao seu corpo ainda é muito grande, pois sua saúde não é boa o suficiente...")
			#message(strcharinfo(0), "E mesmo que conseguisse continuar atacando, sua arma provavelmente não conseguiria acertar o alvo, pois ela se comporta de modo bastante estranho ao se aproximar da espada...")
		[2, 2]: # L_VITESC
			narrator('Você tem bastante confiança em sua força bruta, e sabe que sua arma não vai te decepcionar!')
			await close()
			player.percentHeal(-90, 0)
			player.warp("007", x, y)
			#message(strcharinfo(0), "Mas, ao investir com todo seu esforço contra a espada, você é atingido pela força de reação da espada pouco antes de concretizar o seu golpe e é violentamente empurrado para trás.")
			#message(strcharinfo(0), "Com pouca saúde e protegido apenas por um frágil equipamento, você sofre um golpe praticamente fatal!")

## L_FIM: força, vitalidade, Setzer e Escudo de Aço.
func _fim():
	narrator(
		'Você se prepara, toma distância e aplica um golpe com toda sua força! A espada reage, liberando uma incrível energia, mas todo esse poder é incapaz de te deter.',
		'Você acerta um novo golpe bem no centro da lâmina da espada, mas ela párece indestrutível! No entanto, você se sente diferente, mais forte, sua espada também não parece ser a mesma!',
		'Você começa a desconfiar que esta espada é de fato indestrutível, e tenta um último golpe, visando a base de sua lâmina, mas erra o alvo e arranca um pedaço da rocha!',
	)
	await next() # segura a leitura antes de dar o pedaço da rocha
	##fixme: o gdMana ainda não tem limite de inventário (@inventorylist_count)
	#if inventarioCheio:
		#narrator('Você causou um belo estrago na rocha que sustenta a espada, arrancando um pedaço da mesma. No entanto, você não tem espaço em seu inventário para carregar este pedaço de rocha. Talvez seja interessante se livrar de alguns itens e tentar arrancar outro pedaço...')
		#return
	addItem(Item.lascaRocha)
	narrator('Você pega o pedaço de rocha e decide não mais perturbar esta entidade tão poderosa. Ao menos você se sente satisfeito, pois o pedaço de rocha que carrega em suas mãos torna-se um simbolo do seu próprio poder')
	#player.baseExp += 100000
	setQuest(Quest.espada, 1)
