class_name NPC_Gaspar extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/gaspar.conf"
# TMW-BR (eAthena), 007.gat,175,93 (Praia do Porto).
# Autor:
#    Lunovox (31/12/2010)
# Descrição:
#    Avisa ao jogador que existe uma cidade a leste da vila dos pescadores.

func _onTalk():
	dialog('Gaspar: Eu gostaria de ir até a Capital que fica a nordeste daqui. Mas eu não tenho coragem de enfrentar as cobras venenosas que tem nesta caverna acima.')
