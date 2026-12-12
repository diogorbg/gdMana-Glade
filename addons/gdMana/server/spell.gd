## Uma magia: o SPELL do magic.conf do tmwAthena, numa linha da tabela de
## magias do jogo. O gdMana não conhece classes: a magia cita uma skill, e o
## nível dela é o `lv` das fórmulas (mana, recarga, alcance, requisito), que a
## Expression da Godot lê. O efeito são comandos, como o useScript dos itens.
## O jogo lê a tabela (readRows) e entrega as magias (setup). Ver docs/gdmana.md, "Magias".
class_name Spell extends RefCounted

## Em quem a magia é lançada.
const Target = SpellInfo.Target

## Por que a magia não sai (checkCast e cast).
enum Fail {
	OK,
	SKILL, ## o nível da skill não chega ao `level`
	STATS, ## os atributos não chegam aos mínimos da skill (Registry.skillStats)
	CATALYST, ## falta um item dos `catalysts`
	COMPONENT, ## falta um item dos `components`
	MANA, ## a mana não paga o custo
	REQUIRE, ## o `require` deu falso
	TARGET, ## o alvo não serve (ex.: o próprio lançador, num otherPlayer)
	RANGE, ## o alvo está longe, ou noutro mapa
	DELAY, ## a recarga do lançador (castUntil) não passou
	EFFECT, ## o effect usa um comando que ainda não existe
}

## O que as fórmulas enxergam, além dos enums Item e Skill do jogo:
##   caster.maxSp / lv
##   skill(Skill.trades) >= 1
##   5 * MIN * lv
class Context extends RefCounted:
	## Os tempos (castTime, as durações do effect) são em ms.
	const SEC := 1000
	const MIN := 60 * SEC

	## Quem lança.
	var caster: PlayerServer
	## O nível da skill da magia no lançador.
	var lv: int

	@warning_ignore("shadowed_variable")
	func _init(caster: PlayerServer, lv: int) -> void:
		self.caster = caster
		self.lv = lv

	## O nível de uma skill do lançador (o skill(caster, X) do magic.conf).
	func skill(id: int) -> int:
		return caster.skills.get(id, 0)

## O que o effect enxerga: o Context, o alvo e os comandos (as funções públicas
## daqui que não são do Context).
##   instaHeal(target, target.maxHp, 0)
class Effect extends Context:
	## O alvo: um PlayerServer ou um Mob (null na magia sem alvo).
	var target: Node

	@warning_ignore("shadowed_variable")
	func _init(caster: PlayerServer, lv: int, target: Node) -> void:
		super(caster, lv)
		self.target = target

	## instaheal do magic.conf: soma `hp` à vida e `sp` à mana de `being`, de
	## uma vez. O morto não é curado.
	func instaHeal(being: PlayerServer, hp: int, sp: int) -> void:
		being.heal(hp, sp)

	## O montransform do Hercules: `being` toma a forma do monstro `mobClass`
	## (ver PlayerServer.monTransform).
	##   monTransform(caster, target.mobClass, 30000 * lv, caster.maxHp / 4)
	func monTransform(being: PlayerServer, mobClass: int, ms: int, hpLimit: int) -> void:
		being.monTransform(mobClass, ms, hpLimit)

	## O spawn do magic.conf, com o servo (MONSTER_ATTITUDE_SERVANT): [param
	## amount] monstros que lutam pelo lançador por [param ms] (ver Map.summon).
	##   spawn(1302, lv, 30000)
	func spawn(mobClass: int, amount: int, ms: int) -> void:
		var map := caster.get_parent() as Map
		if map: map.summon(caster, mobClass, ms, amount)

## As colunas com fórmula, na ordem em que o read as confere.
const FORMULAS: Array[String] = ['mana', 'castTime', 'range', 'require']
## Os nomes com que as fórmulas veem os enums do jogo.
const INPUTS: PackedStringArray = ['Item', 'Skill']

