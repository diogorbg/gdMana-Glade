@abstract class_name MobsTmwBr extends NpcBase

# "res://server-data/npcsTmwBr/mob_points.conf", "mob_contagem.conf" e "mob_funcoes.conf"
# TMW-BR (eAthena), as funções globais dos scripts de monstros.
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/
# Descrição:
#    A base dos _mobs.txt de cada mapa (NPC_Mobs007): os Pontos de Monstro
#    (MobPoints), a contagem das quests de caça (mobContagem), o bilhete do
#    Verme guloso e as abelhas da colmeia.

## Os Pontos de Monstro de cada classe (o MobPoints). As de fora valem 0.
const PONTOS := {
	1002: 1, # Maggot
	1003: 2, # Scorpion
	1004: 20, # Red Scorpion
	1005: 10, # Green Slime
	1006: 30, # Giant Maggot
	1007: 15, # Yellow Slime
	1008: 25, # Red Slime
	1009: 45, # Black Scorpion
	1010: 50, # Snake
	1011: 4, # Fire Goblin
	1012: 55, # Spider
	1013: 23, # Evil Mushroom
	1014: 35, # Flower
	1015: 40, # Santa Slime
	1016: 15, # Rudolph Slime
	1017: 2, # Bat
	1018: 16, # Pinkie
	1019: 17, # Shroom
	1020: 14, # Fluffy
	1021: 25, # Cave Snake
	1022: 100, # Jack-O
	1023: 80, # Fire Skull
	1024: 80, # Poison Skull
	1025: 20, # Stumpy
	1026: 70, # Mountain Snake
	1027: 15, # Easter Fluffy
	1028: 40, # Mouboo
	1033: 20, # Sea Slime
	1037: 2, # Squirrel
	1038: 2, # Squirrel
	1302: 45, # Esqueleto
	1303: 55, # Esqueleto Adaga
	1304: 70, # Esqueleto Arqueiro
	1305: 80, # Esqueleto Pirata
	1306: 80, # Fada Furiosa
	1307: 80, # Fada Traidora
	1308: 180, # Dragão Verde
	1309: 80, # Fada Guardiã
	1310: 60, # Aranha Rainha
	1312: 16, # Trasgo Roxo
	1313: 100, # Morte
	1314: 30, # Cabeça de Abóbora
	1315: 50, # Cabeção de Abóbora
	1316: 30, # Cabeça de Abóbora
	1317: 40, # Mouboo Rena
	1318: 30, # Limo de Gelo
	1319: 15, # Limo de Neve
}

## MobPoints: os pontos do monstro, para quem se registrou com o Igor.
func mobPoints(mob: Mob) -> void:
	var pontos: int = PONTOS.get(mob.spawn.mobClass, 0)
	if pontos and getQuest(Quest.mpQuest) == 1:
		setQuest(Quest.mobPt, getQuest(Quest.mobPt) + pontos)

## mobContagem: soma um monstro à [param quest], até [param maximo], e avisa o
## jogador no primeiro, a cada 10 e no último. [param flag] é a @var do aviso
## (em player.temp): 1 = já disse quantos faltam, 2 = já disse que acabou.
func mobContagem(maximo: int, quest: Quest, flag: String) -> void:
	var mobs := getQuest(quest)
	var avisou: int = player.temp.get(flag, 0)
	if mobs < maximo: mobs += 1
	if mobs == maximo and avisou != 2:
		player.message(any('Aeee... Já matei todos!', 'Ufa... Ainda bem que acabou!'))
		avisou = 2
	elif mobs % 10 == 0 and avisou != 2:
		player.message('Já matei %d destes monstros.' % mobs)
	elif avisou == 0:
		player.message('Preciso matar mais %d destes monstros.' % (maximo - mobs))
		avisou = 1
	setQuest(quest, mobs)
	player.temp[flag] = avisou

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
