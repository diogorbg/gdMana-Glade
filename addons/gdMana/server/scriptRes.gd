## Base de todo script do eAthena portado: NPCs (NPC_*) e usos de item (ITEM_*).
## Quests e itens são ids (int) do jogo, conferidos pelo Registry. O jogo tem
## a sua base (ex.: NpcBase) que dá nome aos enums (Item.x, Quest.x).
@abstract class_name ScriptRes extends Resource

## As posições de equipamento (o equip_* do eAthena), para o
## player.getEquipId(Loc.WEAPON).
const Loc = ItemRes.Loc
## Os atributos do personagem (o bStr... do eAthena), para o
## player.readParam(Param.STR).
const Param = PlayerServer.Param
## As partes da aparência (o LOOK_* do eAthena), para o
## player.setLook(Look.HAIR, 3).
const Look = PlayerSession.Look

var map: Map
var player: PlayerServer
## No _onUse, o item usado (um script de item pode servir vários itens, ver
## ItemUse.setup). 0 numa conversa com NPC.
var usedItem := 0

## Variáveis {chave} das falas, já prontas para o texto BBCode: o valor
## escapado (setTextVars) ou como veio (setTextVarsBBCode). Ver formatText().
var _dialogVars: Dictionary[String, String] = {}
## As mesmas, em texto puro, para o nome do falante (um Label, sem BBCode).
var _dialogVarsPlain: Dictionary[String, String] = {}
static var _varPattern := RegEx.create_from_string('\\{([^{}]*)\\}')

## Recurso original, compartilhado por todos os jogadores (as .vars do eAthena).
## Na cópia aponta para o original; no original é ele mesmo. Não guarda `self`
## numa variável: um Resource que aponta para si mesmo nunca é liberado.
var original: ScriptRes:
	get: return _original if _original else self
var _original: ScriptRes

## Canal do jogador desta cópia, só durante a conversa dela: null no recurso
## original (ex.: no _onInit) e num evento (runEvent).
var channel: DialogChannel:
	get: return player.channel if player and player.currentNpc == original else null

## O nome mostrado. O script pode dá-lo no _init() (`name = 'Fulano'`); o
## ScriptNode.displayName, se houver, vale mais. Sem nenhum dos dois, o nome do
## nó ou, no script de item, o class_name.
var name: String

## Pausas da conversa, para achar as repetidas (ver next() e close()).
enum _Pause { START, NEXT, CLOSE, CHOICE, PAGE }
var _lastPause := _Pause.START
## O jogador tem algo novo para ver desde a última pausa. Hoje só as falas
## contam: comandos com efeito visível (câmera, warp, emote...) devem chamar
## _markShown(), senão o next() depois deles gera o aviso de pausa repetida.
var _shownSincePause := false
## Pausas até aqui, para o flow() achar um ciclo sem pausa.
var _pauses := 0

func _onInit() -> void: print('%s._onInit()' % name)
func _onStart() -> void: print('%s._onStart()' % name)
func _onTalk() -> void: print('%s._onTalk()' % name)
func _onUse() -> void: print('%s._onUse()' % name)
## O jogador entrou andando na área de toque do NPC (ScriptNode.touchSize):
## o OnTouch do eAthena. Roda como uma conversa (o jogador fica parado até o
## fim), mas a caixa só abre se houver fala. Como no eAthena, o NPC sem
## OnTouch roda o corpo dele: o padrão é o _onTalk().
func _onTouch() -> void:
	@warning_ignore("redundant_await") # o _onTalk dos NPCs costuma ser corrotina
	await _onTalk()

func debugCmd(s: Variant) -> void: print_rich('[color=#66e5ff]%s[/color]' % s)
func debugText(s: Variant) -> void: print_rich('[color=#ffeda1]%s[/color]' % s)

## g do ML: o primeiro texto para personagem feminino, o segundo para os
## outros. A ordem é a do ML (Sex == 0, feminino, vem primeiro).
##   dialog(l("{Elmo}: Welcome, %s!") % g(l("madam"), l("sir")))
## Para frases inteiras, o lg() é melhor: a tradução também muda pelo gênero.
func g(female: String, male: String) -> String:
	if not _hasPlayer('g'): return male
	return female if player.isFemale() else male

# --- Tradução ----------------------------------------------------------------

## l do eAthena: `text` (em inglês) traduzido para o idioma do jogador
## (player.lang), pelos .po do ScriptLang. Sem jogador (ex.: no _onInit) ou
## sem tradução, fica como está. O ScriptLang.exportPot() tira os textos dos
## scripts para o .pot, então o argumento precisa ser texto literal.
##   dialog(l("{Elmo}: Hello, {player}!"))
## Os argumentos do l("... @@", x) do Evol vão com %, depois da tradução:
##   dialog(l("{Elmo}: You have %d coins.") % coins)
func l(text: String) -> String:
	return ScriptLang.translate(text, player.lang if player else '')