## O nome da magia na tabela.
var key := ''
## O que o jogador diz no chat para lançá-la (ex.: '#flame').
var word := ''
## A skill que dá a magia (id do Registry.skills).
var skill := 0
## O nível mínimo da skill.
var level := 1
var target := Target.NONE
## Itens que precisam estar no inventário e não se gastam (id → quantidade).
var catalysts: Dictionary[int, int] = {}
## Itens que se gastam a cada vez (id → quantidade).
var components: Dictionary[int, int] = {}
## Fórmulas (texto). Vazias: sem custo, sem recarga, sem limite de alcance,
## sem requisito.
var mana := ''
## A recarga em ms: o lançador espera isso para lançar outra (qualquer uma).
var castTime := ''
## Em tiles.
var range := ''
var require := ''
## Os comandos do efeito, separados por ";": as funções do Effect. O read só
## confere se eles se leem: o comando que ainda não existe impede o cast.
var effect := ''

var _parsed: Dictionary[String, Expression] = {}
var _effect: Array[Expression] = []
## O primeiro comando do effect que o Effect não tem ('' = todos existem).
var _missingCommand := ''

static var _commandNames: PackedStringArray = []
static var _callPattern := RegEx.create_from_string('^([A-Za-z_]\\w*)\\s*\\(')

# --- Leitura -----------------------------------------------------------------

## As magias das linhas da tabela, para o setup. A linha com erro fica de
## fora, com o erro no Output.
static func readRows(rows: Array[Dictionary]) -> Array[Spell]:
	var spells: Array[Spell] = []
	for i in rows.size():
		var spell := Spell.new()
		var err := spell.read(rows[i])
		if not err:
			spells.append(spell)
			continue
		var spellKey := _cell(rows[i], 'key')
		ManaLog.error('Spell, magia %s: %s' % [spellKey if spellKey else '#%d' % (i + 1), err])
	return spells

## Lê uma linha da tabela (coluna → texto). Devolve '' ou o erro. Precisa do
## Registry.setup e do setupSkills antes, para conferir os itens e as skills.
func read(row: Dictionary) -> String:
	key = _cell(row, 'key')
	word = _cell(row, 'word')
	if not key: return 'falta a key'
	if not word: return 'falta a word'
	if ' ' in word: return "a word '%s' tem espaço" % word
	var sName := _cell(row, 'skill')
	if sName not in Registry.skills:
		return "skill: '%s' não existe em Registry.skills" % sName
	skill = Registry.skills[sName]
	var lvText := _cell(row, 'level')
	if lvText and (not lvText.is_valid_int() or int(lvText) < 1):
		return "level: '%s' não é um número maior que 0" % lvText
	level = int(lvText) if lvText else 1
	var maxLevel := Registry.skillMaxLevel(skill)
	if maxLevel and level > maxLevel:
		return 'level: %d passa do máximo de %s (%d)' % [level, sName, maxLevel]
	var tName := _cell(row, 'target').to_snake_case().to_upper()
	if tName and tName not in Target:
		return "target: '%s' não existe (%s)" % [_cell(row, 'target'), ', '.join(_targetNames())]
	target = Target[tName] if tName else Target.NONE
	for column in ['catalysts', 'components']:
		var err := _readItems(column, _cell(row, column))
		if err: return '%s: %s' % [column, err]
	for column in FORMULAS:
		set(column, _cell(row, column))
	effect = _cell(row, 'effect')
	return _checkFormulas()

static func _cell(row: Dictionary, column: String) -> String:
	return str(row.get(column, '')).strip_edges()

static func _targetNames() -> PackedStringArray:
	var out := PackedStringArray()
	for n: String in Target: out.append(n.to_lower().to_camel_case())
	return out

