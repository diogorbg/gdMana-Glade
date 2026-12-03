class_name NPC_Mobs007 extends MobsTmwBr

# "res://server-data/npcsTmwBr/007_PraiaPorto/_mobs.txt"
# TMW-BR (eAthena), 007.gat (Praia do Porto), "Mob007" (gerado pelo TMW Converter).
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (abelhas: 16/11/2010)
# Descrição:
#    Os eventos de morte dos monstros do 007 (o MobSpawnNode.event de cada
#    spawn): os Pontos de Monstro, as contagens das quests de caça, o bilhete
#    do Verme guloso e as abelhas das 7 colmeias.

## On1008, On1011, On1014, On1019 e On1020: só os pontos.
func _onMonstro(mob: Mob):
	mobPoints(mob)

## On1002
func _onVerme(mob: Mob):
	mobPoints(mob)
	_contarVerme()

## On1002_guloso
func _onVermeGuloso(mob: Mob):
	mobPoints(mob)
	bilheteVermeGuloso()
	_contarVerme()

## On1003
func _onEscorpiao(mob: Mob):
	mobPoints(mob)
	if getQuest(Quest.praia) == 12: mobContagem(30, Quest.contaMobs, 'QUEST_contamobs')
	if getQuest(Quest.pocaoQueimadura) == 2: mobContagem(20, Quest.mobsQueimaduraEscorpiao, 'MOBS_queimaduraEscorpiao')

## On1013 (Cogumelo Maligno)
func _onCogumeloMaligno(mob: Mob):
	mobPoints(mob)
	if getQuest(Quest.cogumelo) == 2: mobContagem(40, Quest.mobsCogumelo, 'MOBS_cogumelo')

## On1018 (Trasgo Rosa)
func _onTrasgo(mob: Mob):
	mobPoints(mob)
	if getQuest(Quest.trasgo) == 8: mobContagem(35, Quest.mobsTrasgo, 'MOBS_trasgo')

## On1337_1 a On1337_7: cada colmeia tem as suas abelhas (o On1049_N), que o
## nome do spawn separa.
func _onColmeia(mob: Mob):
	mobPoints(mob)
	var cell := mob.spawn.cell()
	sumonaAbelhas(cell.x, cell.y, _onAbelha.bind(String(mob.spawn.name)))

## On1049_1 a On1049_7
func _onAbelha(mob: Mob, _colmeia: String):
	mobPoints(mob)
	var ursinho := getQuest(Quest.ursinho)
	if ursinho == 1 or ursinho == 2: mobContagem(1125, Quest.ursinhoAbelhas, 'QUEST_ursinhoAbelhas')

## _MOBS_verme
func _contarVerme():
	if getQuest(Quest.praia) == 7: mobContagem(15, Quest.contaMobs, 'QUEST_contamobs')