## lg do Evol: texto pelo gênero do jogador, traduzido com o contexto
## ScriptLang.FEMALE ou MALE (no Evol, as chaves "texto#0" e "texto#1").
## Com um texto só, o inglês é o mesmo e só a tradução muda:
##   dialog(lg("{Elmo}: You look tired."))   # pt_BR: cansada / cansado
## Com dois, o primeiro é o feminino, como no g():
##   dialog(lg("{Elmo}: Welcome, madam!", "{Elmo}: Welcome, sir!"))
## Sem a tradução com o contexto, vale a do l() (sem contexto).
func lg(female: String, male := '') -> String:
	if not _hasPlayer('lg'): return male if male else female
	var isFemale := player.isFemale()
	var text := female if isFemale or not male else male
	return ScriptLang.translate(text, player.lang, ScriptLang.FEMALE if isFemale else ScriptLang.MALE)

## format_number do ML: o número com a separação de milhar do idioma do jogador
## (do que ele lê: sem tradução para o dele, a do inglês). É um texto: %s.
##   dialog(l("{Elmo}: It costs %s GP.") % formatNumber(1000000))
func formatNumber(value: int) -> String:
	return NumberText.format(value, ScriptLang.findLang(player.lang if player else ''))

## requestlang do Evol: pergunta ao cliente o idioma dele e devolve o mais
## parecido entre os do ScriptLang ('' se nenhum serve; no Evol, -1). Não
## muda o idioma do jogador: quem decide é o script.
##   var lang := await requestLang()
##   if lang: player.lang = lang
func requestLang() -> String:
	if not _inTalk('requestLang'): return ''
	var asked := await channel.requestLang()
	await _stopIfCancelled()
	return ScriptLang.findLang(asked)

## any do ML: um dos valores, sorteado (para uma lista, use pick_random()).
##   dialog(any(l("{Elmo}: Hi!"), l("{Elmo}: Hello!")))
func any(...values: Array) -> Variant:
	if values.is_empty():
		error('any() sem valores.')
		return null
	return values.pick_random()

## rand do Hercules: rand(n) sorteia de 0 a n - 1; rand(a, b), de a a b
## (inclusive; a ordem não importa).
##   match rand(5): ...         # 0, 1, 2, 3 ou 4
##   addItem(Item.x, rand(1, 3))
func rand(rangeOrMin: int, maxValue: Variant = null) -> int:
	if maxValue == null:
		if rangeOrMin < 1:
			error('rand(%d): o intervalo precisa ser >= 1.' % rangeOrMin)
			return 0
		return randi_range(0, rangeOrMin - 1)
	if typeof(maxValue) != TYPE_INT:
		error('rand(): o máximo precisa ser int, veio %s.' % type_string(typeof(maxValue)))
		return rangeOrMin
	return randi_range(mini(rangeOrMin, maxValue), maxi(rangeOrMin, maxValue))

## Sorteia um índice pelos pesos (int >= 0): cada um tem peso / soma de chance.
## Os pesos não precisam somar 100. -1 se deu erro.
##   match randWeighted(5, 10, 15, 70):   # 5%, 10%, 15% e 70%
##   	0: addItem(Item.raro, 1)
##   	1: addItem(Item.incomum, 1)
##   	2: addItem(Item.comum, 1)
##   	_: pass                           # 70%: nada
## Com randWeighted(5, 10, 15), já decidido que o drop sai: 1/6, 1/3 e 1/2.
func randWeighted(...weights: Array) -> int:
	var total := 0
	for w: Variant in weights:
		if typeof(w) != TYPE_INT or w < 0:
			error('randWeighted(): os pesos precisam ser int >= 0, veio %s.' % [w])
			return -1
		total += w
	if total == 0:
		error('randWeighted() sem peso (vazio ou só zeros).')
		return -1
	var r := randi_range(0, total - 1)
	for i in weights.size():
		r -= weights[i]
		if r < 0: return i
	return -1 # não chega aqui

## true com `percent`% de chance (0 a 100; aceita fração, como 2.5).
##   if chance(5): addItem(Item.raro, 1)
func chance(percent: float) -> bool:
	if percent < 0.0 or percent > 100.0:
		error('chance(%s): a porcentagem vai de 0 a 100.' % percent)
		return false
	return randf() * 100.0 < percent

## Scripts do jogo que só repassam chamadas para o gdMana (ex.: a base dos NPCs
## que dá os tipos do jogo aos atalhos). O scriptFrame pula os quadros deles,
## como pula os do gdMana, para o erro apontar a linha do NPC.
static var _hiddenScripts: PackedStringArray = []

## Esconde `script` da pilha do scriptFrame. Chame no _static_init da base:
##   static func _static_init() -> void: ScriptRes.hideFromStack(NpcBase)
static func hideFromStack(script: Script) -> void:
	if script.resource_path not in _hiddenScripts: _hiddenScripts.append(script.resource_path)

## Onde o script do NPC chamou o motor: o primeiro quadro da pilha fora da
## pasta do gdMana (e fora dos scripts do hideFromStack), como
## {source, line, function}. Vazio se não houver pilha
## (build release sem debug/settings/gdscript/always_track_call_stacks).
static func scriptFrame() -> Dictionary:
	var stack := get_stack()
	if stack.is_empty(): return {}
	# o primeiro quadro é esta função, em <gdMana>/server/: a pasta acima
	# é a do gdMana (pula também os quadros de shared/ e client/)
	var folder := String(stack[0].source).get_base_dir().get_base_dir() + '/'
	for q in stack:
		var source := String(q.source)
		if not source.begins_with(folder) and source not in _hiddenScripts: return q
	return {}

