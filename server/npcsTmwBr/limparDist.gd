class_name NPC_LimparDist extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/menir_alma.conf" ("#menir007", 007.gat,75,78)
# "res://server/npcsTmwBr/007-4_VilaPescadores/punicao_morte.conf" ("#punicaoMorte", 007-4.gat,102,20)
# TMW-BR (eAthena).
# Descrição:
#    Gatilho invisível ao lado do Menir da Alma e no ponto onde o jogador
#    renasce. Chama a função global "limparDist".

# descobrir o comportamento destas funções
##fixme: o gdMana ainda não tem gatilho de área (OnTouch): ninguém chama o _onTouch().
func _onTouch():
	#callfunc("limparDist")
	pass
