class_name NPC_Fred extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/fred.conf"
# TMW-BR (eAthena), 007.gat,59,36 (Praia do Porto), "Fred (Guia)".
# Descrição:
#    Fred, o guia: explica combate, itens, monstros, comandos etc. Quem já
#    viu as regras e chegou ao nível 10 ganha um Chapéu de Graduação. O
#    original guarda o texto em inglês do TMW nos comentários.

func _onTalk():
	##fixme: o PlayerServer ainda não tem nível (BaseLevel)
	#if getQuestBit(Quest.tutVar, 0) and not getQuestBit(Quest.tutVar, 1) and player.baseLevel >= 10:
		#_graduacao()
		#return

	#mes "\"Would you like to know about something?\"";
	dialog('Fred o Guia: Sobre o quê você gostaria de obter mais informações?')
	while true:
		match await select(
			'Combate', 'Itens', 'Monstros', 'Estilos', 'Quests', 'NPCs',
			'Comandos', 'Status', 'Mágica', 'Atalhos', 'Leis', 'Eu já sei tudo!',
		):
			0: # Combate
				dialog(
					'Fred o Guia: Para sobreviver, as pessoas nesse mundo retiram seu sustento dos monstros.',
					'Fred o Guia: Você pode lutar contra monstros ou outros jogadores apertando a tecla [CTRL], ou clicando com o botão esquerdo do mouse.',
					'Fred o Guia: Se você se cansar de ficar sempre clicando, você pode apertar [Shift]+[CTRL] para prender o movimento.',
				)
			1: # Itens
				dialog(
					'Fred o Guia: Existem três tipos de itens.',
					'Fred o Guia: Os para consumo, os equipáveis e os genéricos.',
					'Fred o Guia: Os itens para consumo, como as poções, só podem ser usados uma vez.',
					'Fred o Guia: Depois de usados, eles desaparecerão do seu inventário.',
					'Fred o Guia: Os itens equipáveis são as armaduras, as armas e os assessórios.',
					'Fred o Guia: Eles podem ser equipados para deixar o seu visual mais interessante ou para melhorar algumas de suas características.',
					'Fred o Guia: Itens genéricos são utilizados para diferentes propósitos. Na criação de outros itens, para trocar e vender, para colecionar, etc.',
				)
			2: # Monstros
				dialog(
					'Fred o Guia: No mundo todo tem monstros, eles podem ser encontrados em quase qualquer lugar!',
					'Fred o Guia: Para lutar contra eles, por favor leia as instruções sobre [Combate].',
					'Fred o Guia: Existem três tipos de monstros: os agressivos, os neutros e os colaborativos.',
					'Fred o Guia: Os agressivos sabem sempre quando estão em perigo! Por isso, eles estão sempre de prontidão, atacando qualquer um que apareça pela frente.',
					'Fred o Guia: Os monstros neutros não tem um senso de perigo tão apurado.',
					'Fred o Guia: Eles não vão atacar ninguém a menos que sejam atacados primeiro.',
					'Fred o Guia: Normalmente, os colaborativos se comportam como monstros neutros. A não ser que algum parceiro da mesma espécie esteja em perigo, ocasião em que todos eles assumem uma postura agressiva contra o agressor.',
					'Fred o Guia: É sempre bom ver se tem muitos deles pelas redondezas antes de pensar em atacar um!',
				)
			3: # Estilos
				dialog(
					#mes "\"The stylist NPCs will cut and perm your hair!";
					'Fred o Guia: Os NPCs estilistas irão cortar o seu cabelo!',
					#mes "They are known for their hair growth formula\"";
					'Fred o Guia: Eles são conhecidos por usar uma revolucionária fórmula de crescimento de cabelo.',
				)
			4: # Quests
				dialog(
					#mes "\"There are people in the world in need of help!";
					'Fred o Guia: Há pessoas no mundo que precisam de ajuda!',
					#mes "Most of these people aren't afraid to give rewards to those who help them.";
					'Fred o Guia: A maioria destas pessoas não vão pensar 2 vezes antes de dar uma bela recompensa a quem as ajudar.',
					#mes "So be nice and help people along the way!\"";
					'Fred o Guia: Então, seja agradável e ajude as pessoas ao longo do caminho!',
				)
			5: # NPCs
				#mes "\"NPCs [Non Playable Characters] are people who are always in the game,";
				#mes "tending to many varieties of services from just chatting to helping others.\"";
				dialog('Fred o Guia: NPCs (Non Playable Characters) ou personagens não jogáveis, são personagens que estão sempre no jogo, oferecendo uma grande variedade de reaçoes, de uma simples conversa amigável até um pedido desesperado de ajuda.')
			6: # Comandos
				dialog(
					'Fred o Guia: /clear limpa a caixa de texto.',
					'Fred o Guia: /whisper [nome] permite que você envie uma mensagem privada para o jogador. Se o [nome] contiver espaços, ele deve vir entre aspas.',
					'Fred o Guia: /who mostra o número de jogadores conectados no momento.',
					'Fred o Guia: /present mostra o número de pessoas presentes nas redondezas.',
					'Fred o Guia: /where mostra o nome do mapa em que você está.',
					'Fred o Guia: /help explica como usar todos os comandos do cliente.',
				)
			7: # Status
				dialog(
					'Fred o Guia: As pessoas variam bastante na quantidade que tem de força, agilidade, destreza, inteligência, vitalidade e sorte.',
					'Fred o Guia: A força ajuda você a carregar mais itens e também lhe proporciona uma pancada mais contundente, mas acaba não sendo muito interessante caso você se foque em armas que usam projéteis, como o arco.',
					'Fred o Guia: Uma agilidade maior permite que você ataque mais rápido e tenha uma maior chance de se esquivar dos ataques contrários.',
					'Fred o Guia: Sua destreza determina a aptidão que você tem para acertar em monstros e é valiosa para jogadores que preferem armas que usam projéteis.',
					'Fred o Guia: Vitalidade determina o quanto você é resistente aos ataques e quantos golpes você pode levar antes de morrer.',
					'Fred o Guia: A inteligência é muito útil para a alquimia e para mágica, porém hoje em dia existem poucas oportunidades de se valer disso.',
					'Fred o Guia: Sua sorte determina várias coisas pequenas, entre elas o número de ataques críticos que você vai sofrer e realizar.',
					'Fred o Guia: Recomendo que você treine bastante a sua destreza, já que a maioria dos monstros por aí são difíceis de acertar sem ela.',
					'Fred o Guia: Por enquanto não se ocupe muito em trabalhar sua inteligência, afinal quase ninguém trabalha isso hoje em dia.',
				)
			8: # Mágica
				dialog(
					"Fred o Guia: Há muitos anos existia a chamada 'Esfera de Mana'. Ela ficava no continente, mas faz muito tempo que ela desapareceu!",
					'Fred o Guia: Enquanto a Esfera de Mana não for encontrada não será possível conseguir poderes mágicos neste mundo. A não ser que você já tenha nascido com tais poderes.',
				)
			9: # Atalhos
				#mes "\"There are many key combinations, press F1 for a short list of them!\"";
				dialog('Fred o Guia: Existem muitas combinações de teclas, aperte F1 para ver uma pequena lista delas!')
			10: # Leis
				#mes "\"The constable can help you with them.\"";
				dialog('Fred o Guia: O Jaime pode ajudá-lo com elas.')
			_: # Eu já sei tudo!
				dialog('Fred o Guia: Tenha um bom jogo!')
				return

## S_Grad: o presente de quem já viu as regras e chegou ao nível 10.
func _graduacao():
	##fixme: o gdMana ainda não tem limite de inventário (@inventorylist_count)
	#if inventarioCheio:
		##mes "\"I wanted to give you something, but you don't have room for it.\"";
		#dialog('Fred o Guia: Eu queria lhe dar uma coisa, mas você não tem espaço para ela.')
		#return
	#mes "\"Hey, you've been doing good, let me give you this.\"";
	dialog('Fred o Guia: Hey, você está indo muito bem, deixe-me lhe dar isto.')
	addItem(Item.chapeuGraduacao)
	setQuestBit(Quest.tutVar, 1)
