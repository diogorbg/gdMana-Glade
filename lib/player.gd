class_name PlayerServer extends Node2D

## Fim de uma conversa, normal ou cancelada.
signal conversaTerminou(npc: NpcRes, cancelada: bool)
## Quest alterada por setQuest/delQuest (null = não existia / apagada).
signal questMudou(nome: String, antes: Variant, depois: Variant)

@export var playerName: String
@export var hp: int = 100
@export var maxHp: int = 100

var flag_data: Array = []
## Valor de cada quest, pelo nome do enum Const.Quest.
var quest_data: Dictionary[String, int] = {}

var items_data: Dictionary[Const.Item, int] = {
	Const.Item.gold: 500,
	Const.Item.slimeSoap: 3,
}

## Por onde passam as conversas deste jogador (console, simulador, UI, rede).
var canal: CanalDialogo = CanalConsole.new()
## NPC (recurso do mapa) com quem está conversando. null = livre.
var npcAtual: NpcRes
## A cópia de cada NPC deste jogador, pelo recurso original. É o jogador (um
## Node) quem guarda as cópias: quando ele sai da árvore (desconexão, fim da
## tela dividida), as cópias são liberadas junto. Dura entre conversas (as
## variáveis comuns do script, como as .@vars do eAthena).
var copias: Dictionary[NpcRes, NpcRes] = {}

func _ready() -> void:
	if not playerName: playerName = name

## Conversa com um NPC do mapa e espera ela terminar.
## Devolve false se a conversa nem começou (já conversando, NPC inexistente).
func talkNpc(npcName: String) -> bool:
	return await _conversar(npcName, false)

func useItem(itemName: String) -> bool:
	return await _conversar(itemName, true)

## Roda uma conversa com um jogador simulado, que responde sozinho a partir
## de `escolhas` (índices das opções mostradas, em ordem), e espera ela
## terminar. Devolve o canal, com `caminho`, `ok` e `erro`.
##   var sim := await p1.simular('npcNarrator', [0, 2, 1])
func simular(npcName: String, escolhas: Array = [], usar := false, atraso := 0.0) -> CanalSimulado:
	var sim := CanalSimulado.new(escolhas)
	sim.atraso = atraso
	if npcAtual: # trocar o canal no meio de uma conversa a quebraria
		sim.terminar(false)
		return sim
	var anterior := canal
	canal = sim
	questMudou.connect(sim.anotarQuest)
	sim.falhou.connect(cancelarConversa)
	var comecou := await _conversar(npcName, usar)
	questMudou.disconnect(sim.anotarQuest)
	canal = anterior
	sim.terminar(comecou)
	return sim

## Encerra a conversa atual sem rodar o resto do script do NPC
## (desconexão, saída do mapa, AFK...).
## Descarta a cópia do NPC deste jogador: ao liberar um objeto, a Godot
## cancela os awaits pendentes dele sem retomá-los. As variáveis dessa cópia
## se perdem, e a próxima conversa começa com uma cópia nova (_onStart de novo).
func cancelarConversa() -> void:
	if not npcAtual: return
	var _npc := npcAtual
	var idCopia := _idDaCopia(_npc)
	copias.erase(_npc) # libera a cópia: a Godot cancela os awaits dela
	canal.cancelar() # depois de liberar: o resto do script do NPC não roda
	if is_instance_id_valid(idCopia):
		# algo (ex.: um lambda guardado) segura a cópia: o script dela acorda,
		# mas fica preso em _pararSeCancelada() sem rodar mais nada
		push_warning("%s: a cópia de '%s' ainda está referenciada e não foi liberada." % [name, _npc.name])
	terminarConversa(_npc, true)

