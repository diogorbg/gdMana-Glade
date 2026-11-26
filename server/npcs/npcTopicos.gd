## NPC de testes do menu rotativo: 9 tópicos opOnce(), 5 visíveis por vez.
## Cada tópico lido some e o próximo entra; "Tchau." fica sempre por último.
class_name NPC_Topicos extends NpcBase

func _onTalk():
	dialog('Guia: Pergunte o que quiser.')
	# montado uma vez: cada Option lembra se já foi lida
	var opcoes := []
	for i in 9:
		opcoes.append(opOnce('Tópico %d' % (i + 1), ['Guia: Sobre o tópico %d.' % (i + 1)]))
	opcoes.append(op('Tchau.'))
	while true:
		match await menuArray(opcoes, 5):
			4: dialog('Guia: (o tópico 5 também pode ter um efeito no match)')
			9, -1: break
	dialog('Guia: Até mais!')
