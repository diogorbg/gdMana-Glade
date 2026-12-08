class_name NPC_Oraculo extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/oraculo.conf"
# TMW-BR (eAthena), 007-4.gat,101,64 (Vila dos Pescadores), "Oráculo".
# Descrição:
#    Por 300 GP, o Oráculo dá dicas das quests disponíveis que o jogador
#    ainda não terminou. Se não tiver nenhuma, devolve o dinheiro.
#
# Cada NPC escreve a própria dica (func _dica() -> String, ver NpcBase): o
# Oráculo só as recolhe dos NPCs dos mapas carregados.
#
# Previsões do original para NPCs ainda não portados (vão para a _dica deles):
#  - fazendeiro: 'Você vai encontrar um fazendeiro que está com problemas de praga nas plantações. Cedo ou tarde você topará trabalhar para ele. Pois ele tem uma ferramenta que lhe será bem útil.'
#  - bêbado de Bhramir: 'Na feira de Bhramir, você vai encontrar um bêbado que tem um gosto estranho por comida. Ele vai querer negociar os petiscos favoritos com você. E, a meu ver, irá lhe pagar razoavelmente bem!'
#  - skill 1 (caretas): 'Você encontrará uma mulher na vila dos pescadores que gosta de fazer caretas. Ela te ensinará a fazer caretas.'
#  - skill 2 (comércio): 'Você encontrará um comerciante na vila dos pescadores que te ensinará como você pode comercializar com outros cidadãos.'

const CUSTO := 300

func _onTalk():
	if not hasItem(Item.gold, CUSTO):
		_semGrana()
		return

	dialog(
		'Oráculo: =) Você deseja que eu diga o seu futuro?',
		'Oráculo: =) Vai lhe custar apenas %dgp.' % CUSTO,
	)
	if await select('Sim! Eu quero!', 'Não! Obrigado!') != 0:
		#emotion(7)
		dialog('Oráculo: =D Sei que, cedo ou tarde, você irá procurar minha consultoria mística.')
		return

	# _pagar
	if not hasItem(Item.gold, CUSTO):
		_semGrana()
		return
	delItem(Item.gold, CUSTO)
	var previsoes := await _previsoes()
	while true:
		# _adivinhar
		#emotion(3)
		dialog('Oráculo: =D Bom! Aqui vou eu...')
		for p in previsoes:
			#emotion(7)
			dialog('Oráculo: ' + p)
		# _fim
		#emotion(1)
		dialog('Oráculo: Xþ Huuuuuuuuuuum!')
		#emotion(2)
		narrator('Pufff!')
		#emotion(8)
		dialog('Oráculo: =S Me perdoe! Não tenho mais nenhuma previsão.')
		if previsoes.is_empty():
			#emotion(4)
			addItem(Item.gold, CUSTO)
			dialog('Oráculo: =( Aqui está sua grana de volta!')
			return
		dialog('Oráculo: =) Deseja que eu repita o que eu falei? Não cobro nada para repetir.')
		if await select('Sim! Por favor!', 'Não! Obrigado!') != 0: break
	#emotion(10)
	dialog('Oráculo: =D Ok! Espero ter ajudado.')

## A _dica() de cada NPC ligado dos mapas carregados, na cópia do jogador; só
## as que não estão vazias. NPC desligado não está disponível ao jogador.
func _previsoes() -> PackedStringArray:
	var out := PackedStringArray()
	for node in map.get_parent().get_children():
		var m := node as Map
		if not m: continue
		for npcId in m.npcs:
			var npc := m.npcs[npcId]
			if not npc.has_method(&'_dica') or not m.isNpcEnabled(npcId): continue
			var dica: String = await player.copyOf(npc).runEvent(player, &'_dica', [])
			if dica: out.append(dica)
	return out

func _semGrana():
	#emotion(9)
	dialog('Oráculo: =P Já sei que você não tem grana suficiente em seus bolsos para pagar por minha consultoria mística.')