func _conversar(npcName: String, usar: bool) -> bool:
	var _npc := (get_parent() as Map).getNpc(npcName)
	if not _npc:
		var onde := NpcRes.ondeNoScript()
		push_error("%s: NPC '%s' não existe no mapa.%s" % [name, npcName, '\n    em ' + onde if onde else ''])
		return false
	if npcAtual:
		debugVar("%s já está conversando com '%s': '%s' ignorado." % [playerName, npcAtual.name, _npc.name])
		return false
	npcAtual = _npc
	canal.reiniciar()
	canal.abrir()
	_iniciar(_npc, usar)
	if npcAtual == _npc:
		await conversaTerminou
	return true

## Funções separadas e sem await: assim nenhuma corrotina do jogador segura a
## cópia do NPC, e cancelarConversa consegue liberá-la.
func _iniciar(_npc: NpcRes, usar: bool) -> void:
	@warning_ignore("missing_await") # termina chamando terminarConversa()
	copiaDe(_npc).conversar(self, usar)

## A cópia deste jogador para o NPC original `_npc` (criada na primeira vez).
func copiaDe(_npc: NpcRes) -> NpcRes:
	if _npc not in copias: copias[_npc] = _npc.criarCopia()
	return copias[_npc]

## Esquece as cópias de todos os NPCs (ex.: ao trocar de mapa). Encerra antes
## a conversa atual, se houver. A próxima conversa roda _onStart de novo.
func esquecerCopias() -> void:
	cancelarConversa()
	copias.clear()

func _idDaCopia(_npc: NpcRes) -> int:
	return copias[_npc].get_instance_id() if _npc in copias else 0

## Chamado pela cópia do NPC quando a conversa acaba (ou por cancelarConversa).
func terminarConversa(_npc: NpcRes, cancelada := false) -> void:
	if npcAtual != _npc: return
	npcAtual = null
	canal.fechar()
	conversaTerminou.emit(_npc, cancelada)

func debugVar(s: Variant) -> void: print_rich('[color=#a1ffe0]%s[/color]' % s)

## Listagens de depuração (como db.listItems e map.listNpcs).
func listCopias() -> void:
	for _npc in copias:
		print("| %s: '%s'" % [name, _npc.name])

func listQuests() -> void:
	print('=== Quests de %s ===' % playerName)
	if quest_data.is_empty(): print('(nenhuma)')
	for qName in quest_data:
		print_rich('[color=#a1ffe0]%s[/color]: %d' % [qName, quest_data[qName]])

func listItems() -> void:
	print('=== Itens de %s ===' % playerName)
	if items_data.is_empty(): print('(nenhum)')
	for id in items_data:
		var item := DataBase.ItemData.get(id) as ItemRes
		print_rich('[color=#a1ffe0][%d.%s][/color] x%d: %s' % [id, Const.Item.find_key(id),
			items_data[id], tr(item.name) if item else '?'])

func hasQuest(quest: Const.Quest) -> bool:
	var qName: String = Const.Quest.find_key(quest)
	var bSet := qName in quest_data
	if bSet: debugVar('%s is set' % qName)
	else: debugVar('%s ... ?' % qName)
	return bSet

func getQuest(quest: Const.Quest, def := 0) -> int:
	var qName: String = Const.Quest.find_key(quest)
	if qName in quest_data:
		debugVar('%s -> %s' % [qName, quest_data[qName]])
		return quest_data[qName]
	debugVar('%s -> def %s' % [qName, def])
	return def

func setQuest(quest: Const.Quest, value: int) -> int:
	var qName: String = Const.Quest.find_key(quest)
	var antes: Variant = quest_data.get(qName)
	quest_data[qName] = value
	debugVar('set %s: %s' % [qName, value])
	questMudou.emit(qName, antes, value)
	return value

func delQuest(quest: Const.Quest) -> void:
	var qName: String = Const.Quest.find_key(quest)
	var antes: Variant = quest_data.get(qName)
	if quest_data.erase(qName):
		debugVar('%s deleted' % qName)
		questMudou.emit(qName, antes, null)
	else:
		debugVar('del %s ... ?' % qName)
