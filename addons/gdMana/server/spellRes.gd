## Uma magia: o SPELL do magic.conf do tmwAthena, numa linha da tabela de
## magias do jogo. O gdMana não conhece classes: a magia cita uma skill, e o
## nível dela é o `lv` das fórmulas (mana, recarga, alcance, requisito), que a
## Expression da Godot lê. O efeito são comandos, como o useScript dos itens.
## O jogo lê a tabela (read) e entrega as magias (setup). Ver docs/gdmana.md, "Magias".
class_name SpellRes extends Resource

## Em quem a magia é lançada.
enum Target {
	NONE, ## sem alvo: age no lançador ou em volta dele
	PLAYER, ## um jogador, que pode ser o lançador
	OTHER_PLAYER, ## outro jogador
	MOB, ## um monstro
	BEING, ## um jogador ou um monstro
}

## Por que a magia não sai (checkCast).
enum Fail {
	OK,
	SKILL, ## o nível da skill não chega ao `level`
	CATALYST, ## falta um item dos `catalysts`
	COMPONENT, ## falta um item dos `components`
	MANA, ## a mana não paga o custo
	REQUIRE, ## o `require` deu falso
}

## O que as fórmulas enxergam, além dos enums Item e Skill do jogo:
##   caster.maxSp / lv
##   skill(Skill.trades) >= 1
class Context extends RefCounted:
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
## Os comandos do efeito, separados por ";". Por enquanto só se confere se
## eles se leem: os comandos virão com o lançamento.
var effect := ''

var _parsed: Dictionary[String, Expression] = {}

# --- Leitura -----------------------------------------------------------------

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
## acha o nome errado e o tipo errado já ao ler a tabela.
func _checkFormulas() -> String:
	_parsed.clear()
	for column in FORMULAS:
		var text: String = get(column)
		if not text: continue
		var e := Expression.new()
		if e.parse(text, INPUTS): return "%s: '%s': %s" % [column, text, e.get_error_text()]
		_parsed[column] = e
	for part in ItemUse.splitCommands(effect):
		var e := Expression.new()
		if e.parse(part, INPUTS): return "effect: '%s': %s" % [part, e.get_error_text()]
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

## Se o lançador pode lançar a magia agora: o nível, os itens, a mana e o
## requisito. O alvo, o alcance e a recarga são conferidos no lançamento.
func checkCast(caster: PlayerServer) -> Fail:
	if levelOf(caster) < level: return Fail.SKILL
	for item in catalysts:
		if caster.items.get(item, 0) < catalysts[item]: return Fail.CATALYST
	for item in components:
		if caster.items.get(item, 0) < components[item]: return Fail.COMPONENT
	if caster.sp < manaCost(caster): return Fail.MANA
	if require and _run('require', caster, false) != true: return Fail.REQUIRE
	return Fail.OK

func _run(column: String, caster: PlayerServer, default: Variant) -> Variant:
	var e: Expression = _parsed.get(column)
	if not e: return default
	var value: Variant = e.execute([Registry.items, Registry.skills], Context.new(caster, levelOf(caster)), false)
	if e.has_execute_failed():
		push_error("SpellRes: %s de '%s' ('%s') falhou: %s" % [column, key, get(column), e.get_error_text()])
		return default
	return value

# --- As magias do jogo ---------------------------------------------------------

static var _byKey: Dictionary[String, SpellRes] = {}
static var _byWord: Dictionary[String, SpellRes] = {}

## Entrega as magias do jogo, já lidas pelo read. Key ou word repetida é erro,
## e a repetida fica de fora.
static func setup(spells: Array[SpellRes]) -> void:
	_byKey.clear()
	_byWord.clear()
	for spell in spells:
		if spell.key in _byKey or spell.word in _byWord:
			push_error("SpellRes.setup: a magia '%s' (%s) repete a key ou a word de outra." % [spell.key, spell.word])
			continue
		_byKey[spell.key] = spell
		_byWord[spell.word] = spell

## A magia pela key (null se não existe).
static func find(spellKey: String) -> SpellRes:
	return _byKey.get(spellKey)

## A magia pela palavra dita (null se não existe).
static func byWord(spellWord: String) -> SpellRes:
	return _byWord.get(spellWord)

## Todas, na ordem da tabela.
static func all() -> Array[SpellRes]:
	var out: Array[SpellRes] = []
	out.assign(_byKey.values())
	return out
