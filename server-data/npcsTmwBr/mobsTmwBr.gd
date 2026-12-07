@abstract class_name MobsTmwBr extends NpcBase

# "res://server-data/npcsTmwBr/mob_points.conf", "mob_contagem.conf" e "mob_funcoes.conf"
# TMW-BR (eAthena), as funções globais dos scripts de monstros.
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/
# Descrição:
#    A base dos _mobs.txt de cada mapa (NPC_Mobs007): o bilhete do Verme
#    guloso e as abelhas da colmeia. Os Pontos de Monstro (MobPoints) e as
#    contagens das quests de caça (mobContagem) ficam no autoload db (o
#    GameDb, com o mobsQuest.tsv).

## bilheteVermeGuloso: o Bilhete Mágico que o Verme comeu (a quest do Miraj,
## magico.gd), uma vez por sessão.
func bilheteVermeGuloso() -> void:
	if player.temp.get('bilheteVerme', 0) > 1: return
	if not checkItems({}, {Item.bilheteMagico: 1}):
		player.message('Encontrei um Bilhete Mágico, mas não tenho espaço para carregá-lo!')
		return
	addItem(Item.bilheteMagico)
	player.temp['bilheteVerme'] = 2
	player.message('Consegui um Bilhete Mágico!')

## sumonaAbelhas: a colmeia que morre solta abelhas em volta do tile (x, y),
## até 5 vivas com o [param evento] (o "4 - mobcount" do original, que conta
## uma a menos).
func sumonaAbelhas(x: int, y: int, evento: Callable) -> void:
	var n := 5 - map.mobCount(evento)
	if n < 1: return
	map.areaMonster(x - 2, y - 2, x + 2, y + 2, 1049, n, evento)