## "res://server-data/npcs/narrator.gd:27 em _onTalk()", ou '' se não houver pilha.
static func scriptLocation() -> String:
	var q := scriptFrame()
	return '%s:%d em %s()' % [q.source, q.line, q.function] if q else ''

## O erro (ManaLog) com o arquivo e a linha do script do NPC (o push_error
## sozinho aponta para a linha do motor, no gdMana).
func error(msg: String) -> void:
	var where := scriptLocation()
	ManaLog.error('%s: %s%s' % [name, msg, '\n    em ' + where if where else ''])

## O aviso (ManaLog) com o arquivo e a linha do script do NPC, como error().
func warning(msg: String) -> void:
	var where := scriptLocation()
	ManaLog.warning('%s: %s%s' % [name, msg, '\n    em ' + where if where else ''])

## Nova cópia deste NPC para um jogador. Quem guarda a cópia é o PlayerServer
## (PlayerServer.copyOf), nunca o original: se o original guardasse as cópias,
## elas e ele formariam um ciclo de referências e nenhum seria liberado.
func createCopy() -> ScriptRes:
	var _npc := duplicate() as ScriptRes
	_npc.name = name # o duplicate() só copia os @export
	_npc.map = map
	_npc._original = self
	return _npc

## Variáveis {chave} das falas, da narração e das opções:
##   setTextVars({'Elmo': l('Elmo'), 'croconut': getItemName(Item.croconut)})
## O valor entra como texto: os colchetes são escapados ("[b]" aparece escrito,
## "[page]" não pagina), então um valor de fora (nome do jogador, de item) não
## injeta BBCode.
func setTextVars(vars: Dictionary[String, Variant]) -> void:
	for key in vars: _setTextVar(key, vars[key], false)

## Como setTextVars(), mas os valores são BBCode e entram sem escape
## ("[color=gold]Godette[/color]", "[page]"). Só para texto escrito no script,
## nunca para o que vem do jogador. No nome do falante, as tags somem.
func setTextVarsBBCode(vars: Dictionary[String, Variant]) -> void:
	for key in vars: _setTextVar(key, vars[key], true)

func _setTextVar(key: String, value: Variant, bbcode: bool) -> void:
	var text := str(value)
	if bbcode:
		_dialogVars[key] = text
		_dialogVarsPlain[key] = DialogChannel.plainText(text)
	else:
		_dialogVars[key] = DialogChannel.escapeBBCode(text)
		_dialogVarsPlain[key] = text

## Troca as {chaves} pelos valores das variáveis, numa passada só: o valor
## inserido não é procurado de novo (um jogador chamado "{x}" não vira a
## variável x). Chave sem variável fica como está. `plain` = texto puro
## (o nome do falante), sem o escape do BBCode.
func formatText(text: String, plain := false) -> String:
	return _replaceVars(text, _dialogVarsPlain if plain else _dialogVars)

func _replaceVars(text: String, vars: Dictionary[String, String]) -> String:
	if vars.is_empty() or not text.contains('{'): return text
	var out := ''
	var last := 0
	for m in _varPattern.search_all(text):
		var key := m.get_string(1)
		if not vars.has(key): continue
		out += text.substr(last, m.get_start() - last) + vars[key]
		last = m.get_end()
	return out + text.substr(last)

## Roda uma conversa. Chamado pelo PlayerServer (talkNpc/useItem) na cópia
## do jogador (player.copyOf(original)), nunca no recurso original. Todas as
## corrotinas da conversa pertencem a esta cópia: se ela for descartada, a
## Godot cancela os awaits pendentes e o resto do script não roda.
## `item` = o item usado: roda o _onUse (uso de item) em vez do _onTalk.
## `touched` = o jogador entrou na área de toque: roda o _onTouch.
func converse(withPlayer: PlayerServer, item := 0, touched := false) -> void:
	_lastPause = _Pause.START # a caixa começa fechada (DialogBox.begin)
	_shownSincePause = false
	usedItem = item
	var asItem := item != 0
	await _attach(withPlayer)
	# As versões padrão (acima) não são corrotinas, mas as dos NPCs costumam ser.
	@warning_ignore_start("redundant_await")
	if asItem: await _onUse()
	elif touched: await _onTouch()
	else: await _onTalk()
	@warning_ignore_restore("redundant_await")
	player.endTalk(original)

## Roda a função [param method] desta cópia com os [param args], sem conversa:
## o evento de morte do monstro (o npc_event do eAthena; quem chama é o
## PlayerServer.runEvent). Sem conversa, o channel é null: as falas só vão ao
## console, e menus e pausas são erro. Para avisar o jogador, player.message().
## Devolve o que a função devolveu.
func runEvent(withPlayer: PlayerServer, method: StringName, args: Array) -> Variant:
	await _attach(withPlayer)
	@warning_ignore("redundant_await")
	return await callv(method, args)

## A primeira vez desta cópia com o jogador roda o _onStart.
func _attach(withPlayer: PlayerServer) -> void:
	if player: return
	player = withPlayer
	_setTextVar('player', withPlayer.playerName, false)
	@warning_ignore("redundant_await")
	await _onStart()

func _inTalk(cmd: String) -> bool:
	if channel: return true
	error('%s() só funciona numa conversa com jogador.' % cmd)
	return false

func _hasPlayer(cmd: String) -> bool:
	if player: return true
	error('%s() precisa de um jogador (numa conversa ou num evento).' % cmd)
	return false

