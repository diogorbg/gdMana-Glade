class_name PlayerServer extends Node2D

## Fim de uma conversa, normal ou cancelada.
signal conversaTerminou(npc: NpcRes, cancelada: bool)
## Quest alterada por setQuest/delQuest (null = não existia / apagada).
signal questMudou(nome: String, antes: Variant, depois: Variant)
## Item alterado por addItem/delItem/delAllItem/changeItems (0 = não tinha / acabou).
signal itemMudou(item: Const.Item, antes: int, depois: int)

@export var playerName: String
@export var hp: int = 100
@export var maxHp: int = 100

## Valor de cada quest, pelo nome do enum Const.Quest.
var quest_data: Dictionary[String, int] = {}

## Inventário: quantidade de cada item (só itens com quantidade > 0).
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

## Usa um item do inventário: roda o _onUse do script de uso (o NpcMap
## indicado em ItemRes.uso, como o doevent "Croconut::OnUse" do item_db) e
## espera terminar. Devolve false se não começou (o jogador não tem o item,
## item sem script de uso, já conversando).
func useItem(item: Const.Item) -> bool:
	var npcName := _usoDoItem(item)
	if not npcName: return false
	return await _conversar(npcName, true)

## Roda uma conversa com um jogador simulado, que responde sozinho a partir
## de `escolhas` (índices das opções mostradas, em ordem), e espera ela
## terminar. Devolve o canal, com `caminho`, `ok` e `erro`.
##   var sim := await p1.simular('npcNarrator', [0, 2, 1])
func simular(npcName: String, escolhas: Array = [], atraso := 0.0) -> CanalSimulado:
	return await _simular(npcName, false, escolhas, atraso)

## Como simular(), mas usando um item (useItem).
##   var sim := await p1.simularItem(Item.croconut, [0, 1])
func simularItem(item: Const.Item, escolhas: Array = [], atraso := 0.0) -> CanalSimulado:
	return await _simular(_usoDoItem(item), true, escolhas, atraso)

func _simular(npcName: String, usar: bool, escolhas: Array, atraso: float) -> CanalSimulado:
	var sim := CanalSimulado.new(escolhas)
	sim.atraso = atraso
	# sem NPC (item sem uso ou que o jogador não tem) ou trocar o canal no meio
	# de uma conversa, que a quebraria
	if not npcName or npcAtual:
		sim.terminar(false)
		return sim
	var anterior := canal
	canal = sim
	questMudou.connect(sim.anotarQuest)
	itemMudou.connect(sim.anotarItem)
	sim.falhou.connect(cancelarConversa)
	var comecou := await _conversar(npcName, usar)
	questMudou.disconnect(sim.anotarQuest)
	itemMudou.disconnect(sim.anotarItem)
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
		_erro("NPC '%s' não existe no mapa." % npcName)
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

## push_error com o arquivo e a linha do script do NPC que chamou.
func _erro(msg: String) -> void:
	var onde := NpcRes.ondeNoScript()
	push_error('%s: %s%s' % [name, msg, '\n    em ' + onde if onde else ''])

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

# --- Quests ---------------------------------------------------------------

func hasQuest(quest: Const.Quest) -> bool:
	var qName := _questNome(quest, 'hasQuest')
	if not qName: return false
	var bSet := qName in quest_data
	if bSet: debugVar('%s is set' % qName)
	else: debugVar('%s ... ?' % qName)
	return bSet

func getQuest(quest: Const.Quest, def := 0) -> int:
	var qName := _questNome(quest, 'getQuest')
	if not qName: return def
	if qName in quest_data:
		debugVar('%s -> %s' % [qName, quest_data[qName]])
		return quest_data[qName]
	debugVar('%s -> def %s' % [qName, def])
	return def

func setQuest(quest: Const.Quest, value: int) -> int:
	var qName := _questNome(quest, 'setQuest')
	if not qName: return value
	var antes: Variant = quest_data.get(qName)
	quest_data[qName] = value
	debugVar('set %s: %s' % [qName, value])
	questMudou.emit(qName, antes, value)
	return value

## O `bit` (0 a 63) do valor da quest está ligado? Quest inexistente = 0.
## Serve para guardar vários sim/não numa quest só (as flags):
##   if not getQuestBit(Quest.x, 3): ...
func getQuestBit(quest: Const.Quest, bit: int) -> bool:
	var qName := _questNome(quest, 'getQuestBit')
	if not qName or not _bitValido(bit, 'getQuestBit'): return false
	var ligado := ((int(quest_data.get(qName, 0)) >> bit) & 1) == 1
	debugVar('%s bit %d -> %s' % [qName, bit, ligado])
	return ligado

## Liga (ou desliga) o `bit` (0 a 63) do valor da quest, sem mexer nos outros.
## Cria a quest se não existe. Devolve o valor novo da quest.
func setQuestBit(quest: Const.Quest, bit: int, ligado := true) -> int:
	var qName := _questNome(quest, 'setQuestBit')
	if not qName or not _bitValido(bit, 'setQuestBit'): return 0
	var antes: int = quest_data.get(qName, 0)
	var depois := antes | (1 << bit) if ligado else antes & ~(1 << bit)
	if depois == antes and qName in quest_data:
		debugVar('%s bit %d: %s (já estava)' % [qName, bit, ligado])
		return antes
	return setQuest(quest, depois)

