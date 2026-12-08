class_name NPC_Fred extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/fred.conf"
# TMW-BR (eAthena), 007.gat,59,36 (Praia do Porto), "Fred (Guia)".
# Descrição:
#    Fred, o guia: explica combate, atributos, monstros, itens etc. Quem já
#    viu as regras e chegou ao nível 10 ganha um Chapéu de Graduação.
#
# Diferente do original, as explicações são páginas (server-data/pages/guia*.md),
# reescritas pelo que o servidor faz de verdade, e a Magia (a Esfera de Mana
# sumida) virou Habilidades. Ficou de fora o que ainda não
# existe aqui; ao fazer, ponha na página:
#   - Comandos (/who, /whisper...): o chat;
#   - Estilos (cortar o cabelo): a função global "Barber";
#   - a força aumentar o peso que se carrega: o peso;
#   - os monstros colaborativos, que ajudam a espécie: o bit 8 do mode.
#
# Os textos estão em inglês, com l(), porque as páginas têm os dois idiomas. Os
# rótulos das tabelas são as palavras que as páginas usam: mude nos dois lugares.

func _onTalk():
	if getQuestBit(Quest.tutVar, 0) and not getQuestBit(Quest.tutVar, 1) and player.baseLevel >= 10:
		_graduacao()
		return

	# Fred o Guia: Sobre o quê você gostaria de obter mais informações?
	dialog(l("Fred the Guide: What would you like to know more about?"))
	await menuLoop([
		op(l("Combat"), _pagina.bind('guiaCombate')),
		op(l("Attributes"), _pagina.bind('guiaAtributos')),
		op(l("Monsters"), _pagina.bind('guiaMonstros')),
		op(l("Items"), _pagina.bind('guiaItens')),
		op(l("Controls"), _pagina.bind('guiaTeclas')),
		op(l("People and quests"), _pagina.bind('guiaPessoas')),
		op(l("Skills"), _pagina.bind('guiaHabilidades')),
		op(l("Laws"), [l("Fred the Guide: Jaime can help you with them.")]),
		op(l("I already know everything!"), [l("Fred the Guide: Have fun!")]).exit(),
	])

## Todas recebem as mesmas vars, porque os links levam de uma página a outra.
func _pagina(id: String):
	await page(id, {
		'acerto': player.hit,
		'esquiva': player.flee,
		'atributos': _atributos(),
		'numeros': _numeros(),
		'monstros': _monstros(),
		'habilidades': _habilidades(),
		'magias': _magias(),
	})

func _atributos() -> MarkdownText:
	var nomes: Dictionary[Param, String] = {
		Param.STR: l("Strength"), Param.AGI: l("Agility"), Param.VIT: l("Vitality"),
		Param.INT: l("Intelligence"), Param.DEX: l("Dexterity"), Param.LUK: l("Luck"),
	}
	var linhas := []
	for param in nomes:
		linhas.append([nomes[param], player.readParam(param), player.statusUpCost(param)])
	return mdTable([l("Attribute"), l("You"), l("Points to raise by 1")], linhas)

## O status calculado (PlayerStatus), nas unidades que o jogador entende.
func _numeros() -> MarkdownText:
	var flecha := player.arrowAtk if player.weaponType == Battle.BOW else 0
	@warning_ignore("integer_division")
	var defVit := player.def2 * 8 / 10 # como no Battle._defense
	return mdTable(['', l("You"), l("Comes from")], [
		[l("Attack"), '%d + %d' % [player.baseAtk, player.watk + flecha], l("Attributes + equipment")],
		[l("One hit every"), '%s s' % _decimal(player.adelay / 1000.0), l("Weapon, agility and dexterity")],
		[l("Accuracy"), player.hit, l("Level and dexterity")],
		# o golpe tira a sorte do critical (Battle.playerAttack)
		[l("Critical"), '%s%%' % _decimal((player.critical - player.luck) / 10.0), l("Luck and dexterity")],
		[l("Dodge"), player.flee, l("Level and agility")],
		[l("Perfect dodge"), '%s%%' % _decimal(player.flee2 / 10.0), l("Luck")],
		[l("Damage reduction"), l("%d%% and %d") % [player.def, defVit], l("Clothes and vitality")],
		[l("HP"), '%d (+%d)' % [player.maxHp, player.nhealHp], l("Level and vitality")],
		[l("MP"), '%d (+%d)' % [player.maxSp, player.nhealSp], l("Level and intelligence")],
	])

## Os monstros deste mapa, do mais fraco ao mais forte.
func _monstros() -> MarkdownText:
	var especies: Array[MobRes] = []
	for mob: Mob in map.mobs.values():
		if mob.status.res not in especies: especies.append(mob.status.res)
	especies.sort_custom(func(a: MobRes, b: MobRes) -> bool:
		return a.level < b.level if a.level != b.level else a.hp < b.hp)
	var linhas := []
	for m in especies:
		# o hitRate do Battle.playerAttack, a 1 tile e sem as mutações
		var acerto := clampi(80 + player.hit - (m.level + m.agility) - 2, 5, 100)
		linhas.append([m.name, m.level, m.hp, acerto, _jeito(m)])
	return mdTable([l("Monster"), l("Level"), l("HP"), l("Accuracy"), l("Behavior")], linhas)

func _jeito(m: MobRes) -> String:
	if m.mode & MobRes.Mode.PLANT: return l("Plant")
	if m.mode & MobRes.Mode.AGGRESSIVE: return l("Aggressive")
	return l("Calm") if m.mode & MobRes.Mode.CAN_MOVE else l("Still")

## As skills do jogador, com o nível e o máximo.
func _habilidades() -> MarkdownText:
	var ids := player.skills.keys()
	ids.sort()
	var linhas := []
	for skill: Skill in ids:
		var maximo := Registry.skillMaxLevel(skill)
		linhas.append([mdSkill(skill), '%d / %s' % [getSkillLv(skill), str(maximo) if maximo else '∞']])
	# Você ainda não tem nenhuma.
	if not linhas: return md(l("You don't have any yet."))
	return mdTable([l("Skill"), l("Level")], linhas)

## As magias que o jogador já lança, com os números dele (como no grimório).
func _magias() -> MarkdownText:
	var linhas := []
	for magia in Spell.all():
		if magia.levelOf(player) < magia.level: continue
		var alcance := magia.rangeOf(player)
		linhas.append([magia.word, mdSkill(magia.skill as Skill), magia.manaCost(player),
			str(alcance) if alcance >= 0 else '∞', roundi(magia.castDelay(player) / 1000.0)])
	# Nenhuma ainda.
	if not linhas: return md(l("None yet."))
	return mdTable([l("Word"), l("Skill"), l("Mana"), l("Range (tiles)"), l("Cooldown (s)")], linhas)

## O separador decimal também é do idioma: a tradução do "." é ",".
func _decimal(valor: float) -> String: return String.num(valor, 1).replace('.', l("."))

## S_Grad: o presente de quem já viu as regras e chegou ao nível 10.
func _graduacao():
	if not checkItems({}, {Item.chapeuGraduacao: 1}):
		# Fred o Guia: Eu queria lhe dar uma coisa, mas você não tem espaço para ela.
		dialog(l("Fred the Guide: I wanted to give you something, but you don't have room for it."))
		return
	# Fred o Guia: Hey, você está indo muito bem, deixe-me lhe dar isto.
	dialog(l("Fred the Guide: Hey, you've been doing good, let me give you this."))
	addItem(Item.chapeuGraduacao)
	setQuestBit(Quest.tutVar, 1)
