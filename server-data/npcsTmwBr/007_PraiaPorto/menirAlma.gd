class_name NPC_MenirAlma extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/menir_alma.conf"
# TMW-BR (eAthena), 007.gat,75,77 (Praia do Porto), "Menir da Alma".
# Descrição:
#    Menir da Alma: salva o ponto de retorno do jogador (função global
#    "SoulMenhir"). O gatilho "#menir007" ao lado é o NPC_LimparDist.

## Ponto de retorno que este menir salva (o @map$, @x e @y do original).
@export var saveMap := '007'
@export var saveX := 75
@export var saveY := 78

func _onTalk():
	#callfunc("SoulMenhir") # usa saveMap, saveX e saveY
	pass
