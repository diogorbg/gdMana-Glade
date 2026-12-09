## Uso de item (o pc_useitem do eAthena). Um item se usa de um destes jeitos:
##
## - Pelos comandos do ItemRes.useScript (a coluna da tabela de itens), como o
##   UseScript do item_db: chamadas separadas por ";", no formato da GDScript.
##     itemHeal(15, 0)
##     itemHeal(250, 0); addItem(Item.garrafaVazia, 1)
##   Os comandos são as funções de ItemUse.Commands, e os itens se escrevem pelo
##   nome no enum do jogo (Item.x). Depois deles, um item é gasto, como faz o
##   eAthena. Quem lê o texto é a Expression da Godot: só uma chamada por parte,
##   sem if, variável nem await.
## - Por um script (ITEM_*, um ScriptRes sem mapa, com o _onUse): quando o uso
##   conversa, espera ou decide (o doevent e o callfunc do item_db). O jogo
##   entrega a lista uma vez, depois do Registry.setup():
##     ItemUse.setup({Item.croconut: ITEM_Croconut})
##   Aqui, gastar o item é papel do script (delItem).
##
## Quem chama é o PlayerServer.useItem(). É @tool porque a importação da tabela
## de itens (no editor) usa o check(): sem isso, as variáveis static ficam nulas lá.
@tool
@abstract class_name ItemUse extends RefCounted

## Os comandos do useScript. Cada função pública daqui é um comando, e a
## importação da tabela de itens só aceita estes nomes.
class Commands extends RefCounted:
	var player: PlayerServer
	## O item usado.
	var usedItem: int

	@warning_ignore("shadowed_variable")
	func _init(player: PlayerServer, usedItem: int) -> void:
		self.player = player
		self.usedItem = usedItem

	## itemheal do eAthena: soma `hp` à vida e `sp` à mana (negativo tira).
	## No eAthena, a cura positiva vem aos poucos (a cada 0,5 s): aqui, por
	## enquanto, vem de uma vez (PlayerServer.heal).
	func itemHeal(hp: int, sp: int) -> void:
		player.heal(hp, sp)

	## getitem do eAthena (o addItem do gdMana): dá `amount` de `item`.
	func addItem(item: int, amount := 1) -> bool:
		return player.addItem(item, amount)

	## summon do Hercules: um servo da classe `mobClass`, que luta pelo jogador
	## por `ms` ms (0 = Map.SUMMON_TIME). Ex.: o ovo de um monstro.
	func summon(mobClass: int, ms := 0) -> void:
		var map := player.get_parent() as Map
		if map: map.summon(player, mobClass, ms)
		else: ItemUse._error('summon: %s não está num mapa' % player.playerName)

## Nome com que o texto do useScript vê o enum de itens do jogo (Item.x).
const ITEM_INPUT := 'Item'

## Script de uso de cada item, pelo id (ver setup()).
static var _scripts: Dictionary[int, Script] = {}
## O recurso original de cada script, criado no primeiro uso.
static var _originals: Dictionary[Script, ScriptRes] = {}
## Os comandos já lidos de cada texto do useScript.
static var _parsed: Dictionary[String, Array] = {}
static var _commandNames: PackedStringArray = []
static var _callPattern := RegEx.create_from_string('^([A-Za-z_]\\w*)\\s*\\(')
static var _itemPattern := RegEx.create_from_string('\\b' + ITEM_INPUT + '\\.(\\w+)')

## Os itens que se usam por um script, e não pelo useScript: {item: script},
## com scripts que estendem ScriptRes. Um script pode servir vários itens (ele
## sabe qual foi usado pelo ScriptRes.usedItem). Chame depois do Registry.setup().
static func setup(scripts: Dictionary) -> void:
	_scripts.clear()
	_originals.clear()
	for item: Variant in scripts:
		var script: Variant = scripts[item]
		if not Registry.itemName(item):
			ManaLog.error('ItemUse.setup: item %s não existe em Registry.items.%s' % [item, Registry.setupHint()])
		elif script is not Script or not _extendsScriptRes(script):
			ManaLog.error('ItemUse.setup: o script de [%d.%s] não estende ScriptRes (veio %s).' % [item, Registry.itemName(item), script])
		else:
			var res := Registry.getItem(item)
			if res and res.useScript:
				ManaLog.warning('ItemUse.setup: [%d.%s] tem script e useScript (%s): vale o script.' % [item, Registry.itemName(item), res.useScript])
			_scripts[item] = script

