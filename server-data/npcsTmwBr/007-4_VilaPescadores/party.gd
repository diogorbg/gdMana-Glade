class_name NPC_Tathin extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/party.conf"
# TMW-BR (eAthena), 007-4.gat,63,26 (Vila dos Pescadores), "Tathin".
# Descrição:
#    Gerente de Grupo (Party): vende a licença para participar (nível 10) e
#    depois a para criar um grupo (nível 15), pela habilidade 3.

const SKILL_GRUPO := 3 # id da habilidade dos grupos (party)
const PRECO_PARTICIPAR := 500 # original → 10GP
const PRECO_CRIAR := 5000 # original → 50GP

func _onTalk():
	dialog(
		'Tathin: Olá! Sou o gerente de Grupo(Party).',
		'Tathin: O que posso fazer por você?',
	)
	##fixme: o PlayerServer ainda não tem nível nem habilidades (BaseLevel, getskilllv)
	# Com a habilidade em 1, o jogador já pode participar de um grupo; em 2, criar.
	#if player.baseLevel >= 10 and player.getSkillLv(SKILL_GRUPO) == 0:
		#await _pedePartyParticipar()
		#return
	#if player.baseLevel >= 15 and player.getSkillLv(SKILL_GRUPO) == 1:
		#await _pedePartyCriar()
		#return

	# _Dispensa: no original, o jogador dizia "=( Nada, eu acho." sem escolher.
	# Aqui ele escolhe o tom, e o Tathin responde de acordo.
	var _help := '[b][color=#a1ffe0]/help[/color][/b]';
	await menu([
		op('Nada, obrigado! Tenha um bom dia.', ['Tathin: =) Igualmente! Se desejar ajuda, digite o comando: %s' % _help]),
		op('=( Nada, eu acho.', ['Tathin: =) Ok! Se desejar ajuda, digite o comando: %s' % _help]),
	])

func _pedePartyParticipar():
	if await select('Eu gostaria de obter uma licença de Grupo(Party).', 'Nada, eu acho.') != 0: return
	dialog('Tathin: A autorização para aderir a um Grupo(Party) custa %dGP.' % PRECO_PARTICIPAR)
	if await select('OK, Eu aceito!', 'Não, obrigado!') != 0: return
	if not hasItem(Item.gold, PRECO_PARTICIPAR):
		_semGrana()
		return
	delItem(Item.gold, PRECO_PARTICIPAR)
	#player.setSkill(SKILL_GRUPO, 1)
	dialog(
		'Tathin: =] Aqui está a sua autorização. Para participar você precisará ser convidado por um membro de um Grupo(Party) já existente.',
		'Tathin: =þ Lembre-se, os participantes dos Grupos(Party) não podem partilhar experiência, se tiverem diferença superior a 10 níveis.',
	)

func _pedePartyCriar():
	if await select('Eu gostaria de ter autorização para criar um Grupo(Party).', 'Nada, eu acho.') != 0: return
	dialog('Tathin: A autorização para criar um Grupo(Party) custa %dGP.' % PRECO_CRIAR)
	if await select('OK, Eu aceito!', 'Não, obrigado!') != 0: return
	if not hasItem(Item.gold, PRECO_CRIAR):
		_semGrana()
		return
	delItem(Item.gold, PRECO_CRIAR)
	#player.setSkill(SKILL_GRUPO, 2)
	var _new := '[b][color=#a1ffe0]/new NomeExclusivoDoGrupo[/color][/b]'
	var _create := '[b][color=#a1ffe0]/create NomeExclusivoDoGrupo[/color][/b]'
	dialog(
		'Tathin: =] Aqui está a sua autorização.',
		'Tathin: Você pode criar um Grupo com o comando %s ou %s, digitando-os na aba de Grupo(Party) da caixa de diálogo.' % [_new, _create],
		'Tathin: Os Grupos devem possuir nomes exclusivos, que não foram usados por nenhum outro Grupo(Party).',
	)

func _semGrana():
	dialog('Tathin: =[ Desculpe, você não tem grana suficiente.')
