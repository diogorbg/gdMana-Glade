class_name ITEM_GrimoriumVerde extends NpcBase

# TMW-BR (eAthena), item 3210 e o "openGrimorium"
# ("eathena-data/npc/functions/livros/book_Grimoriums.conf", _GrimoriumDruida).
# Description:
#    The Green Grimorium, the druids' book: the class and the spells the reader
#    can already cast, with their own numbers.
# Descrição:
#    O Grimorium Verde, o livro dos druidas: a classe e as magias que quem lê já
#    lança, com os números dele. O texto: server-data/pages/grimoriumVerde.*.md.
#    Ler não gasta o livro (o original o gastava e dava de volta).

func _onUse():
	await page('grimoriumVerde', {'magias': _magias()})

## As magias de druida que o jogador já lança, ou o aviso de que não há nenhuma.
func _magias() -> Variant:
	var efeitos := {
		# Cura toda a vida do alvo. Diga a palavra com o nome de um jogador; sozinha, cura você.
		'druidaCurar': l("Heals all of the target's life. Say the word with a player's name; alone, it heals you."),
	}
	var linhas := []
	for magia in Spell.all():
		if magia.skill != Skill.druida or magia.levelOf(player) < magia.level: continue
		linhas.append([magia.word, efeitos.get(magia.key, ''), magia.manaCost(player),
			magia.rangeOf(player), roundi(magia.castDelay(player) / 1000.0)])
	if linhas.is_empty():
		# As páginas seguintes estão em branco. Só um druida consegue ler as magias.
		return l("The next pages are blank. Only a druid can read the spells.")
	# Palavra, Efeito, Mana, Alcance (tiles), Recarga (s)
	return mdTable([l("Word"), l("Effect"), l("Mana"), l("Range (tiles)"), l("Cooldown (s)")], linhas)
