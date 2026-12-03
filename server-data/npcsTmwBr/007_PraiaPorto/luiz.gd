class_name NPC_Luiz extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/luiz.conf"
# TMW-BR (eAthena), 007.gat,75,37 (Praia do Porto).
# Descrição:
#    Luiz, o barbeiro (função global "Barber").

func _onTalk():
	dialog('Luiz (Barbeiro): Você precisa se barbear?')
	#callfunc("Barber")
	dialog('Luiz (Barbeiro): Volte sempre!')
