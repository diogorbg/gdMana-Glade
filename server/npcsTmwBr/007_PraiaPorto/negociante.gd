class_name NPC_Negociante extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/negociante.conf"
# TMW-BR (eAthena), 007.gat,72,57 (Praia do Porto).
# Descrição:
#    O Negociante ensina a habilidade de negociar com outros jogadores
#    (skill 2) por 5 GP. O original guarda o texto em inglês do TMW nos
#    comentários @en.

const TRADE_SKILL := 2

func _onTalk():
	##fixme: o PlayerServer ainda não tem habilidades (getskilllv/setskill)
	#if player.getSkillLv(TRADE_SKILL) > 0:
		#await _jaTemSkill()
		#return

	# en: "Hello. I came here to trade wares with the people of Fishing Village. Unfortunately for you, I've traded everything I had."
	dialog('Negociante: Olá. Eu vim aqui para negociar mercadorias com o povo da Vila dos Pescadores. Infelizmente para você, já troquei tudo que eu tinha.')
	# en: "Oh. I'll go then." / "You don't have anything?"
	if await select('Oh! Então até logo!', 'Você não tem nada mesmo?') != 1: return

	# en: "No. I have nothing for you. Except..."
	dialog('Negociante: Não. Eu não tenho nada para você. Exceto ...')
	# en: "Yes?" / "Ok then."
	if await select('Exceto?', 'Deixa! Não quero resto!') != 0: return

	# en: "I could teach you how to trade.  It'll cost you 5GP."
	dialog('Negociante: Eu poderia lhe ensinar como negociar. Só vai custar 5GP.')
	# en: "Sure" / "No thank you"
	if await select('Certo, aceito!', 'Não, obrigado!') != 0: return
	_ensineMe()

func _ensineMe():
	if not hasItem(Item.gold, 5):
		# en: "You don't have enough GP"
		dialog('Negociante: Você não tem dinheiro suficiente!')
		return
	delItem(Item.gold, 5)
	#player.setSkill(TRADE_SKILL, 1)
	dialog(
		# en: "You can initiate trade with someone by right-clicking on them and choosing trade."
		'Negociante: Você pode iniciar uma negociação clicando o segundo botão do mouse sobre alguém. Quando aparecer um menu escolha a opção [Trade] ou [Negociar com...].',
		# en: "You'll both add the items and set the GP you're putting up then press propose trade."
		'Negociante: Você terá que adicionar os itens que está vendendo à caixa de Negociação(Trade), ou definir o dinheiro GP que deseja pagar por uma compra, em seguida pressione o botão [Propor Negócio].',
		# en: "After both parties have proposed their side, you can both review the trade, and then accept or reject by closing the window."
		'Negociante: Depois que ambas as partes propuseram seu lado, você pode tanto revisar a negociação, quanto aceitar ou rejeitar, fechando a janela de Negociação(Trade).',
		# en: "Items added to the trade cannot be removed, and so mistakes have to be dealt with by canceling the trade."
		'Negociante: Itens adicionados à janela de Negociação(trade) não podem ser removidos, portanto, os erros devem ser resolvidos mediante a anulação do negócio fechando a janela de Negociação(trade).',
		# en: "You need to press the change button to let the other person know about GP changes."
		'Negociante: Você precisa pressionar o botão de [Mudar] ou [Change] para deixar a outra pessoa saber quando de dinheiro em GP você está oferecendo pelos itens dela.',
	)

func _jaTemSkill():
	dialog(
		# en: "I still don't have anything to trade. I wonder where that shipment is...."
		'Negociante: Eu ainda não tenho nada para o negociar.', # Desnecessário ---> I wonder where that shipment is....
		'Negociante: Deseja que eu ensine novamente como negociar?',
	)
	# en: "Yes! I paid again 5GPs!" / "No! I know all I need!" / "I did everything you told me, but did not work!"
	match await select('Sim! Eu pago novamente os 5GPs!', 'Não! Já sei tudo o que preciso!', 'Nada que você me ensinou deu certo!'):
		0:
			_ensineMe()
		1:
			# en: "Ok! Goodbye!"
			dialog('Negociante: Ok! Até logo!')
		2:
			dialog(
				# en: "Unfortunately, the safe negotiation of TMW-BR does not work in client software (the game) from the old version."
				"Negociante: Verifique se você não marcou a opção 'Rejeitar propostas de negociações' em seu cliente. Uma outra possível explicação é que a negociação segura do TMW-BR não funciona em software cliente (o jogo) de versão antiga.",
				# en: =] "You can try to find a newer version on the Internet!"
				'Negociante: =] Você pode tentar encontrar uma versão mais nova na internet!',
				# en: =] "Do not be afraid to switch version. You did not lose anything in the game because all your items and levels are saved on the server that is on the internet."
				'Negociante: =] Não tenha medo de trocar de versão. Você não perderá nada que fez no jogo, pois todos os seus itens e níveis ficam gravados no servidor.',
			)
