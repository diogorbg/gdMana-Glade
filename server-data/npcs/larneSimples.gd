class_name NPC_LarneSimples extends NpcBase

# Mana GlaDe, a partir do Larne do TMW-BR (eAthena),
# "eathena-data/npc/009-3_ReinoLilit/MestreDosDruidas.conf" (quest de Sky).
# Description:
#    Larne, the Master of the Druids, in a simple version: he gives the Green
#    Grimorium, with no level, quest or class. For the tests, the book comes
#    with the druid class.
# Descrição:
#    Larne, o Mestre dos Druidas, numa versão simples: dá o Grimorium Verde sem
#    pedir nível, quest nem classe. O livro: ITEM_GrimoriumVerde.
#    Para os testes, o livro já vem com a classe druida.

func _onTalk():
	if countItem(Item.grimoriumVerde) > 0:
		# o save de antes da classe vir com o livro
		if not getSkillLv(Skill.druida): setSkill(Skill.druida, 1)
		# Larne: Cuide bem do seu Grimorium Verde. A floresta fala por ele.
		dialog(l("Larne: Take good care of your Green Grimorium. The forest speaks through it."))
		return

	# Você vê um homem de armadura feita com plantas.
	narrator(l("You see a man in armor made of plants."))
	dialog(
		# Larne: Olá, {player}. Eu sou Larne, o Mestre dos Druidas e das Druidesas do Mundo de Mana.
		l("Larne: Hello, {player}. I am Larne, the Master of the Druids of the World of Mana."),
		# Larne: Por favor, não machuque estas fadas.
		l("Larne: Please don't hurt these fairies."),
	)
	var quer := await menu([
		# Pode me ensinar os segredos da floresta?
		op(l("Can you teach me the secrets of the forest?")),
		# Só estou de passagem.
		op(l("I'm just passing by.")),
	])
	if quer != 0:
		# Larne: Então vá em paz, e pise com cuidado.
		dialog(l("Larne: Then go in peace, and tread carefully."))
		return

	dialog(
		# Larne: Os druidas curam os feridos e conhecem as poções. Somos péssimos na linha de frente, mas ninguém fica de pé por muito tempo sem nós.
		l("Larne: Druids heal the wounded and know the potions. We are terrible on the front line, but no one stays standing for long without us."),
		# Larne: Tome este Grimorium Verde. Nele você vai anotar os segredos dos druidas.
		l("Larne: Take this Green Grimorium. In it you will write down the secrets of the druids."),
	)
	addItem(Item.grimoriumVerde)
	setSkill(Skill.druida, 1)
	# Larne: Abra-o sempre que quiser lembrar o que já aprendeu.
	dialog(l("Larne: Open it whenever you want to remember what you have learned."))
