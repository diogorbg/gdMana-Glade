## Base de todo script do eAthena portado: NPCs (NPC_*) e usos de item (ITEM_*).
@abstract class_name ScriptRes extends Enums

var map: Map
var player: PlayerServer
var dialogVars: Dictionary

## Recurso original, compartilhado por todos os jogadores (as .vars do eAthena).
## Na cópia aponta para o original; no original é ele mesmo. Não guarda `self`
## numa variável: um Resource que aponta para si mesmo nunca é liberado.
var original: ScriptRes:
	get: return _original if _original else self
var _original: ScriptRes

## Canal do jogador desta cópia (null no recurso original, ex.: no _onInit).
var canal: CanalDialogo:
	get: return player.canal if player else null

@export var name: String
@export_multiline var desc: String

func _onInit() -> void: print('%s._onInit()' % name)
func _onStart() -> void: print('%s._onStart()' % name)
func _onTalk() -> void: print('%s._onTalk()' % name)
func _onUse() -> void: print('%s._onUse()' % name)

func debugFunc(s: Variant) -> void: print_rich('[color=#a3a3f5]%s[/color]' % s)
func debugDebug(s: Variant) -> void: print_rich('[color=#ff8ccc]%s[/color]' % s)
func debugCmd(s: Variant) -> void: print_rich('[color=#66e5ff]%s[/color]' % s)
func debugText(s: Variant) -> void: print_rich('[color=#ffeda1]%s[/color]' % s)

## Onde o script do NPC chamou o motor: o primeiro quadro da pilha fora de
## res://lib/, como {source, line, function}. Vazio se não houver pilha
## (build release sem debug/settings/gdscript/always_track_call_stacks).
static func quadroNoScript() -> Dictionary:
	for q in get_stack():
		if not String(q.source).begins_with('res://lib/'): return q
	return {}

## "res://npcs/narrator.gd:27 em _onTalk()", ou '' se não houver pilha.
static func ondeNoScript() -> String:
	var q := quadroNoScript()
	return '%s:%d em %s()' % [q.source, q.line, q.function] if q else ''

## push_error com o arquivo e a linha do script do NPC (o push_error sozinho
## aponta para a linha do motor, em lib/).
func erro(msg: String) -> void:
	var onde := ondeNoScript()
	push_error('%s: %s%s' % [name, msg, '\n    em ' + onde if onde else ''])

## Nova cópia deste NPC para um jogador. Quem guarda a cópia é o PlayerServer
## (PlayerServer.copiaDe), nunca o original: se o original guardasse as cópias,
## elas e ele formariam um ciclo de referências e nenhum seria liberado.
func criarCopia() -> ScriptRes:
	var _npc := duplicate() as ScriptRes
	_npc.map = map
	_npc._original = self
	return _npc

func setDialogVar(key: String, value: Variant) -> void:
	dialogVars.set(key, value)

func setDialogVars(vars: Dictionary) -> void:
	for key in vars.keys():
		dialogVars.set(key, vars[key])

## Roda uma conversa. Chamado pelo PlayerServer (talkNpc/useItem) na cópia
## do jogador (player.copiaDe(original)), nunca no recurso original. Todas as
## corrotinas da conversa pertencem a esta cópia: se ela for descartada, a
## Godot cancela os awaits pendentes e o resto do script não roda.
func conversar(_player: PlayerServer, usar: bool) -> void:
	if not player:
		player = _player
		setDialogVar('player', _player.playerName)
		# As versões padrão (acima) não são corrotinas, mas as dos NPCs costumam ser.
		@warning_ignore_start("redundant_await")
		await _onStart()
	if usar: await _onUse()
	else: await _onTalk()
	@warning_ignore_restore("redundant_await")
	player.terminarConversa(original)

func _temConversa(cmd: String) -> bool:
	if canal: return true
	erro('%s() só funciona numa conversa com jogador.' % cmd)
	return false

## Nunca é emitido: prende o script se a conversa foi cancelada e a cópia,
## por algum motivo, não foi liberada (ex.: um lambda guardando uma referência).
signal _nunca

