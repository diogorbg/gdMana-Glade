@tool
class_name GameDb extends Node

## Os itens que se usam por um script (ITEM_*, um NPC sem mapa, em
## server-data/npcs/items/): os que conversam, esperam ou decidem. Os outros se
## usam pelos comandos do useScript, no items.tsv (ex.: itemHeal(15, 0)).
## É var, e não const: o nome de uma classe global não conta como constante.
var useScripts: Dictionary[Enums.Item, Script] = {
	Enums.Item.croconut: ITEM_Croconut,
	Enums.Item.elixirSabedoria: ITEM_ElixirSabedoria,
}

# Entrega ao gdMana os enums e a tabela de itens do jogo, os monstros, as
# magias, os scripts de uso, as tabelas de nível e as traduções dos scripts. É um autoload, então roda
# antes de qualquer mapa ou NPC.
func _init() -> void:
	Registry.setup(Enums.Quest, Enums.Item, ItemTable.ITEMS)
	Registry.setupSkills(Enums.Skill)
	Registry.setupEffects(Enums.Effect)
	# o TsvTable não é @tool: no editor, só um placeholder
	if not Engine.is_editor_hint():
		Registry.setupSkills(Enums.Skill, _loadSkillLevels(SKILL_DB))
		Registry.setupMobs(_loadMobs(MOB_DB))
		Spell.setup(_loadSpells(SPELL_DB))
	ItemUse.setup(useScripts)
	Registry.declareVar(ITEM_ElixirSabedoria.EXP_VAR, Registry.VarScope.OWNER, 0, 0)
	Mob.setupReward(_recompensa)
	# a exp de cada nível e os pontos de atributo, os do TMW-BR (db/ do eAthena)
	PlayerServer.setupLevels('res://server-data/db/exp.txt', 'res://server-data/db/statpoint.txt')
	# As falas dos NPCs (server-data/locale) e, para o getItemName(), os nomes dos
	# itens (locale, o .po do projeto).
	ScriptLang.setup(['res://server-data/locale', 'res://locale'])
	# os textos do page()
	ScriptPage.setup(['res://server-data/pages'])

## O que cada jogador ganha pela morte de um monstro (docs/combate.md,
## "Recompensa"): a exp do nível, dobrada enquanto dura o Elixir da Sabedoria.
func _recompensa(p: PlayerServer, mob: Mob, share: float) -> void:
	var ganho := mob.expFor(share)
	if p.getVar(ITEM_ElixirSabedoria.EXP_VAR) > 0:
		p.runEvent(ItemUse.scriptOf(Enums.Item.elixirSabedoria), &'_onExp', [ganho])
	else:
		p.getExp(ganho)

const MOB_DB := 'res://server-data/db/mobs.tsv'
## As colunas do mobs.tsv com outro nome no MobRes (as outras têm o mesmo).
const MOB_COLUMNS := {'range1': 'attackRange', 'str': 'strength', 'agi': 'agility', 'vit': 'vitality',
	'int': 'intelligence', 'dex': 'dexterity', 'luk': 'luck'}
const MOB_FIELDS: Array[String] = ['id', 'level', 'hp', 'exp', 'range1', 'atk1', 'atk2', 'def',
	'mdef', 'str', 'agi', 'vit', 'int', 'dex', 'luk', 'element', 'mode', 'speed', 'adelay', 'amotion',
	'dmotion', 'mutationCount', 'mutationStrength']

## O mobs.tsv (um TsvTable, do tsvEditor) como a tabela do Registry.setupMobs.
func _loadMobs(path: String) -> Dictionary[int, MobRes]:
	var mobs: Dictionary[int, MobRes] = {}
	var table := load(path) as TsvTable
	if table == null:
		push_error('db: tabela de monstros não encontrada (importada como Tabela TSV?): %s' % path)
		return mobs
	for i in table.rows.size():
		var res := MobRes.new()
		res.name = table.value(i, 'name')
		for column in MOB_FIELDS:
			res.set(MOB_COLUMNS.get(column, column), int(table.value(i, column)))
		for n in range(1, 9):
			res.drops.append([int(table.value(i, 'drop%dId' % n)), int(table.value(i, 'drop%dPer' % n))])
		res.afterRead()
		mobs[res.id] = res
	return mobs

const SKILL_DB := 'res://server-data/db/skills.tsv'

## O maxLevel do skills.tsv (id → nível), para o Registry.setupSkills. O
## vazio fica de fora (sem limite).
func _loadSkillLevels(path: String) -> Dictionary[int, int]:
	var levels: Dictionary[int, int] = {}
	var table := load(path) as TsvTable
	if table == null:
		push_error('db: tabela de skills não encontrada (importada como Tabela TSV?): %s' % path)
		return levels
	for i in table.rows.size():
		var text := table.value(i, 'maxLevel').strip_edges()
		if not text: continue
		if not text.is_valid_int() or int(text) < 1:
			push_error("%s, skill %s: maxLevel '%s' não é um número maior que 0" % [path.get_file(), table.value(i, 'key'), text])
			continue
		levels[int(table.value(i, 'id'))] = int(text)
	return levels

const SPELL_DB := 'res://server-data/db/spells.tsv'

## O spells.tsv (um TsvTable) como as magias do Spell.setup. A linha com
## erro fica de fora, com o erro no Output.
func _loadSpells(path: String) -> Array[Spell]:
	var spells: Array[Spell] = []
	var table := load(path) as TsvTable
	if table == null:
		push_error('db: tabela de magias não encontrada (importada como Tabela TSV?): %s' % path)
		return spells
	for i in table.rows.size():
		var row := {}
		for c in table.header.size():
			row[table.header[c]] = table.rows[i][c] if c < table.rows[i].size() else ''
		var spell := Spell.new()
		var err := spell.read(row)
		if err: push_error('%s, magia %s: %s' % [path.get_file(), row.get('key', '#%d' % (i + 1)), err])
		else: spells.append(spell)
	return spells

func listItems(items: Array[Enums.Item] = []) -> void:
	#print(TranslationServer.get_tool_locale())
	#print(tr('Gold'))
	if (not items.is_empty()):
		for id in items:
			var iName = Enums.Item.find_key(id)
			var item = ItemTable.ITEMS.get(id) as ItemRes
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s'" % [id, iName, tr(item.name)])
	else:
		for id in ItemTable.ITEMS:
			var iName = Enums.Item.find_key(id)
			var item = ItemTable.ITEMS.get(id) as ItemRes
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s'" % [id, iName, tr(item.name)])

func getItem(item: Enums.Item) -> ItemRes:
	return ItemTable.ITEMS.get(item)

func getItemId(item: ItemRes) -> Enums.Item:
	return ItemTable.ITEMS.find_key(item)

func getItemTag(item: Enums.Item) -> String:
	var iName = Enums.Item.find_key(item)
	return '[item=%d.%s]' % [item, iName]
