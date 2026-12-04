class_name NPC_Jaime extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/jaime.conf"
# TMW-BR (eAthena), 007.gat,61,37 (Praia do Porto), "Jaime (Regras do jogo)".
# Descrição:
#    Mostra as regras do jogo (função global "GameRules"). O gatilho que
#    mostra as regras na primeira entrada é o NPC_Regras (regras.gd).
#
# Diferente do original, as regras são uma página (server-data/pages/regras.*.md),
# no idioma do jogador, sem o menu de idiomas. Ficaram de fora o endereço do
# fórum e o comando @wgm (falar com os GMs).

func _onTalk():
	await page('regras')
	setQuestBit(Quest.tutVar, 0) # o Fred confere, para dar o chapéu