func _pararSeCancelada() -> void:
	if canal.cancelou: await _nunca

## Mostra falas ("Nome: texto"). Não pausa, como o `mes` do eAthena.
## Paginar é papel do canal (a UI mostra uma fala por vez, sem ida ao servidor).
## Use `await next()` só para segurar o script até o jogador ler (ex.: antes de
## dar um item, mudar a câmera ou teleportar), nunca para paginar texto.
func dialog(..._dialogs: Array) -> void: dialogArray(_dialogs)

func dialogArray(_dialogs: Array) -> void: _mostrar(_dialogs)

func _mostrar(_dialogs: Array) -> void:
	var falas: Array[Dictionary] = []
	for _o in _dialogs:
		if _o is not String: continue
		var _s := (_o as String).format(dialogVars).split(': ', true, 1)
		if _s.size() < 2: falas.append({'nome': '', 'texto': _s[0]})
		else: falas.append({'nome': _s[0], 'texto': _s[1]})
	_exibirFalas(falas)

## Exibe falas já separadas ({'nome', 'texto', 'estilo'?}), sem procurar ": " nem aplicar
## dialogVars. Útil para textos que não têm falante (ex.: mesqErro).
func _exibirFalas(falas: Array[Dictionary]) -> void:
	if falas.is_empty(): return
	if canal:
		if not canal.cancelou: canal.mostrarFalas(falas)
	else: # sem jogador (ex.: _onInit): só imprime
		for f in falas: debugText('%s: %s' % [f.nome, f.texto] if f.nome else f.texto)

## Narração (narrator do eAthena): texto sem falante, que o canal mostra no
## estilo NARRACAO (ex.: legenda), e não como fala de alguém. Aceita {vars}.
## Como dialog(), não pausa: o canal pagina. O S_LAST_NEXT / S_LAST_CLOSE do
## eAthena vira um await next() / await close() depois, se precisar.
func narrator(..._textos: Array) -> void: narratorArray(_textos)

func narratorArray(_textos: Array) -> void:
	var falas: Array[Dictionary] = []
	for _t in _textos:
		if _t is not String:
			erro('narrator() só aceita textos: %s' % _t)
			continue
		falas.append({
			'nome': '',
			'texto': (_t as String).format(dialogVars),
			'estilo': CanalDialogo.Estilo.NARRACAO,
		})
	_exibirFalas(falas)

## Opção de response(): op(texto), op(texto, falas), op(texto, chave) ou
## op(texto, chave, falas). A chave pode ser um Callable.
func op(_op: String, _keyOrDialog: Variant = null, _dialogs: Array = []) -> Opcao:
	return opif(true, _op, _keyOrDialog, _dialogs)

## Como op(), mas a opção só aparece se active for verdadeiro (rif do eAthena).
func opif(active: bool, _op: String, _keyOrDialog: Variant = null, _dialogs: Array = []) -> Opcao:
	if _keyOrDialog is Array:
		_dialogs = _keyOrDialog
		_keyOrDialog = null
	return Opcao.new(_op, active, _keyOrDialog, _dialogs)

## Mostra as opções ativas, espera a escolha e executa só a escolhida.
## Opções: String (texto vazio fica escondido), op() ou opif().
## Devolve, nesta ordem:
##   - o retorno do Callable da opção, se não for null;
##   - a chave customizada (op('...', '_minhaKey') → '_minhaKey');
##   - o índice original da opção, contando as escondidas.
func response(...ops: Array) -> Variant: return await responseArray(ops)

func responseArray(ops: Array) -> Variant:
	if not _temConversa('response'): return null
	var textos := PackedStringArray()
	var indices: Array[int] = []
	for i in ops.size():
		var _op: Variant = ops[i]
		if _op is String:
			if _op == '': continue
			textos.append((_op as String).format(dialogVars))
		elif _op is Opcao:
			if not (_op as Opcao).ativa: continue
			textos.append((_op as Opcao).texto.format(dialogVars))
		else:
			erro('opção %d de response() não é texto nem op()/opif(): %s' % [i, _op])
			return null
		indices.append(i)
	if indices.is_empty():
		erro('response() sem nenhuma opção ativa.')
		return null

	var escolha := await canal.pedirEscolha(textos)
	await _pararSeCancelada()
	var indice := indices[escolha]
	if ops[indice] is String: return indice
	var escolhida := ops[indice] as Opcao
	_mostrar(escolhida.falas)
	if escolhida.chave is Callable:
		var _ret: Variant = await (escolhida.chave as Callable).call()
		return indice if _ret == null else _ret
	if escolhida.chave != null: return escolhida.chave
	return indice