## Nunca é emitido: prende o script se a conversa foi cancelada e a cópia,
## por algum motivo, não foi liberada (ex.: um lambda guardando uma referência).
signal _never

func _stopIfCancelled() -> void:
	if channel.isCancelled: await _never

## Mostra falas ("Nome: texto"). Não pausa, como o `mes` do eAthena.
## Paginar é papel do canal (a UI mostra uma fala por vez, sem ida ao servidor).
## Use `await next()` só para segurar o script até o jogador ler (ex.: antes de
## dar um item, mudar a câmera ou teleportar), nunca para paginar texto.
func dialog(...dialogs: Array) -> void: dialogArray(dialogs)

func dialogArray(dialogs: Array) -> void: _show(dialogs)

func _show(dialogs: Array) -> void:
	var lines: Array[Dictionary] = []
	for _o in dialogs:
		if _o is not String: continue
		# Separa o falante antes das variáveis: um ": " no valor (ex.: no nome
		# do jogador) não muda quem fala.
		var _s := (_o as String).split(': ', true, 1)
		if _s.size() < 2: lines.append({'name': '', 'text': formatText(_s[0])})
		else: lines.append({'name': formatText(_s[0], true), 'text': formatText(_s[1])})
	_showLines(lines)

## Exibe falas já separadas ({'name', 'text', 'style'?}), sem procurar ": " nem aplicar
## dialogVars. Útil para textos que não têm falante (ex.: questStateError).
func _showLines(lines: Array[Dictionary]) -> void:
	lines = splitPages(lines)
	if lines.is_empty(): return
	if channel:
		if not channel.isCancelled:
			channel.showLines(lines)
			_markShown()
	else: # sem jogador (ex.: _onInit): só imprime
		for line in lines: debugText('%s: %s' % [line.name, line.text] if line.name else line.text)

