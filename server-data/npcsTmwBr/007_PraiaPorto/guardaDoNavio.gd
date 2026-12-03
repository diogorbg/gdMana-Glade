class_name NPC_GuardaDoNavio extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/guardadonavio.conf"
# TMW-BR (eAthena), 007.gat,20,99 (Praia do Porto), "Guarda do Navio#1".
# Descrição:
#    Guarda do navio, que reclama da praga de vermes da vila dos pescadores.

func _onTalk():
	dialog('Guarda do Navio: A vila dos pescadores está passado por dificuldade por causa da praga de vermes. Eu não gosto muito desta vila por isso.')

# OnCommandTalk: um GM faz o guarda falar ($@talk$).
#func _onCommandTalk():
	#npctalk($@talk$)
