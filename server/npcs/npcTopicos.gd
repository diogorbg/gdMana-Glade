## NPC de testes do menu rotativo: 9 tópicos opOnce(), 5 visíveis por vez.
## Cada tópico lido some e o próximo entra; "Tchau." fica sempre por último e
## pergunta antes de sair (a função devolve false para o menu voltar).
class_name NPC_Topicos extends NpcBase

func _onTalk():
	dialog('Guia: Pergunte o que quiser.')
	var opcoes := []
	for i in 9:
		var resposta: Variant = _topico5 if i == 4 else ['Guia: Sobre o tópico %d.' % (i + 1)]
		opcoes.append(opOnce('Tópico %d' % (i + 1), resposta))
	opcoes.append(op('Tchau.', _tchau).exit())
	await menuLoop(opcoes, 5)
	dialog('Guia: Até mais!')

## O tópico 5 tem uma função no lugar das falas.
func _topico5():
	dialog('Guia: (o tópico 5 roda uma função)')

func _tchau() -> bool:
	dialog('Guia: Já vai?')
	return await select('Sim.', 'Não.') == 0