## Corta as falas em DialogChannel.PAGE_BREAK ("[page]"): cada pedaço vira
## uma fala com o mesmo falante e estilo. Pedaços vazios somem.
static func splitPages(lines: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in lines:
		var text := String(line.text)
		if not text.contains(DialogChannel.PAGE_BREAK):
			out.append(line)
			continue
		for piece in text.split(DialogChannel.PAGE_BREAK):
			piece = piece.strip_edges()
			if piece.is_empty(): continue
			var p := line.duplicate()
			p.text = piece
			out.append(p)
	return out

## Narração (narrator do eAthena): texto sem falante, que o canal mostra no
## estilo NARRATION (ex.: legenda), e não como fala de alguém. Aceita {vars}.
## Como dialog(), não pausa: o canal pagina. O S_LAST_NEXT / S_LAST_CLOSE do
## eAthena vira um await next() / await close() depois, se precisar.
func narrator(...texts: Array) -> void: narratorArray(texts)

func narratorArray(texts: Array) -> void:
	var lines: Array[Dictionary] = []
	for _t in texts:
		if _t is not String:
			error('narrator() só aceita textos: %s' % _t)
			continue
		lines.append({
			'name': '',
			'text': formatText(_t),
			'style': DialogChannel.Style.NARRATION,
		})
	_showLines(lines)

## O npctalk do eAthena: este NPC (ou o [param npcId] do mesmo mapa) fala
## [param text] sobre a cabeça, para quem está perto. Não abre a caixa nem
## precisa de conversa. Aceita {vars} (texto puro, sem BBCode).
func npcTalk(text: String, npcId := '') -> void:
	if not map:
		error('npcTalk(): o NPC não está num mapa.')
		return
	var id: Variant = npcId if npcId else map.npcs.find_key(original)
	if id == null:
		error('npcTalk(): o NPC não está no mapa %s.' % map.name)
		return
	map.npcTalk(id, formatText(text, true))

## Opção de menu(): op(texto), op(texto, fala), op(texto, [falas]) ou
## op(texto, funcao). No select(), só op(texto).
func op(text: String, reply: Variant = null) -> Option:
	return opIf(true, text, reply)

## Como op(), mas a opção só aparece se active for verdadeiro (rif do eAthena).
func opIf(active: bool, text: String, reply: Variant = null) -> Option:
	if reply is String: return Option.new(text, active, [reply])
	if reply is Array: return Option.new(text, active, reply)
	if reply is Callable: return Option.new(text, active, [], reply)
	if reply != null:
		error("op('%s'): a resposta deve ser uma fala (String), falas (Array) ou uma função (Callable), não %s" % [text, reply])
	return Option.new(text, active)

## Como op(), mas consumível: some depois de escolhida, e só as `limit`
## primeiras ainda não lidas aparecem no menuLoop(opcoes, limit). As
## outras opções (op/opIf) aparecem sempre. Num laço feito à mão, monte o Array
## uma vez, antes do laço, numa variável local (não num membro: a função da
## opção aponta para o script e formaria um ciclo).
##   await menuLoop([opOnce(l("Who are you?"), [...]), ..., op(l("Bye.")).exit()], 5)
func opOnce(text: String, reply: Variant = null) -> Option:
	var o := opIf(true, text, reply)
	o.once = true
	return o

## Como o menu do eAthena: mostra as opções ativas, espera a escolha e roda só
## a escolhida (as falas e depois a função, com await; aqui o retorno dela é
## ignorado). Opções (num Array): String (texto vazio fica escondido), op(),
## opIf() ou opOnce(). Devolve o índice da opção a partir de 0, contando as
## escondidas. `limit` > 0 mostra só as `limit` primeiras opções opOnce() ainda
## não lidas (as outras entram conforme as primeiras são escolhidas).
##   await menu([
##       op(l("Who are you?"), [...]),
##       op(l("Bye.")),
##   ])
func menu(options: Array, limit := 0) -> int:
	var i := await _choose('menu', options, limit)
	await _reply(options[i])
	return i

## menu() que se repete até o jogador escolher uma opção marcada com .exit()
## (as falas e a função dela rodam antes de sair). Se a função da opção .exit()
## devolver false, o menu volta (ex.: faltou um item). Devolve o índice da
## opção que saiu. As opções são avaliadas uma vez, no começo: um texto que
## muda durante a conversa (ex.: uma contagem) vai numa função. `limit` como
## no menu() (menu rotativo com opOnce()).
##   await menuLoop([
##       op(l("Who are you?"), [...]),
##       op(l("Bye."), [l("Npc: Bye!")]).exit(),
##   ])
func menuLoop(options: Array, limit := 0) -> int:
	var hasExit := false
	for o: Variant in options:
		if o is Option and (o as Option).exits: hasExit = true
	if not hasExit:
		await _abortTalk('menuLoop() sem nenhuma opção .exit(): o menu nunca terminaria.')
	while true:
		var i := await _choose('menuLoop', options, limit)
		var ret: Variant = await _reply(options[i])
		if options[i] is Option and (options[i] as Option).exits and not (ret is bool and not ret):
			return i
	return -1 # não chega aqui

## Saltos seguidos sem nenhuma pausa até o flow() desistir (ciclo infinito).
const FLOW_MAX_HOPS := 100

## Conversa em grafo, o goto do eAthena sem recursão: roda `start` e depois a
## função que ela devolver, e assim por diante, até uma não devolver nada.
## Cada rótulo vira uma função, e `goto L_X` vira `return _x` (com argumento,
## `return _x.bind(arg)`).
##   func _onTalk(): await flow(_inicio)
##   func _inicio():
##       match await select(l("Heal me."), l("Bye.")):
##           0: return _curar
func flow(start: Callable) -> void:
	var step: Variant = start
	var hops := 0
	while step is Callable and (step as Callable).is_valid():
		var pauses := _pauses
		step = await (step as Callable).call()
		hops = hops + 1 if _pauses == pauses else 0
		if hops > FLOW_MAX_HOPS:
			await _abortTalk('flow(): %d saltos sem nenhuma pausa (um ciclo sem select() nem next()?).' % hops)
	if step != null and step is not Callable:
		error('flow(): o nó devolveu %s, e não uma função (ou nada, para terminar).' % [step])

## Estilo eAthena: devolve o índice da opção, a partir de 0 (o eAthena começa
## em 1). Texto vazio ou opIf(false, ...) esconde a opção sem mudar os índices.
## Não roda falas nem funções: para isso, use menu().
##   match await select(l("Who are you?"), l("Bye.")): ...
func select(...options: Array) -> int:
	for i in options.size():
		if options[i] is Option and not (options[i] as Option).isPlain():
			await _abortTalk('opção %d de select() tem falas ou função: use menu().' % i)
	return await _choose('select', options)

## askyesno do ML: as opções "Yes."/"No." prontas. Devolve true no sim.
##   if await askYesNo(): ...
func askYesNo() -> bool:
	return (await select(l('Yes.'), l('No.'))) == 0

## Erro que impede o script de seguir (como o erro de script do Hercules):
## registra o erro com a linha do NPC, encerra a conversa e não volta. Sem
## conversa (ex.: no _onInit), só para o script. Assim, quem chama select(),
## menu() etc. não precisa tratar um índice inválido.
func _abortTalk(msg: String) -> void:
	error(msg)
	if channel:
		channel.scriptError(msg)
		# Adiado: o cancelTalk só funciona com o script já parado no await.
		player.cancelTalk.call_deferred()
	await _never

func _choose(cmd: String, options: Array, limit := 0) -> int:
	if not channel: await _abortTalk('%s() só funciona numa conversa com jogador.' % cmd)
	var texts := PackedStringArray()
	var indices: Array[int] = []
	var onceShown := 0
	for i in options.size():
		var _o: Variant = options[i]
		if _o is String:
			if _o == '': continue
			texts.append(formatText(_o))
		elif _o is Option:
			var _opt := _o as Option
			if not _opt.isVisible(): continue
			if _opt.once:
				if limit > 0 and onceShown >= limit: continue
				onceShown += 1
			texts.append(formatText(_opt.text))
		else:
			await _abortTalk('opção %d de %s() não é texto nem op()/opIf(): %s' % [i, cmd, _o])
		indices.append(i)
	if indices.is_empty():
		await _abortTalk('%s() sem nenhuma opção ativa.' % cmd)

	_pausedBy(_Pause.CHOICE) # escolher já é ler: um next() logo depois é repetido
	var choice := await channel.requestChoice(texts)
	await _stopIfCancelled()
	var index := indices[choice]
	if options[index] is Option and (options[index] as Option).once:
		(options[index] as Option).read = true
	return index

## Mostra as falas da opção escolhida no menu() e roda a função dela (com
## await). Devolve o retorno da função (null sem função).
func _reply(o: Variant) -> Variant:
	if o is not Option: return null
	var chosen := o as Option
	_show(chosen.lines)
	if not chosen.action.is_valid(): return null
	return await chosen.action.call()

func hasQuest(quest: int) -> bool: return player.hasQuest(quest)
func getQuest(quest: int, def := 0) -> int: return player.getQuest(quest, def)
func setQuest(quest: int, value: int) -> int: return player.setQuest(quest, value)
func delQuest(quest: int) -> void: player.delQuest(quest)
func getQuestBit(quest: int, bit: int) -> bool: return player.getQuestBit(quest, bit)
func setQuestBit(quest: int, bit: int, on := true) -> int: return player.setQuestBit(quest, bit, on)
func compareAndSetQuest(quest: int, expected: int, value: int) -> bool: return player.compareAndSetQuest(quest, expected, value)
func getQuestTime(quest: int) -> int: return player.getQuestTime(quest)
func setQuestTime(quest: int, time := now()) -> int: return player.setQuestTime(quest, time)
func getQuestText(quest: int) -> String: return player.getQuestText(quest)
func setQuestText(quest: int, text: String) -> String: return player.setQuestText(quest, text)

func getSkillLv(skill: int) -> int: return player.getSkillLv(skill)
func setSkill(skill: int, level: int) -> int: return player.setSkill(skill, level)

# --- Tempo -----------------------------------------------------------------

## Durações em segundos, para os tempos das quests: hasElapsed(t, 2 * HOUR).
const MINUTE := 60
const HOUR := 60 * MINUTE
const DAY := 24 * HOUR
const WEEK := 7 * DAY

## Agora, em segundos Unix (o gettimetick(2) do eAthena).
static func now() -> int: return int(Time.get_unix_time_from_system())

## Já passaram `seconds` desde `since` (segundos Unix)? `since` 0 (nunca) = sim.
## Espera de quest ("volte daqui a um dia"):
##   if not hasElapsed(getQuestTime(Quest.x), DAY): ...
static func hasElapsed(since: int, seconds: int) -> bool: return timeLeft(since, seconds) == 0

## Quantos segundos faltam para passar `seconds` desde `since` (0 = já passou).
static func timeLeft(since: int, seconds: int) -> int:
	if since <= 0: return 0
	return maxi(0, since + seconds - now())

## `time` (segundos Unix) é de hoje, no fuso do servidor? 0 (nunca) = não.
## Quest diária que vira à meia-noite, e não 24 h depois:
##   if isToday(getQuestTime(Quest.x)): ...
static func isToday(time: int) -> bool:
	if time <= 0: return false
	return _localDate(time) == _localDate(now())

static func _localDate(time: int) -> String:
	var bias: int = Time.get_time_zone_from_system().bias # em minutos
	return Time.get_date_string_from_unix_time(time + bias * 60)

## Inventário do jogador desta conversa (ver PlayerServer).
func countItem(item: int) -> int: return player.countItem(item)
func hasItem(item: int, amount := 1) -> bool: return player.hasItem(item, amount)
func addItem(item: int, amount := 1) -> bool: return player.addItem(item, amount)
func delItem(item: int, amount := 1) -> bool: return player.delItem(item, amount)
func delItemAll(item: int) -> int: return player.delItemAll(item)
func checkItems(take: Dictionary, give := {}) -> bool: return player.checkItems(take, give)
func changeItems(take: Dictionary, give := {}) -> bool: return player.changeItems(take, give)

## O shop do eAthena: abre ao jogador a loja deste NPC, que vende os
## [param items] e compra os itens dele. Lá, ele recebe o nome de um NPC shop e
## encerra o script; aqui, a conversa continua, então chame no fim.
## [param items] é a lista ({Item.x: preço}; o preço -N é N vezes o price do
## items.tsv, como o -1 dos _shops.txt) ou a key de uma loja das tabelas
## (Shop.addTable), com as [param conditions] que valem para o jogador: textos,
## arrays deles ou funções que os devolvem (sem await), que rodam de novo a
## cada compra e venda. Ver docs/gdmana.md, "Lojas".
##   func _onTalk(): shop({Item.bebidaCactus: 50, Item.adaga: -1})
##   func _onTalk(): shop(&'lady', _condicoes)
func shop(items: Variant, ...conditions: Array) -> void:
	if not _inTalk('shop'): return
	var id: Variant = map.npcs.find_key(original) if map else null
	if id == null:
		error('shop(): o NPC não está num mapa.')
		return
	var s := Shop.new(id, name)
	if items is Dictionary:
		if conditions:
			error('shop(): as condições são só da loja da tabela.')
			return
		for item: Variant in items:
			if item is not int or not Registry.getItem(item) or items[item] is not int:
				error('shop(): o item %s (preço %s) não existe ou o preço não é inteiro.' % [item, items[item]])
				return
		s = Shop.new(id, name, items)
	elif items is String or items is StringName:
		var err := s.readTable(items, conditions)
		if err:
			error('shop(): %s.' % err)
			return
	else:
		error('shop(): %s não é a lista de itens nem a key de uma loja.' % [items])
		return
	if not s.coin:
		error('shop(): falta o item do dinheiro (a configuração %s).' % Shop.SETTING_MONEY)
		return
	player.openShop(s)

## As condições que aparecem na loja [param key] das tabelas (Shop.addTable),
## para o script decidir quais valem e passá-las ao shop().
func shopConditions(key: StringName) -> PackedStringArray:
	if not Shop.hasTable(key): error("shopConditions(): a loja '%s' não está na tabela." % key)
	return Shop.conditionsOf(key)

## Nome do item no idioma do jogador (getitemname do eAthena). O nome vem da
## tabela de itens, então a tradução está no .po dela (que o ScriptLang
## também precisa carregar), e não no .pot dos scripts.
func getItemName(item: int) -> String:
	var _item := Registry.getItem(item)
	if not _item:
		error('getItemName: item %s não está em Registry.itemData.%s' % [item, Registry.setupHint()])
		return '?'
	return ScriptLang.translate(_item.name, player.lang if player else '')

## Nome traduzido da skill (o key, se a tabela não tem o nome).
func getSkillName(skill: int) -> String:
	var _name: String = Registry.skillNames.get(skill, Registry.skillName(skill))
	if not _name:
		error('getSkillName: skill %s não está em Registry.skills.%s' % [skill, Registry.setupHint()])
		return '?'
	return ScriptLang.translate(_name, player.lang if player else '')

## Listagens de depuração do jogador desta conversa.
func listQuests() -> void:
	if _inTalk('listQuests'): player.listQuests()

func listItems() -> void:
	if _inTalk('listItems'): player.listItems()

## Estado de quest inesperado: avisa o jogador e registra o erro com o arquivo
## e a linha do NPC. Sem `context`, usa o nome da função que chamou (ou '?' sem
## pilha). Nos scripts do Evol isso é escrito à mão, com dois mesc vermelhos
## (ex.: narrator.txt); aqui o vermelho é BBCode:
##   mesc(l("ERROR - Corrupted quest state %d", getq(General_Narrator)), 1);
##   mesc(l("Please contact the staff for technical support."), 1);
func questStateError(quest: int, context := '') -> void:
	var qName := Registry.questName(quest)
	var qValue := getQuest(quest)
	var q := scriptFrame()
	if not context: context = String(q.function) if q else '?'
	# Não passa por dialog(): a mensagem contém ": " e viraria "nome de quem fala".
	# O BBCode fica fora do l(), para não entrar no texto a traduzir.
	const RED := '[color=#ff6b6b]%s[/color]'
	_showLines([
		{'name': '', 'text': RED % (l("ERROR - %s.'%s': %s state %s in %s") % [map.name, name, qName, qValue, context])},
		{'name': '', 'text': RED % l('Please contact the staff for technical support.')},
	])
	ManaLog.error("%s.'%s': %s state %s in %s%s" % [map.name, name, qName, qValue, context,
		'\n    em %s:%d' % [q.source, q.line] if q else ''])

## Pausa o script até o jogador clicar em "próximo" (next; do eAthena).
## Pausar não é paginar: use só antes de algo que deve esperar a leitura.
## Sem nada novo desde a pausa anterior, a pausa acontece (o jogador vê "..."),
## mas gera um aviso com a linha do NPC.
func next() -> void:
	if not _inTalk('next'): return
	if not _shownSincePause: _warnRepeatedPause('next')
	_pausedBy(_Pause.NEXT)
	await channel.requestNext()
	await _stopIfCancelled()

## Mostra o botão "fechar" e espera o clique. O script continua depois
## (como o close2; do eAthena); a conversa termina quando a função do NPC acabar.
## Se a caixa já está fechada (começo da conversa ou outro close()) e não há
## nada novo, só segue, sem esperar clique. Depois de next() ou de uma
## escolha, sem nada novo, a pausa acontece com o aviso, como no next().
func close() -> void:
	if not _inTalk('close'): return
	if not _shownSincePause and _lastPause in [_Pause.START, _Pause.CLOSE, _Pause.PAGE]:
		# Espera um frame: um laço de close() não pode travar o servidor.
		await (Engine.get_main_loop() as SceneTree).process_frame
		await _stopIfCancelled()
		return
	if not _shownSincePause: _warnRepeatedPause('close')
	_pausedBy(_Pause.CLOSE)
	await channel.requestClose()
	await _stopIfCancelled()

## Mostra a página `id` (Markdown, do ScriptPage) no idioma do jogador, depois
## das falas, e espera ele fechar. Para livros, tabelas e tutoriais: o texto
## maior que uma fala. Aceita {vars}, e as de `vars` só valem nesta página: o
## que vem dos md...() entra como Markdown, e o resto, como texto puro.
##   await page('livroLilit')
##   await page('ranking', {'tabela': mdTable(['Jogador', 'Pontos'], linhas)})
## Os links "[texto](page:outra)" abrem outra página, sem voltar ao script. Os
## "[texto](op:x)" voltam: page() devolve 'x' ('' = o jogador fechou).
func page(id: String, vars := {}) -> String:
	if not _inTalk('page'): return ''
	return await _showPage(_pageFile(id, vars), vars)

## Como page(), com o texto montado no script, sem arquivo.
##   await pageText('# Prêmios\n\n{itens}', {'itens': mdItems(ganhos)})
func pageText(markdown: String, vars := {}) -> String:
	if not _inTalk('pageText'): return ''
	if not markdown.strip_edges(): error('pageText(): página vazia.')
	return await _showPage(_fillPage(markdown, vars), vars)

func _showPage(text: String, vars: Dictionary) -> String:
	while text:
		_pausedBy(_Pause.PAGE)
		var link := await channel.requestPage(text)
		await _stopIfCancelled()
		if not link.begins_with(DialogChannel.PAGE_LINK):
			return link.trim_prefix(DialogChannel.OPTION_LINK)
		# link quebrado: a mesma página de novo, porque o cliente espera uma
		var linked := _pageFile(link.trim_prefix(DialogChannel.PAGE_LINK), vars)
		if linked: text = linked
	return ''

func _pageFile(id: String, vars: Dictionary) -> String:
	var text := ScriptPage.read(id, player.lang)
	if not text: error("page('%s'): página vazia ou que não está nas pastas do ScriptPage.setup()." % id)
	return _fillPage(text, vars)

func _fillPage(text: String, vars: Dictionary) -> String:
	var ready: Dictionary[String, String] = {}
	for key in _dialogVarsPlain: ready[key] = MarkdownText.from(_dialogVarsPlain[key])
	for key: String in vars: ready[key] = MarkdownText.from(vars[key])
	return _replaceVars(text, ready)

## Marca o texto como Markdown, para as vars da página, as tabelas e as listas,
## onde um String é texto puro. Só para texto escrito no script, nunca para o
## que vem do jogador.
func md(markdown: String) -> MarkdownText: return MarkdownText.new(markdown)

## Tabela para uma página. A coluna só com números fica à direita.
##   mdTable(['Jogador', 'Pontos'], [['Ana', 120], ['Beto', 90]])
func mdTable(header: Array, rows: Array) -> MarkdownText:
	for row: Variant in rows:
		if row is Array and (row as Array).size() <= header.size(): continue
		error('mdTable(): cada linha é um Array com até %d célula(s), veio %s.' % [header.size(), row])
		return md('')
	return MarkdownText.table(header, rows)

## Lista para uma página, com marcadores ou numerada.
func mdList(items: Array, numbered := false) -> MarkdownText:
	return MarkdownText.list(items, numbered)

## Link para uma página: `target` é 'page:<id>' ou 'op:<resposta>' (ver page()).
func mdLink(text: String, target: String) -> MarkdownText:
	if not DialogChannel.isPageLink(target):
		error("mdLink('%s'): o alvo é 'page:<id>' ou 'op:<resposta>', sem espaço nem parênteses." % target)
		return md(MarkdownText.from(text))
	return md('[%s](%s)' % [MarkdownText.from(text), target])

## O ícone e o nome do item, para uma página.
func mdItem(item: int) -> MarkdownText:
	return md('![](%s%d) %s' % [DialogChannel.ITEM_IMAGE, item, MarkdownText.from(getItemName(item))])

## O ícone e o nome da skill, para uma página.
func mdSkill(skill: int) -> MarkdownText:
	return md('![](%s%d) %s' % [DialogChannel.SKILL_IMAGE, skill, MarkdownText.from(getSkillName(skill))])

## Tabela de itens ({item: quantidade}) para uma página: os prêmios, ou, com
## `showOwned`, os que o NPC pede e quantos o jogador já tem.
##   mdItems({Item.croconut: 3}, true)
func mdItems(items: Dictionary, showOwned := false) -> MarkdownText:
	var header := [l('Item'), l('Amount')]
	if showOwned: header.append(l('You have'))
	var rows := []
	for item: int in items:
		var row := [mdItem(item), items[item]]
		if showOwned: row.append(countItem(item))
		rows.append(row)
	return mdTable(header, rows)

## Pausa o script por `ms` milissegundos (como o `sleep2` do eAthena: o jogador
## continua na conversa; aqui não há `sleep` que solta o jogador). Não espera a
## leitura: para o tempo contar depois dela, `if hasUnread(): await close()` antes.
## Também funciona sem jogador (ex.: no _onInit).
func sleep(ms: int) -> void:
	if ms < 0:
		error('sleep(%d): o tempo não pode ser negativo.' % ms)
		return
	await (Engine.get_main_loop() as SceneTree).create_timer(ms / 1000.0).timeout
	if channel: await _stopIfCancelled()

## O jogador tem algo novo para ler desde a última pausa (ou escolha). Serve
## para pausar só quando há o que ler, sem o aviso de pausa repetida:
##   if hasUnread(): await close()
func hasUnread() -> bool: return _shownSincePause

## Algo novo para o jogador ver: a próxima pausa não é repetida.
func _markShown() -> void:
	_shownSincePause = true

func _pausedBy(pause: _Pause) -> void:
	_pauses += 1
	_lastPause = pause
	_shownSincePause = false

func _warnRepeatedPause(cmd: String) -> void:
	var since: String = {
		_Pause.START: 'o começo da conversa',
		_Pause.NEXT: 'o next() anterior',
		_Pause.CLOSE: 'o close() anterior',
		_Pause.CHOICE: 'a escolha anterior',
		_Pause.PAGE: 'a página anterior',
	}[_lastPause]
	warning('%s() sem nada novo desde %s: o jogador só vê "...". Tire a pausa, a não ser que ela segure algo que ele vê (câmera, warp...).' % [cmd, since])