func delQuest(quest: Const.Quest) -> void:
	var qName := _questNome(quest, 'delQuest')
	if not qName: return
	var antes: Variant = quest_data.get(qName)
	if quest_data.erase(qName):
		debugVar('%s deleted' % qName)
		questMudou.emit(qName, antes, null)
	else:
		debugVar('del %s ... ?' % qName)

## Nome da quest no enum ('' e erro se não existe).
func _questNome(quest: Variant, funcao: String) -> String:
	var qName: Variant = Const.Quest.find_key(quest) if quest is int else null
	if qName == null:
		_erro('%s: quest %s não existe em Const.Quest.' % [funcao, quest])
		return ''
	return qName

func _bitValido(bit: int, funcao: String) -> bool:
	if bit >= 0 and bit <= 63: return true
	_erro('%s: bit %d fora de 0 a 63.' % [funcao, bit])
	return false

# --- Inventário (trazido de lib/npc.txt) ----------------------------------

## Quantos `item` o jogador tem (countitem do eAthena).
func countItem(item: Const.Item) -> int:
	if not _itemValido(item, 'countItem'): return 0
	var qtd: int = items_data.get(item, 0)
	debugVar('%s -> %d' % [_itemKey(item), qtd])
	return qtd

## Dá `qtd` (> 0) de `item` ao jogador (getitem do eAthena).
func addItem(item: Const.Item, qtd := 1) -> bool:
	if not _itemValido(item, 'addItem'): return false
	if qtd <= 0:
		_erro('addItem: a quantidade deve ser positiva (%s += %d).' % [_itemKey(item), qtd])
		return false
	_mudarItem(item, qtd)
	return true

## Tira `qtd` (> 0) de `item` do jogador (delitem do eAthena). Se ele não tem
## o bastante, não tira nada e devolve false: confira antes com countItem.
func delItem(item: Const.Item, qtd := 1) -> bool:
	if not _itemValido(item, 'delItem'): return false
	if qtd <= 0:
		_erro('delItem: a quantidade deve ser positiva (%s -= %d).' % [_itemKey(item), qtd])
		return false
	var tem: int = items_data.get(item, 0)
	if tem < qtd:
		_erro('delItem: itens insuficientes (%s: tem %d, -= %d).' % [_itemKey(item), tem, qtd])
		return false
	_mudarItem(item, -qtd)
	return true

## Tira todos os `item` do jogador. Devolve quantos foram tirados.
func delAllItem(item: Const.Item) -> int:
	if not _itemValido(item, 'delAllItem'): return 0
	var tem: int = items_data.get(item, 0)
	if tem > 0: _mudarItem(item, -tem)
	else: debugVar('%s -> 0' % _itemKey(item))
	return tem

## Confere se o jogador tem os itens das remoções de `changes`
## ({Const.Item.x: quantidade}, negativa = tirar). Não muda nada.
## Formato inválido (item inexistente, quantidade não inteira) é erro.
func checkItems(changes: Dictionary) -> bool:
	for item in changes:
		if not _itemValido(item, 'checkItems'): return false
		if changes[item] is not int:
			_erro('checkItems: quantidade %s de %s não é inteira.' % [changes[item], _itemKey(item)])
			return false
	var ok := true
	for item in changes:
		var qtd: int = changes[item]
		if qtd >= 0: continue
		var tem: int = items_data.get(item, 0)
		debugVar('%s -= %d ... %s' % [_itemKey(item), -qtd, 'ok' if tem >= -qtd else 'falha (tem %d)' % tem])
		if tem < -qtd: ok = false
	return ok

## Troca atômica: aplica todas as mudanças de `changes`
## ({Const.Item.x: quantidade}, negativa = tirar, positiva = dar) ou nenhuma.
##   changeItems({Item.gold: -50, Item.croconut: 1})
func changeItems(changes: Dictionary) -> bool:
	if not checkItems(changes): return false
	# a conferência garante que as remoções cabem (limite de itens: não conferido)
	for item in changes:
		if changes[item] != 0: _mudarItem(item, changes[item])
	return true

func _mudarItem(item: Const.Item, delta: int) -> void:
	var antes: int = items_data.get(item, 0)
	var depois := antes + delta
	if depois > 0: items_data[item] = depois
	else: items_data.erase(item)
	debugVar('%s %s= %d -> %d' % [_itemKey(item), '+' if delta > 0 else '-', absi(delta), depois])
	itemMudou.emit(item, antes, depois)

## Nome do NpcMap que roda o uso de `item` ('' se não dá para usar).
## Não ter o item não é erro do script (o cliente pode pedir qualquer coisa).
func _usoDoItem(item: Const.Item) -> String:
	if not _itemValido(item, 'useItem'): return ''
	var res := DataBase.ItemData.get(item) as ItemRes
	if not res or not res.uso:
		_erro('useItem: %s não tem script de uso (ItemRes.uso).' % _itemKey(item))
		return ''
	if items_data.get(item, 0) <= 0:
		debugVar('%s não tem %s: uso ignorado.' % [playerName, _itemKey(item)])
		return ''
	return res.uso

func _itemValido(item: Variant, funcao: String) -> bool:
	if item is int and Const.Item.find_key(item) != null: return true
	_erro('%s: item %s não existe em Const.Item.' % [funcao, item])
	return false

func _itemKey(item: Const.Item) -> String:
	return '[%d.%s]' % [item, Const.Item.find_key(item)]
