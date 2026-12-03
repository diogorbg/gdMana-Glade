class_name NPC_Fred extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/fred.conf"
# TMW-BR (eAthena), 007.gat,59,36 (Praia do Porto), "Fred (Guia)".
# Descrição:
#    Fred, o guia: explica combate, atributos, monstros, itens etc. Quem já
#    viu as regras e chegou ao nível 10 ganha um Chapéu de Graduação.
#
# Diferente do original, as explicações são páginas (server-data/pages/guia*.md),
# reescritas pelo que o servidor faz de verdade. Ficou de fora o que ainda não
# existe aqui; ao fazer, ponha na página:
#   - Comandos (/who, /whisper...): o chat;
#   - Estilos (cortar o cabelo): a função global "Barber";
#   - a força aumentar o peso que se carrega: o peso;
#   - os monstros colaborativos, que ajudam a espécie: o bit 8 do mode.

const ATRIBUTOS: Dictionary[Param, String] = {
	Param.STR: 'Força', Param.AGI: 'Agilidade', Param.VIT: 'Vitalidade',
	Param.INT: 'Inteligência', Param.DEX: 'Destreza', Param.LUK: 'Sorte',
}

func _onTalk():
	if getQuestBit(Quest.tutVar, 0) and not getQuestBit(Quest.tutVar, 1) and player.baseLevel >= 10:
		_graduacao()
		return

	dialog('Fred o Guia: Sobre o quê você gostaria de obter mais informações?')
	await menuLoop([
		op('Combate', _pagina.bind('guiaCombate')),
		op('Atributos', _pagina.bind('guiaAtributos')),
		op('Monstros', _pagina.bind('guiaMonstros')),
		op('Itens', _pagina.bind('guiaItens')),
		op('Teclas', _pagina.bind('guiaTeclas')),
		op('Pessoas e quests', _pagina.bind('guiaPessoas')),
		op('Mágica', [
			"Fred o Guia: Há muitos anos existia a chamada 'Esfera de Mana'. Ela ficava no continente, mas faz muito tempo que ela desapareceu!",
			'Fred o Guia: Enquanto a Esfera de Mana não for encontrada não será possível conseguir poderes mágicos neste mundo. A não ser que você já tenha nascido com tais poderes.',
		]),
		op('Leis', ['Fred o Guia: O Jaime pode ajudá-lo com elas.']),
		op('Eu já sei tudo!', ['Fred o Guia: Tenha um bom jogo!']).exit(),
	])

## Todas recebem as mesmas vars, porque os links levam de uma página a outra.
func _pagina(id: String):
	await page(id, {
		'acerto': player.hit,
		'esquiva': player.flee,
		'atributos': _atributos(),
		'numeros': _numeros(),
		'monstros': _monstros(),
	})

func _atributos() -> MarkdownText:
	var linhas := []
	for param in ATRIBUTOS:
		linhas.append([ATRIBUTOS[param], player.readParam(param), player.statusUpCost(param)])
	return mdTable(['Atributo', 'Você', 'Pontos para subir 1'], linhas)

## O status calculado (PlayerStatus), nas unidades que o jogador entende.
func _numeros() -> MarkdownText:
	var flecha := player.arrowAtk if player.weaponType == Battle.BOW else 0
	@warning_ignore("integer_division")
	var defVit := player.def2 * 8 / 10 # como no Battle._defense
	return mdTable(['', 'Você', 'Vem de'], [
		['Ataque', '%d + %d' % [player.baseAtk, player.watk + flecha], 'Atributos + equipamento'],
		['Um golpe a cada', '%s s' % _decimal(player.adelay / 1000.0), 'Arma, agilidade e destreza'],
		['Acerto', player.hit, 'Nível e destreza'],
		# o golpe tira a sorte do critical (Battle.playerAttack)
		['Crítico', '%s%%' % _decimal((player.critical - player.luck) / 10.0), 'Sorte e destreza'],
		['Esquiva', player.flee, 'Nível e agilidade'],
		['Esquiva perfeita', '%s%%' % _decimal(player.flee2 / 10.0), 'Sorte'],
		['Dano a menos', '%d%% e %d' % [player.def, defVit], 'Roupas e vitalidade'],
		['Vida', '%d (+%d)' % [player.maxHp, player.nhealHp], 'Nível e vitalidade'],
		['Mana', '%d (+%d)' % [player.maxSp, player.nhealSp], 'Nível e inteligência'],
	])

## Os monstros deste mapa, do mais fraco ao mais forte.
func _monstros() -> MarkdownText:
	var especies: Array[MobRes] = []
	for mob: Mob in map.mobs.values():
		if mob.status.res not in especies: especies.append(mob.status.res)
	especies.sort_custom(func(a: MobRes, b: MobRes) -> bool:
		return a.level < b.level if a.level != b.level else a.hp < b.hp)
	var linhas := []
	for m in especies:
		# o hitRate do Battle.playerAttack, a 1 tile e sem as mutações
		var acerto := clampi(80 + player.hit - (m.level + m.agility) - 2, 5, 100)
		linhas.append([m.name, m.level, m.hp, acerto, _jeito(m)])
	return mdTable(['Monstro', 'Nível', 'Vida', 'Acerto', 'Jeito'], linhas)

func _jeito(m: MobRes) -> String:
	if m.mode & MobRes.Mode.PLANT: return 'Planta'
	if m.mode & MobRes.Mode.AGGRESSIVE: return 'Agressivo'
	return 'Calmo' if m.mode & MobRes.Mode.CAN_MOVE else 'Parado'

func _decimal(valor: float) -> String: return String.num(valor, 1).replace('.', ',')

## S_Grad: o presente de quem já viu as regras e chegou ao nível 10.
func _graduacao():
	##fixme: o gdMana ainda não tem limite de inventário (@inventorylist_count)
	#if inventarioCheio:
		##mes "\"I wanted to give you something, but you don't have room for it.\"";
		#dialog('Fred o Guia: Eu queria lhe dar uma coisa, mas você não tem espaço para ela.')
		#return
	#mes "\"Hey, you've been doing good, let me give you this.\"";
	dialog('Fred o Guia: Hey, você está indo muito bem, deixe-me lhe dar isto.')
	addItem(Item.chapeuGraduacao)
	setQuestBit(Quest.tutVar, 1)
