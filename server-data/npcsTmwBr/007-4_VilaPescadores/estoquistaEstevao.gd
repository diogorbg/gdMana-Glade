class_name NPC_EstoquistaEstevao extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/banco.conf"
# TMW-BR (eAthena), 007-4.gat,57,57 (Vila dos Pescadores), "Estoquista Estevão".
# Descrição:
#    Armazém (função global "Storager"), por 500 GP.

const CUSTO := 500

func _onTalk():
	#set @npcName$, "Estoquista Estevão"
	#callfunc("Storager") # cobra CUSTO
	pass