## Os itens no formato do checkItems: {Item.x: 1, Item.y: 15}.
func _readItems(column: String, text: String) -> String:
	var dict: Dictionary[int, int] = catalysts if column == 'catalysts' else components
	dict.clear()
	if not text: return ''
	var e := Expression.new()
	if e.parse(text, INPUTS): return "'%s': %s" % [text, e.get_error_text()]
	var value: Variant = e.execute([Registry.items, Registry.skills], null, false)
	if e.has_execute_failed() or value is not Dictionary:
		return "'%s' não é um {Item.x: quantidade} com itens que existem" % text
	for item: Variant in value:
		var amount: Variant = value[item]
		if not Registry.itemName(item) or amount is not int or amount < 1:
			return "'%s': %s: %s não é um item com quantidade maior que 0" % [text, item, amount]
		dict[item] = amount
	return ''

## Lê as fórmulas e roda cada uma num jogador de teste, com o nível mínimo:
## acha o nome errado e o tipo errado já ao ler a tabela. O effect só é lido.
func _checkFormulas() -> String:
	_parsed.clear()
	_effect.clear()
	_missingCommand = ''
	for column in FORMULAS:
		var text: String = get(column)
		if not text: continue
		var e := Expression.new()
		if e.parse(text, INPUTS): return "%s: '%s': %s" % [column, text, e.get_error_text()]
		_parsed[column] = e
	for part in ItemUse.splitCommands(effect):
		var e := Expression.new()
		if e.parse(part, INPUTS): return "effect: '%s': %s" % [part, e.get_error_text()]
		_effect.append(e)
		var m := _callPattern.search(part)
		var cmd := m.get_string(1) if m else part
		if not _missingCommand and cmd not in commandNames(): _missingCommand = cmd
	var dummy := PlayerServer.new()
	var ctx := Context.new(dummy, level)
	var err := ''
	for column in _parsed:
		var value: Variant = _parsed[column].execute([Registry.items, Registry.skills], ctx, false)
		if _parsed[column].has_execute_failed():
			err = "%s: '%s': %s" % [column, get(column), _parsed[column].get_error_text()]
		elif column == 'require' and value is not bool:
			err = "require: '%s' não dá true nem false" % require
		elif column != 'require' and value is not int and value is not float:
			err = "%s: '%s' não dá um número" % [column, get(column)]
		if err: break
	dummy.free()
	return err

# --- Uso -----------------------------------------------------------------------

## O nível da skill da magia no lançador (0 = não tem).
func levelOf(caster: PlayerServer) -> int:
	return caster.skills.get(skill, 0)

## A mana que a magia gasta.
func manaCost(caster: PlayerServer) -> int:
	return maxi(0, int(_run('mana', caster, 0)))

## A recarga, em ms.
func castDelay(caster: PlayerServer) -> int:
	return maxi(0, int(_run('castTime', caster, 0)))

## O alcance, em tiles (-1 = sem limite).
func rangeOf(caster: PlayerServer) -> int:
	return int(_run('range', caster, -1)) if 'range' in _parsed else -1

## A magia como o cliente deste lançador a vê.
func infoFor(caster: PlayerServer) -> SpellInfo:
	var info := SpellInfo.new()
	info.word = word
	info.skill = skill
	info.target = target
	info.mana = manaCost(caster)
	info.castDelay = castDelay(caster)
	info.range = rangeOf(caster)
	return info

## Se todos os comandos do effect existem (senão, a magia nunca sai).
func isImplemented() -> bool: return not _missingCommand

## Se o lançador pode lançar a magia agora: o nível, os atributos, os itens,
## a mana e o requisito. O alvo, o alcance e a recarga são conferidos no lançamento.
func checkCast(caster: PlayerServer) -> Fail:
	if levelOf(caster) < level: return Fail.SKILL
	if not caster.hasSkillStats(skill): return Fail.STATS
	for item in catalysts:
		if caster.items.get(item, 0) < catalysts[item]: return Fail.CATALYST
	for item in components:
		if caster.items.get(item, 0) < components[item]: return Fail.COMPONENT
	if caster.sp < manaCost(caster): return Fail.MANA
	if require and _run('require', caster, false) != true: return Fail.REQUIRE
	return Fail.OK

