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
## Nome de cada skill (id → nome, sem tradução).
static var skillNames: Dictionary = {}
## A skill de que cada uma depende (id → id). A que não está aqui não depende.
static var skillRequires: Dictionary = {}
## Os atributos mínimos de cada skill (id → Expression que dá
## {PlayerSession.Stat: valor} pelo nível lv). Leia com skillStatsAt. A que
## não está aqui não pede nenhum.
static var skillStats: Dictionary = {}
## O nível com que o personagem novo começa em cada skill (id → nível): o
## padrão do PlayerServer.skills. O save carregado vem por cima.
static var skillStart: Dictionary[int, int] = {}
## Enum de efeitos com duração do jogo (nome → id; os SC_* do eAthena). O
## gdMana só guarda o valor e o tempo de cada um.
static var effects: Dictionary = {}
## Os canais de chat que chegam a todos os mapas (o #world do ML). O jogo pode trocar.
static var chatChannels: Array[String] = ['#world']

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
		ManaLog.error('Registry.declareVar: %s precisa de um padrão int ou String, e não %s.' % [varName, type_string(typeof(defaultValue))])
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

## O enum de skills e, das linhas da tabela do jogo (colunas id, name,
## maxLevel, requires, stats e start), o nome, o nível máximo, a skill de que
## cada uma depende (o key dela), os atributos mínimos ({INT: 10, VIT: 20}, que
## podem usar o nível: {INT: 5 + 5 * lv}) e o nível do personagem novo. O
## maxLevel vazio é sem limite.
static func setupSkills(skillEnum: Dictionary, rows: Array[Dictionary] = []) -> void:
	skills = skillEnum
	skillMaxLevels = {}
	skillNames = {}
	skillRequires = {}
	skillStats = {}
	skillStart = {}
	for row in rows:
		var id := int(row.get('id'))
		var key: Variant = row.get('key', id)
		if row.get('name', ''): skillNames[id] = str(row.name)
		var requires := str(row.get('requires', '')).strip_edges()
		if requires and requires not in skills:
			ManaLog.error("Registry.setupSkills, skill %s: requires '%s' não é uma skill" % [key, requires])
		elif requires:
			skillRequires[id] = skills[requires]
		var text := str(row.get('maxLevel', '')).strip_edges()
		if text and (not text.is_valid_int() or int(text) < 1):
			ManaLog.error("Registry.setupSkills, skill %s: maxLevel '%s' não é um número maior que 0" % [key, text])
		elif text:
			skillMaxLevels[id] = int(text)
		var stats := str(row.get('stats', '')).strip_edges()
		if stats:
			var parsed: Variant = readStats(stats, skillMaxLevels.get(id, 1))
			if parsed is String: ManaLog.error('Registry.setupSkills, skill %s: stats %s' % [key, parsed])
			else: skillStats[id] = parsed
		var start := str(row.get('start', '')).strip_edges()
		if start and (not start.is_valid_int() or int(start) < 0 or skillMaxLevels.get(id, int(start)) < int(start)):
			ManaLog.error("Registry.setupSkills, skill %s: start '%s' não é um nível de 0 ao máximo" % [key, start])
		elif int(start):
			skillStart[id] = int(start)

## Lê os atributos mínimos no formato {INT: 10, VIT: 20} (os nomes do
## PlayerSession.PARAMS), que pode usar o nível (lv): {INT: 5 + 5 * lv}.
## Confere os níveis 1 a [param levels]. Devolve a Expression (a do
## skillStats) ou o erro (String).
static func readStats(text: String, levels := 1) -> Variant:
	var e := Expression.new()
	if e.parse(text, _statNames()): return "'%s': %s" % [text, e.get_error_text()]
	for lv in range(1, levels + 1):
		var value: Variant = _runStats(e, lv)
		if value is String: return "'%s': %s" % [text, value]
	return e

## Os atributos mínimos da skill no nível [param lv] (Stat → valor; {} = nenhum).
static func skillStatsAt(skill: int, lv: int) -> Dictionary:
	if skill not in skillStats: return {}
	var value: Variant = _runStats(skillStats[skill], lv)
	return value if value is Dictionary else {}

static func _statNames() -> PackedStringArray:
	var names := PackedStringArray()
	for stat in PlayerSession.PARAMS: names.append(PlayerSession.Stat.find_key(stat))
	names.append('lv')
	return names

## Dictionary[int, int] (Stat → valor) ou o erro (String).
static func _runStats(e: Expression, lv: int) -> Variant:
	var inputs := []
	inputs.assign(PlayerSession.PARAMS)
	inputs.append(lv)
	var value: Variant = e.execute(inputs, null, false)
	if e.has_execute_failed() or value is not Dictionary:
		return "não é um {INT: 10, VIT: 20} com %s (lv %d)" % [', '.join(_statNames()), lv]
	var out: Dictionary[int, int] = {}
	for stat: Variant in value:
		if stat not in PlayerSession.PARAMS or value[stat] is not int or value[stat] < 1:
			return '%s: %s não é um atributo com valor maior que 0 (lv %d)' % [stat, value[stat], lv]
		out[stat] = value[stat]
	return out

static func setupEffects(effectEnum: Dictionary) -> void:
	effects = effectEnum

## Nível máximo da skill (0 = sem limite).
static func skillMaxLevel(skill: int) -> int:
	return skillMaxLevels.get(skill, 0)

## A skill [param root] e as que dependem dela, direta ou indiretamente, na
## ordem da árvore (ex.: as skills de uma classe).
static func skillTree(root: int) -> Array[int]:
	var out: Array[int] = [root]
	var i := 0
	while i < out.size():
		for skill: int in skillRequires:
			if skillRequires[skill] == out[i] and skill not in out: out.append(skill)
		i += 1
	return out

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
