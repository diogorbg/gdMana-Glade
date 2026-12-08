class_name ITEM_GrimoriumVerde extends NpcBase

# TMW-BR (eAthena), item 3210 e o "openGrimorium"
# ("eathena-data/npc/functions/livros/book_Grimoriums.conf", _GrimoriumDruida).
# Description:
#    The Green Grimorium, the druids' book: the class, its skills (the druid's
#    and the ones that depend on it) and all of their spells, with the reader's
#    numbers for the ones they can already cast. A skill whose required skill
#    and attributes the reader has can be activated here.
# Descrição:
#    O Grimorium Verde, o livro dos druidas: a classe, as skills dela (a do
#    druida e as que dependem dela) e todas as magias delas, com os números de
#    quem lê nas que ele já lança. A skill de que o leitor tem a skill pedida e
#    os atributos se ativa aqui. O texto: server-data/pages/grimoriumVerde.*.md.
#    Ler não gasta o livro (o original o gastava e dava de volta).

const ATIVAR := 'ativar_'

func _onUse():
	var skills := Registry.skillTree(Skill.druida)
	while true:
		var resposta := await page('grimoriumVerde', {'skills': _skills(skills), 'magias': _magias(skills)})
		if not resposta.begins_with(ATIVAR): return
		# confere de novo: o tempo passou
		var skill: int = Registry.skills.get(resposta.trim_prefix(ATIVAR), 0)
		if skill in skills and not getSkillLv(skill) and player.canLearnSkill(skill):
			setSkill(skill, 1)

## As skills com o ícone, o nível do jogador, a skill de que dependem, os
## atributos que pedem e o link para ativar a que o jogador já pode.
func _skills(skills: Array[int]) -> MarkdownText:
	var linhas := []
	for skill in skills:
		var maximo := Registry.skillMaxLevel(skill)
		var requer: int = Registry.skillRequires.get(skill, 0)
		var ativar: Variant = '—'
		if not getSkillLv(skill) and player.canLearnSkill(skill):
			# Ativar
			ativar = mdLink(l("Activate"), 'op:' + ATIVAR + Registry.skillName(skill))
		linhas.append([mdSkill(skill), '%d / %s' % [getSkillLv(skill), maximo if maximo else '∞'],
			getSkillName(requer) if requer else '—', _atributos(skill), ativar])
	# Skill, Nível, Depende de, Atributos
	return mdTable([l("Skill"), l("Level"), l("Requires"), l("Attributes"), ''], linhas)

## Os atributos mínimos da skill (INT 10, VIT 20), ou — se não pede nenhum.
func _atributos(skill: int) -> String:
	var stats: Dictionary = Registry.skillStats.get(skill, {})
	var partes := PackedStringArray()
	for stat: int in stats:
		partes.append('%s %d' % [PlayerSession.Stat.find_key(stat), stats[stat]])
	return ', '.join(partes) if partes else '—'

## Todas as magias das skills. Os números só saem nas que o jogador já lança
## (as fórmulas dividem pelo nível).
func _magias(skills: Array[int]) -> MarkdownText:
	var efeitos := {
		# Cura toda a vida do alvo. Diga a palavra com o nome de um jogador; sozinha, cura você.
		'druidaCurar': l("Heals all of the target's life. Say the word with a player's name; alone, it heals you."),
	}
	var linhas := []
	for magia in Spell.all():
		if magia.skill not in skills: continue
		var linha := [magia.word, '%s %d' % [getSkillName(magia.skill), magia.level], efeitos.get(magia.key, '')]
		if magia.levelOf(player) >= magia.level:
			var alcance := magia.rangeOf(player)
			linha.append_array([magia.manaCost(player), alcance if alcance >= 0 else '∞',
				roundi(magia.castDelay(player) / 1000.0)])
		else:
			linha.append_array(['—', '—', '—'])
		linhas.append(linha)
	# Palavra, Skill, Efeito, Mana, Alcance (tiles), Recarga (s)
	return mdTable([l("Word"), l("Skill"), l("Effect"), l("Mana"), l("Range (tiles)"), l("Cooldown (s)")], linhas)
