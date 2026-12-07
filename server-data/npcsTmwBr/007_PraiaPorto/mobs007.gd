class_name NPC_Mobs007 extends MobsTmwBr

# "res://server-data/npcsTmwBr/007_PraiaPorto/_mobs.txt"
# TMW-BR (eAthena), 007.gat (Praia do Porto), "Mob007" (gerado pelo TMW Converter).
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (abelhas: 16/11/2010)
# Descrição:
#    Os eventos de morte dos monstros do 007 (o MobSpawnNode.event de cada
#    spawn) que são do mapa: o bilhete do Verme guloso e as abelhas das 7
#    colmeias. Os Pontos de Monstro e as contagens das quests de caça (os
#    On1002, On1003...) ficam no autoload db (o mobsQuest.tsv).

## On1002_guloso
func _onVermeGuloso(_mob: Mob):
	bilheteVermeGuloso()

## On1337_1 a On1337_7: cada colmeia tem as suas abelhas (o On1049_N), que o
## nome do spawn separa.
func _onColmeia(mob: Mob):
	var cell := mob.spawn.cell()
	sumonaAbelhas(cell.x, cell.y, _onAbelha.bind(String(mob.spawn.name)))

## On1049_1 a On1049_7: vazio, só marca as abelhas de cada colmeia (o mobCount).
func _onAbelha(_mob: Mob, _colmeia: String):
	pass
