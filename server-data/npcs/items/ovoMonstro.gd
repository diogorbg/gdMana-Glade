class_name ITEM_OvoMonstro extends NpcBase

# Mana Glade (TMW-BR), sem original.
# Description:
#    A monster egg calls its monster as a companion, who follows and fights
#    for the player with no time limit. The egg is not spent.
# Descrição:
#    O ovo de um monstro chama o monstro dele como companheiro, que segue o
#    jogador e luta por ele sem tempo para acabar. O ovo não se gasta. As regras
#    (o limite pelo Vinculum, a troca): docs/combate.md, "Servos".

## O id do ovo é OVO_BASE + a classe do monstro (server-data/db/items.tsv).
const OVO_BASE := 8000

func _onUse():
	var lv := getSkillLv(Skill.vinculum)
	if lv <= 0:
		# Só quem conhece o Vinculum consegue chamar o que há no ovo.
		player.message(l("Only those who know Vinculum can call what is inside the egg."))
		return
	var mapa := player.get_parent() as Map
	if not mapa: return
	var classe := usedItem - OVO_BASE
	var companheiros := mapa.servantsOf(player).filter(func(m: Mob) -> bool: return not m.endsAt)
	var desteOvo := companheiros.filter(func(m: Mob) -> bool: return m.mobClass == classe)
	# todos os ovos desta classe já estão fora: guarda um
	if desteOvo.size() >= player.countItem(usedItem):
		desteOvo[0].remove()
		return
	# sem vaga, troca pelo mais antigo
	while companheiros.size() >= lv:
		companheiros.pop_front().remove()
	mapa.summon(player, classe, Map.FOREVER)
