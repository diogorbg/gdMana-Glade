extends NpcBase

## NPC da testePraiaPorto para testar o mobsQuest.tsv sem jogar as cadeias das
## quests: põe cada quest de caça no estado em que a morte conta, com o
## contador do começo ou faltando 1, e mostra os contadores e os Pontos de
## Monstro. Também zera os atributos (resetStatus), o que desativa as skills
## que os pediam. Ver docs/cenas-de-teste.md.

const TABELA := 'res://server-data/db/mobsQuest.tsv'
const NOME := 'Caçador de Testes'

func _onTalk():
	var linhas := TsvTable.rowsOf(TABELA)
	while true:
		dialog('%s: Pontos de Monstro: %d%s.' % [NOME, getQuest(Quest.mobPt),
			'' if getQuest(Quest.mpQuest) == 1 else ' (sem o registro do Igor, não somam)'])
		var opcoes: Array = []
		for linha in linhas:
			opcoes.append(op(_resumo(linha)))
		opcoes.append(opIf(getQuest(Quest.mpQuest) != 1, 'Registrar no Igor', _registrar))
		opcoes.append(op('Zerar os atributos', _zerarAtributos))
		opcoes.append(op('Sair'))
		var i := await menu(opcoes)
		if i == linhas.size() + 2: return
		if i < linhas.size(): await _ajustar(linhas[i])

## "praia 7: Verme 0/15 (007)", com * se a quest está num dos estados.
func _resumo(linha: Dictionary) -> String:
	var ativa := getQuest(Quest.get(linha.quest)) in _estados(linha)
	var mapa: String = linha.map if linha.map else 'todos os mapas'
	return '%s%s %s: %s %d/%s (%s)' % ['* ' if ativa else '', linha.quest, linha.state,
		Registry.getMob(linha.mob.to_int()).name, getQuest(Quest.get(linha.counter)), linha.count, mapa]

func _ajustar(linha: Dictionary):
	var quest: int = Quest.get(linha.quest)
	var counter: int = Quest.get(linha.counter)
	var estado: int = _estados(linha)[0]
	dialog('%s: %s está em %d, e %s em %d.' % [NOME, linha.quest, getQuest(quest), linha.counter, getQuest(counter)])
	var mortos := await menu([
		op('Começar: %s em %d, %s em 0' % [linha.quest, estado, linha.counter]),
		op('Quase no fim: %s em %d, falta 1' % [linha.quest, estado]),
		op('Sair da quest: %s em 0' % linha.quest),
		op('Voltar'),
	])
	match mortos:
		0, 1:
			setQuest(quest, estado)
			setQuest(counter, 0 if mortos == 0 else linha.count.to_int() - 1)
		2: setQuest(quest, 0)
		_: return

func _zerarAtributos():
	var desativadas := player.resetStatus()
	var nomes := desativadas.map(func(s: int) -> String: return getSkillName(s))
	dialog('%s: Atributos em 1, com %d pontos para gastar.%s' % [NOME, player.statusPoint,
		' Desativadas: %s.' % ', '.join(nomes) if nomes else ''])

func _registrar():
	setQuest(Quest.mpQuest, 1)

func _estados(linha: Dictionary) -> Array:
	return Array(linha.state.split(',', false)).map(func(s: String) -> int: return s.strip_edges().to_int())
