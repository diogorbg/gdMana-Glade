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
#    Para quem já tem o livro, ele mostra os ovos de monstro do jogador
#    (ITEM_OvoMonstro): o nível, a vida, o dano, a defesa e a exp de cada
#    companheiro, e o link que o chama ou guarda (como usar o ovo). O texto:
#    server-data/pages/companheiros.*.md.

## As respostas dos links da página: o prefixo e o id do ovo.
const CHAMAR := 'chamar_'
const GUARDAR := 'guardar_'

func _onTalk():
	if countItem(Item.grimoriumVerde) > 0:
		# o save de antes da classe vir com o livro
		if not getSkillLv(Skill.druida): setSkill(Skill.druida, 1)
		# Larne: Cuide bem do seu Grimorium Verde. A floresta fala por ele.
		dialog(l("Larne: Take good care of your Green Grimorium. The forest speaks through it."))
		await menu([
			# Como estão os meus companheiros?
			op(l("How are my companions doing?"), _companheiros),
			# Até mais.
			op(l("See you.")),
		])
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

## A página dos ovos do jogador, um por linha, com o link para chamar ou
## guardar o companheiro, que a mostra de novo.
func _companheiros() -> void:
	if _ovos().is_empty():
		# Larne: Você não tem nenhum ovo de monstro. Quando achar um, traga para eu ver.
		dialog(l("Larne: You have no monster eggs. When you find one, bring it to me."))
		return
	# Larne: Deixe-me ver os seus ovos.
	dialog(l("Larne: Let me see your eggs."))
	while true:
		var vinculum := getSkillLv(Skill.vinculum)
		var resposta := await page('companheiros', {
			# Companheiros fora ao mesmo tempo (Vinculum): %d.
			'vinculum': l("Companions out at once (Vinculum): %d.") % vinculum if vinculum
				# Sem o Vinculum, nenhum ovo se abre para você.
				else l("Without Vinculum, no egg opens for you."),
			# Ovo, Nível, Vida, Dano, Defesa, Exp
			'ovos': mdTable([l("Egg"), l("Level"), l("Life"), l("Damage"), l("Defense"), l("Exp"), ''], _linhas(vinculum > 0)),
		})
		var chamar := resposta.begins_with(CHAMAR)
		if not chamar and not resposta.begins_with(GUARDAR): return
		# confere de novo: o tempo passou
		var ovo := int(resposta.trim_prefix(CHAMAR).trim_prefix(GUARDAR))
		var classe := ovo - ITEM_OvoMonstro.OVO_BASE
		if ovo in _ovos() and getSkillLv(Skill.vinculum) and chamar != ITEM_OvoMonstro.estaFora(player, classe):
			ITEM_OvoMonstro.alternar(player, classe)

## Os ovos de monstro do jogador.
func _ovos() -> Array[int]:
	var ovos: Array[int] = []
	for item: int in player.items:
		if ITEM_OvoMonstro.ehOvo(item): ovos.append(item)
	ovos.sort()
	return ovos

## Uma linha por ovo; com o Vinculum ([param podeChamar]), o link.
func _linhas(podeChamar: bool) -> Array:
	var linhas := []
	for ovo in _ovos():
		var classe := ovo - ITEM_OvoMonstro.OVO_BASE
		var xp := ITEM_OvoMonstro.expDe(player, classe)
		var lv := ITEM_OvoMonstro.nivel(classe, xp)
		var lvMax := Registry.getMob(classe).level + ITEM_OvoMonstro.NIVEIS_MAX
		var atributo := func(s: MobStatus.Stat) -> int: return ITEM_OvoMonstro.atributo(classe, lv, s)
		var link: Variant = '—'
		if podeChamar:
			# Guardar, Chamar
			link = mdLink(l("Put away"), 'op:%s%d' % [GUARDAR, ovo]) if ITEM_OvoMonstro.estaFora(player, classe) \
				else mdLink(l("Call"), 'op:%s%d' % [CHAMAR, ovo])
		linhas.append([mdItem(ovo), '%d / %d' % [lv, lvMax], atributo.call(MobStatus.Stat.MAX_HP),
			'%d–%d' % [atributo.call(MobStatus.Stat.ATK1), atributo.call(MobStatus.Stat.ATK2)],
			atributo.call(MobStatus.Stat.DEF),
			# máx.
			l("max") if lv >= lvMax else '%d%%' % ITEM_OvoMonstro.progresso(classe, xp), link])
	return linhas