static func _extendsScriptRes(script: Script) -> bool:
	var s := script
	while s:
		if s == ScriptRes: return true
		s = s.get_base_script()
	return false

## O script de uso de `item` (o recurso original, compartilhado por todos os
## jogadores), ou null se ele se usa pelo useScript ou não se usa.
static func scriptOf(item: int) -> ScriptRes:
	var script: Script = _scripts.get(item)
	if not script: return null
	if script not in _originals:
		var npc: ScriptRes = script.new()
		if not npc.name: npc.name = script.get_global_name() if script.get_global_name() else script.resource_path.get_file()
		_originals[script] = npc
	return _originals[script]

## O item se usa (tem script ou useScript)?
static func canUse(item: int) -> bool:
	if item in _scripts: return true
	var res := Registry.getItem(item)
	return res != null and res.useScript != ''

## Roda os comandos do useScript de `item` para `player` e gasta um item.
## Devolve false (e não gasta) se o texto tem erro. Um comando que falha no
## meio para os seguintes, mas o que já rodou fica.
static func run(player: PlayerServer, item: int) -> bool:
	var res := Registry.getItem(item)
	var key := '[%d.%s]' % [item, Registry.itemName(item)]
	if not res or not res.useScript:
		_error('useItem: %s não tem useScript.' % key)
		return false
	var commands := _commandsOf(res.useScript)
	if commands.is_empty():
		_error("useItem: o useScript de %s tem erro: %s" % [key, check(res.useScript)])
		return false
	var base := Commands.new(player, item)
	for e: Expression in commands:
		e.execute([Registry.items], base, false)
		if e.has_execute_failed():
			_error("useItem: o useScript de %s ('%s') falhou: %s" % [key, res.useScript, e.get_error_text()])
			return false
	return player.delItem(item)

## Os comandos lidos de `text` (vazio se há erro: ver check()).
static func _commandsOf(text: String) -> Array:
	if text in _parsed: return _parsed[text]
	var out: Array = []
	if check(text).is_empty():
		for part in splitCommands(text):
			var e := Expression.new()
			e.parse(part, [ITEM_INPUT])
			out.append(e)
	_parsed[text] = out
	return out

## Confere um texto de useScript: '' se está certo, senão o erro. Cada parte
## deve ser a chamada de um comando de Commands, e os itens (Item.x) devem
## existir em `itemKeys` (nome → id; padrão: o Registry.items). Não roda nada.
static func check(text: String, itemKeys: Dictionary = Registry.items) -> String:
	var parts := splitCommands(text)
	if parts.is_empty(): return 'nenhum comando'
	for part in parts:
		var m := _callPattern.search(part)
		if not m or not part.ends_with(')'):
			return "'%s' não é a chamada de um comando (ex.: itemHeal(15, 0))" % part
		var cmd := m.get_string(1)
		if cmd not in commandNames():
			return "comando '%s' não existe (existem: %s)" % [cmd, ', '.join(commandNames())]
		var e := Expression.new()
		if e.parse(part, [ITEM_INPUT]) != OK:
			return "'%s': %s" % [part, e.get_error_text()]
		for im in _itemPattern.search_all(part):
			if not itemKeys.has(im.get_string(1)):
				return "'%s': o item %s.%s não existe" % [part, ITEM_INPUT, im.get_string(1)]
	return ''

## Os nomes dos comandos (as funções públicas de Commands).
static func commandNames() -> PackedStringArray:
	if _commandNames.is_empty():
		for m in (Commands as Script).get_script_method_list():
			var n: String = m.name
			if not n.begins_with('_') and n not in _commandNames: _commandNames.append(n)
	return _commandNames

## Separa os comandos pelo ";" (fora de texto entre aspas), sem as partes vazias.
static func splitCommands(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var start := 0
	var quote := ''
	var i := 0
	while i < text.length():
		var ch := text[i]
		if quote:
			if ch == '\\': i += 1
			elif ch == quote: quote = ''
		elif ch == '"' or ch == "'": quote = ch
		elif ch == ';':
			out.append(text.substr(start, i - start))
			start = i + 1
		i += 1
	out.append(text.substr(start))
	var clean := PackedStringArray()
	for part in out:
		part = part.strip_edges()
		if part: clean.append(part)
	return clean

static func _error(msg: String) -> void:
	var where := ScriptRes.scriptLocation()
	ManaLog.error('%s%s' % [msg, '\n    em ' + where if where else ''])
