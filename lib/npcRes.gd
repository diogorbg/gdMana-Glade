@abstract class_name NpcRes extends Const

var map: Map
var npcMap: NpcRes = self
var player: PlayerServer
var npcs: Dictionary[String, NpcRes]
var dialogVars: Dictionary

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

func getNpc(key: String) -> NpcRes:
	if key in npcs:
		return npcs.get(key)
	var _npc := self.duplicate() as NpcRes
	npcs.get_or_add(key, _npc)
	_npc.map = map
	_npc.npcMap = self
	return _npc

func listNpcs() -> void:
	for key in npcs.keys():
		print("| '%s' '%s'" % [key, npcs[key].name])

func setDialogVar(key: String, value: Variant) -> void:
	dialogVars.set(key, value)

func setDialogVars(vars: Dictionary) -> void:
	for key in vars.keys():
		dialogVars.set(key, vars[key])

## Roda uma conversa. Chamado pelo PlayerServer (talkNpc/useItem) na cópia
## do jogador (getNpc(player.name)), nunca no recurso original. Todas as
## corrotinas da conversa pertencem a esta cópia: se ela for descartada, a
## Godot cancela os awaits pendentes e o resto do script não roda.
func conversar(_player: PlayerServer, usar: bool) -> void:
	if not player:
		player = _player
		setDialogVar('player', _player.playerName)
		await _onStart()
	if usar: await _onUse()
	else: await _onTalk()
	player.terminarConversa(npcMap)

func _temConversa(cmd: String) -> bool:
	if canal: return true
	push_error('%s: %s() só funciona numa conversa com jogador.' % [name, cmd])
	return false

## Nunca é emitido: prende o script se a conversa foi cancelada e a cópia,
## por algum motivo, não foi liberada (ex.: um lambda guardando uma referência).
signal _nunca

func _pararSeCancelada() -> void:
	if canal.cancelou: await _nunca

const NEXT = '[next]'

## Mostra falas ("Nome: texto"). Não pausa, como o `mes` do eAthena.
## Para pausar use `await next()`. NEXT só pausa dentro das falas de op().
func dialog(..._dialogs: Array) -> void: dialogArray(_dialogs)

func dialogArray(_dialogs: Array) -> void:
	if NEXT in _dialogs:
		push_error('%s: NEXT dentro de dialog() não pausa. Use "await next()" ou NEXT dentro de op().' % name)
	_mostrar(_dialogs)

func _mostrar(_dialogs: Array) -> void:
	var falas: Array[Dictionary] = []
	for _o in _dialogs:
		if _o is not String or _o == NEXT: continue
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
## Pausa (next) entre as linhas, mas não depois da última: em seguida use
## await next() ou await close() (os S_LAST_NEXT / S_LAST_CLOSE do eAthena).
func narrator(..._textos: Array) -> void: await narratorArray(_textos)

func narratorArray(_textos: Array) -> void:
	for i in _textos.size():
		if _textos[i] is not String or _textos[i] == NEXT:
			push_error('%s: narrator() só aceita textos (as linhas já pausam entre si).' % name)
			continue
		_exibirFalas([{
			'nome': '',
			'texto': (_textos[i] as String).format(dialogVars),
			'estilo': CanalDialogo.Estilo.NARRACAO,
		}])
		if canal and i < _textos.size() - 1: await next()

## Falas de op(): aqui NEXT pausa de verdade.
func _mostrarComNext(_dialogs: Array) -> void:
	var bloco := []
	for _o in _dialogs:
		if _o is String and _o == NEXT:
			_mostrar(bloco)
			bloco = []
			await next()
		else:
			bloco.append(_o)
	_mostrar(bloco)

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
			push_error('%s: opção %d de response() não é texto nem op()/opif(): %s' % [name, i, _op])
			return null
		indices.append(i)
	if indices.is_empty():
		push_error('%s: response() sem nenhuma opção ativa.' % name)
		return null

	var escolha := await canal.pedirEscolha(textos)
	await _pararSeCancelada()
	var indice := indices[escolha]
	if ops[indice] is String: return indice
	var escolhida := ops[indice] as Opcao
	await _mostrarComNext(escolhida.falas)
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
			push_error('%s: select() só aceita textos. Para op()/opif(), use response().' % name)
			return -1
	var _ret = await responseArray(opcoes)
	return -1 if _ret == null else _ret

func hasQuest(quest: Quest) -> bool: return player.hasQuest(quest)
func getQuest(quest: Quest, def := 0) -> int: return player.getQuest(quest, def)
func setQuest(quest: Quest, value: int) -> int: return player.setQuest(quest, value)
func delQuest(quest: Quest) -> void: player.delQuest(quest)

func mesqErro(quest: Quest, context: String) -> void:
	var qName: String = Quest.find_key(quest)
	var qValue := getQuest(quest)
	# Não passa por dialog(): a mensagem contém ": " e viraria "nome de quem fala".
	_exibirFalas([
		{'nome': '', 'texto': tr("ERROR - %s.'%s': %s state %s in %s") % [map.name, name, qName, qValue, context]},
		{'nome': '', 'texto': tr('Please contact the staff for technical support.')},
	])
	printerr("%s.'%s': %s state %s in %s" % [map.name, name, qName, qValue, context])

## Pausa até o jogador clicar em "próximo" (next; do eAthena).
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