## O lançamento (o spellguard_can_satisfy e o spell_execute do eAthena): o
## checkCast, o alvo, o alcance e a recarga; depois gasta os componentes e a
## mana, arma a recarga do lançador (castUntil) e roda o effect. `subject` é o
## alvo já achado, um PlayerServer ou um Mob (quem chama põe o lançador quando
## ninguém foi dito; é ignorado na magia sem alvo). Devolve por que não saiu
## (Fail.OK = saiu).
func cast(caster: PlayerServer, subject: Node) -> Fail:
	var fail := checkCast(caster)
	if fail: return fail
	var isMob := subject is Mob and not (subject as Mob).isDead()
	match target:
		Target.NONE:
			subject = null
		Target.PLAYER:
			if subject is not PlayerServer: return Fail.TARGET
		Target.OTHER_PLAYER:
			if subject is not PlayerServer or subject == caster: return Fail.TARGET
		Target.MOB:
			if not isMob: return Fail.TARGET
		Target.BEING:
			if subject is not PlayerServer and not isMob: return Fail.TARGET
	var maxRange := rangeOf(caster)
	if subject and maxRange >= 0 and (subject.get_parent() != caster.get_parent()
			or Map.distance(caster.cell, subject.get('cell')) > maxRange):
		return Fail.RANGE
	var now := Time.get_ticks_msec()
	if now < caster.castUntil: return Fail.DELAY
	if _missingCommand:
		ManaLog.error("Spell: o effect de '%s' usa '%s', que ainda não existe (existem: %s)." % [
			key, _missingCommand, ', '.join(commandNames())])
		return Fail.EFFECT
	var mana := manaCost(caster)
	caster.castUntil = now + castDelay(caster)
	for item in components: caster.delItem(item, components[item])
	caster.heal(0, -mana)
	var base := Effect.new(caster, levelOf(caster), subject)
	for e in _effect:
		e.execute([Registry.items, Registry.skills], base, false)
		if e.has_execute_failed():
			ManaLog.error("Spell: o effect de '%s' ('%s') falhou: %s" % [key, effect, e.get_error_text()])
			break
	return Fail.OK

## Os comandos do effect (as funções públicas do Effect que não são do Context).
static func commandNames() -> PackedStringArray:
	if _commandNames.is_empty():
		var ctx := PackedStringArray()
		for m in (Context as Script).get_script_method_list(): ctx.append(m.name)
		for m in (Effect as Script).get_script_method_list():
			var n: String = m.name
			if not n.begins_with('_') and n not in ctx and n not in _commandNames: _commandNames.append(n)
	return _commandNames

func _run(column: String, caster: PlayerServer, default: Variant) -> Variant:
	var e: Expression = _parsed.get(column)
	if not e: return default
	var value: Variant = e.execute([Registry.items, Registry.skills], Context.new(caster, levelOf(caster)), false)
	if e.has_execute_failed():
		ManaLog.error("Spell: %s de '%s' ('%s') falhou: %s" % [column, key, get(column), e.get_error_text()])
		return default
	return value

# --- As magias do jogo ---------------------------------------------------------

static var _byKey: Dictionary[String, Spell] = {}
static var _byWord: Dictionary[String, Spell] = {}

## Entrega as magias do jogo, já lidas pelo read. Key ou word repetida é erro,
## e a repetida fica de fora.
static func setup(spells: Array[Spell]) -> void:
	_byKey.clear()
	_byWord.clear()
	for spell in spells:
		if spell.key in _byKey or spell.word in _byWord:
			ManaLog.error("Spell.setup: a magia '%s' (%s) repete a key ou a word de outra." % [spell.key, spell.word])
			continue
		_byKey[spell.key] = spell
		_byWord[spell.word] = spell

## A magia pela key (null se não existe).
static func find(spellKey: String) -> Spell:
	return _byKey.get(spellKey)

## A magia pela palavra dita (null se não existe).
static func byWord(spellWord: String) -> Spell:
	return _byWord.get(spellWord)

## Todas, na ordem da tabela.
static func all() -> Array[Spell]:
	var out: Array[Spell] = []
	out.assign(_byKey.values())
	return out
