## Registro do jogo. O gdMana não conhece os enums nem a tabela de itens do
## jogo: quests e itens são só ids (int). O jogo preenche isto uma vez, ao
## iniciar (ex.: no _init de um autoload), com Registry.setup().
@abstract class_name Registry extends RefCounted

## Enum de quests do jogo (nome → id). Um enum da GDScript é um Dictionary.
static var quests: Dictionary = {}
## Enum de itens do jogo (nome → id).
static var items: Dictionary = {}
## Dados de cada item (id → ItemRes).
static var itemData: Dictionary = {}
## Dados de cada classe de monstro (id → MobRes).
static var mobData: Dictionary = {}
## Enum de skills do jogo (nome → id). O gdMana só guarda o nível de cada uma:
## o sentido (classe, escola de magia, profissão) é do jogo.
static var skills: Dictionary = {}
## Nível máximo de cada skill (id → nível). A que não está aqui não tem limite.
static var skillMaxLevels: Dictionary = {}
## Enum de efeitos com duração do jogo (nome → id; os SC_* do eAthena). O
## gdMana só guarda o valor e o tempo de cada um.
static var effects: Dictionary = {}

## Quem vê a variável do jogador: só o servidor, o dono (o cliente dele) ou
## também quem está perto.
enum VarScope { SERVER, OWNER, PUBLIC }

## A declaração de uma variável do jogador (ver declareVar).
class VarDef:
	var scope: int
	## O valor de quem nunca a mudou. O tipo dele (int ou String) é o da variável.
	var defaultValue: Variant
	## Os limites do int (null = sem limite).
	var minValue: Variant
	var maxValue: Variant

	@warning_ignore("shadowed_variable")
	func _init(scope: int, defaultValue: Variant, minValue: Variant = null, maxValue: Variant = null) -> void:
		self.scope = scope
		self.defaultValue = defaultValue
		self.minValue = minValue
		self.maxValue = maxValue

## As variáveis do jogador (nome → VarDef). A aparência é do gdMana, porque o
## cliente a mostra e o servidor do TMW a manda; o jogo acrescenta as dele com
## o declareVar (a profissão, se tiver, com os nomes do PlayerSession).
static var playerVars: Dictionary[String, VarDef] = {
	PlayerSession.LOOK_VARS[PlayerSession.Look.HAIR]: VarDef.new(VarScope.PUBLIC, 2, 0),
	PlayerSession.LOOK_VARS[PlayerSession.Look.HAIR_COLOR]: VarDef.new(VarScope.PUBLIC, 0, 0),
}

## Declara (ou redeclara) uma variável do jogador: [param defaultValue] dá o
## tipo (int ou String), e os limites valem só para o int.
##   Registry.declareVar('casado', Registry.VarScope.PUBLIC, 0, 0, 1)
static func declareVar(varName: String, scope: VarScope, defaultValue: Variant = 0,
		minValue: Variant = null, maxValue: Variant = null) -> void:
	if not (defaultValue is int or defaultValue is String):
		push_error('Registry.declareVar: %s precisa de um padrão int ou String, e não %s.' % [varName, type_string(typeof(defaultValue))])
		return
	playerVars[varName] = VarDef.new(scope, defaultValue, minValue, maxValue)

## A declaração da variável (null se não existe).
static func varDef(varName: String) -> VarDef:
	return playerVars.get(varName)

static func setup(questEnum: Dictionary, itemEnum: Dictionary, itemTable: Dictionary) -> void:
	quests = questEnum
	items = itemEnum
	itemData = itemTable

static func setupMobs(mobTable: Dictionary) -> void:
	mobData = mobTable

## O enum de skills e, das linhas da tabela do jogo (colunas id e maxLevel),
## o nível máximo de cada uma. O maxLevel vazio é sem limite.
static func setupSkills(skillEnum: Dictionary, rows: Array[Dictionary] = []) -> void:
	skills = skillEnum
	skillMaxLevels = {}
	for row in rows:
		var text := str(row.get('maxLevel', '')).strip_edges()
		if not text: continue
		if not text.is_valid_int() or int(text) < 1:
			push_error("Registry.setupSkills, skill %s: maxLevel '%s' não é um número maior que 0" % [row.get('key', row.get('id')), text])
			continue
		skillMaxLevels[int(row.get('id'))] = int(text)

static func setupEffects(effectEnum: Dictionary) -> void:
	effects = effectEnum

## Nível máximo da skill (0 = sem limite).
static func skillMaxLevel(skill: int) -> int:
	return skillMaxLevels.get(skill, 0)

## Dados da classe de monstro (null se não está na tabela).
static func getMob(mobClass: int) -> MobRes:
	return mobData.get(mobClass) as MobRes

## Nome da quest no enum do jogo ('' se não existe).
static func questName(quest: Variant) -> String:
	var k: Variant = quests.find_key(quest) if quest is int else null
	return String(k) if k != null else ''

## Nome do item no enum do jogo ('' se não existe).
static func itemName(item: Variant) -> String:
	var k: Variant = items.find_key(item) if item is int else null
	return String(k) if k != null else ''

## Nome da skill no enum do jogo ('' se não existe).
static func skillName(skill: Variant) -> String:
	var k: Variant = skills.find_key(skill) if skill is int else null
	return String(k) if k != null else ''

## Nome do efeito no enum do jogo ('' se não existe).
static func effectName(effect: Variant) -> String:
	var k: Variant = effects.find_key(effect) if effect is int else null
	return String(k) if k != null else ''

## Dados do item (null se não está na tabela).
static func getItem(item: int) -> ItemRes:
	return itemData.get(item) as ItemRes

## Dica para as mensagens de erro quando o jogo esqueceu o setup().
static func setupHint() -> String:
	return ' (Registry vazio: o jogo precisa chamar Registry.setup())' if items.is_empty() and quests.is_empty() else ''
