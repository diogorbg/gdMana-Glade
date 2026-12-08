class_name ITEM_GrimoriumVerde extends NpcBase

# TMW-BR (eAthena), item 3210 e o "openGrimorium"
# ("eathena-data/npc/functions/livros/book_Grimoriums.conf", _GrimoriumDruida).
# Description:
#    The Green Grimorium, the druids' book: the class and, for now, every spell
#    in the game, with the reader's numbers for the ones they can cast.
# Descrição:
#    O Grimorium Verde, o livro dos druidas: a classe e, por enquanto, todas as
#    magias do jogo, com os números de quem lê nas que ele já lança. O texto:
#    server-data/pages/grimoriumVerde.*.md.
#    Ler não gasta o livro (o original o gastava e dava de volta).

func _onUse():
	await page('grimoriumVerde', {'magias': _magias()})

## Por enquanto, todas as magias do jogo, para testar. Os números só saem nas
## que o jogador já lança (as fórmulas dividem pelo nível).
func _magias() -> MarkdownText:
	var classes := {
		# Cavaleiro, Druida, Mago, Ninja, Paladino, Necromante
		Skill.cavaleiro: l("Knight"), Skill.druida: l("Druid"), Skill.mago: l("Mage"),
		Skill.ninja: l("Ninja"), Skill.paladino: l("Paladin"), Skill.necromante: l("Necromancer"),
	}
	var efeitos := {
		# Aumenta a sua força de ataque.
		'cavaleiroForca': l("Raises your attack strength."),
		# Fere outro jogador com fogo.
		'magoFogo': l("Hurts another player with fire."),
		# Invoca esqueletos. Gasta um osso.
		'necromanteEsqueleto': l("Summons skeletons. Uses up a bone."),
		# Cura toda a vida do alvo. Diga a palavra com o nome de um jogador; sozinha, cura você.
		'druidaCurar': l("Heals all of the target's life. Say the word with a player's name; alone, it heals you."),
		# Faz um frasco de Veneno de Ninfas.
		'ninjaPoison': l("Makes a bottle of Nymph Poison."),
		# Invoca um anjo. Gasta uma pena de anjo.
		'paladinoAnjo': l("Summons an angel. Uses up an angel feather."),
		# Leva você até outro jogador.
		'ninjaTeleporte': l("Takes you to another player."),
	}
	var linhas := []
	for magia in Spell.all():
		var classe := '%s %d' % [classes.get(magia.skill, Registry.skillName(magia.skill)), magia.level]
		var linha := [magia.word, classe, efeitos.get(magia.key, '')]
		if magia.levelOf(player) >= magia.level:
			var alcance := magia.rangeOf(player)
			linha.append_array([magia.manaCost(player), alcance if alcance >= 0 else '∞',
				roundi(magia.castDelay(player) / 1000.0)])
		else:
			linha.append_array(['—', '—', '—'])
		linhas.append(linha)
	# Palavra, Classe, Efeito, Mana, Alcance (tiles), Recarga (s)
	return mdTable([l("Word"), l("Class"), l("Effect"), l("Mana"), l("Range (tiles)"), l("Cooldown (s)")], linhas)
