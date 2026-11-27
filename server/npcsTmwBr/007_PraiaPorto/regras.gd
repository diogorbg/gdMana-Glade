class_name NPC_Regras extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/jaime.conf"
# TMW-BR (eAthena), 007.gat,63,31 (Praia do Porto), "#regras" (invisível, área 1x1).
# Descrição:
#    NPC invisível que mostra as regras do jogo quando o jogador entra pela
#    primeira vez.

# descobrir o comportamento destas funções
##fixme: o gdMana ainda não tem gatilho de área (OnTouch): ninguém chama o _onTouch().
func _onTouch():
	# O original era "TUT_var & 1 == 1": o bit 0 é marcado pelo GameRules.
	if getQuestBit(Quest.tutVar, 0): return
	#callfunc("GameRules")
	narrator('Fred, o Guia, pode te ajudar com dicas do jogo')