## Estilo eAthena: devolve o índice da opção, a partir de 0 (o eAthena começa
## em 1). Texto vazio esconde a opção sem mudar os índices, como o rif().
##   match await select(tr("Who are you?"), tr("Bye.")): ...
func select(...opcoes: Array) -> int:
	for _o in opcoes:
		if _o is not String:
			erro('select() só aceita textos. Para op()/opif(), use response().')
			return -1
	var _ret = await responseArray(opcoes)
	return -1 if _ret == null else _ret

func hasQuest(quest: Quest) -> bool: return player.hasQuest(quest)
func getQuest(quest: Quest, def := 0) -> int: return player.getQuest(quest, def)
func setQuest(quest: Quest, value: int) -> int: return player.setQuest(quest, value)
func delQuest(quest: Quest) -> void: player.delQuest(quest)
func getQuestBit(quest: Quest, bit: int) -> bool: return player.getQuestBit(quest, bit)
func setQuestBit(quest: Quest, bit: int, ligado := true) -> int: return player.setQuestBit(quest, bit, ligado)

## Inventário do jogador desta conversa (ver PlayerServer).
func countItem(item: Item) -> int: return player.countItem(item)
func addItem(item: Item, qtd := 1) -> bool: return player.addItem(item, qtd)
func delItem(item: Item, qtd := 1) -> bool: return player.delItem(item, qtd)
func delAllItem(item: Item) -> int: return player.delAllItem(item)
func checkItems(changes: Dictionary) -> bool: return player.checkItems(changes)
func changeItems(changes: Dictionary) -> bool: return player.changeItems(changes)

## Nome traduzido do item (getitemname do eAthena).
func getItemName(item: Item) -> String:
	var _item := ItemTable.ITEMS.get(item) as ItemRes
	if not _item:
		erro('getItemName: item %s não está em ItemTable.ITEMS.' % item)
		return '?'
	return tr(_item.name)

## Listagens de depuração do jogador desta conversa.
func listQuests() -> void:
	if _temConversa('listQuests'): player.listQuests()

func listItems() -> void:
	if _temConversa('listItems'): player.listItems()

## Estado de quest inesperado (mesqErro do eAthena): avisa o jogador e registra
## o erro com o arquivo e a linha do NPC. Sem `context`, usa o nome da função
## que chamou (ou '?' sem pilha).
func mesqErro(quest: Quest, context := '') -> void:
	var qName: String = Quest.find_key(quest)
	var qValue := getQuest(quest)
	var q := quadroNoScript()
	if not context: context = String(q.function) if q else '?'
	# Não passa por dialog(): a mensagem contém ": " e viraria "nome de quem fala".
	_exibirFalas([
		{'nome': '', 'texto': tr("ERROR - %s.'%s': %s state %s in %s") % [map.name, name, qName, qValue, context]},
		{'nome': '', 'texto': tr('Please contact the staff for technical support.')},
	])
	push_error("%s.'%s': %s state %s in %s%s" % [map.name, name, qName, qValue, context,
		'\n    em %s:%d' % [q.source, q.line] if q else ''])

## Pausa o script até o jogador clicar em "próximo" (next; do eAthena).
## Pausar não é paginar: use só antes de algo que deve esperar a leitura.
func next() -> void:
	if not _temConversa('next'): return
	await canal.pedirNext()
	await _pararSeCancelada()

## Mostra o botão "fechar" e espera o clique. O script continua depois
## (como o close2; do eAthena); a conversa termina quando a função do NPC acabar.
func close() -> void:
	if not _temConversa('close'): return
	await canal.pedirClose()
	await _pararSeCancelada()
