class_name MobRes extends Resource
## Uma classe de monstro: uma linha do mob_db do eAthena. O jogo lê a tabela
## (readRows) e a entrega pelo Registry.setupMobs (docs/combate.md).

## Os bits do mode.
enum Mode { CAN_MOVE = 1, AGGRESSIVE = 4, PLANT = 0x40, CAN_ATTACK = 0x80 }

## Os limites da chance de drop, em centésimos de % (o item_drop_*_min/max do
## battle_athena.conf do TMW-BR).
const DROP_MIN := 1
const DROP_MAX := 10000

## As colunas numéricas do mob_db, e o nome das que mudam aqui.
const INT_COLUMNS: Array[String] = ['id', 'level', 'hp', 'exp', 'range1', 'atk1', 'atk2', 'def',
	'mdef', 'str', 'agi', 'vit', 'int', 'dex', 'luk', 'element', 'mode', 'speed', 'adelay', 'amotion',
	'dmotion', 'mutationCount', 'mutationStrength']
const RENAMED := {'range1': 'attackRange', 'str': 'strength', 'agi': 'agility', 'vit': 'vitality',
	'int': 'intelligence', 'dex': 'dexterity', 'luk': 'luck'}

@export var id: int
@export var name: String
@export var level: int
@export var hp: int
## 0 = a calculada pelo generateExp (ver afterRead).
@export var exp: int
## O range1.
@export var attackRange: int
@export var atk1: int
@export var atk2: int
@export var def: int
@export var mdef: int
@export var strength: int
@export var agility: int
@export var vitality: int
@export var intelligence: int
@export var dexterity: int
@export var luck: int
@export var element: int
@export var mode: int
## Milissegundos por tile.
@export var speed: int
@export var adelay: int
@export var amotion: int
@export var dmotion: int
@export var mutationCount: int
@export var mutationStrength: int
## [[item, chance em centésimos de %], ...]
@export var drops: Array = []

## As linhas da tabela (coluna → texto) como a tabela do Registry.setupMobs.
static func readRows(rows: Array[Dictionary]) -> Dictionary[int, MobRes]:
	var mobs: Dictionary[int, MobRes] = {}
	for row in rows:
		var res := MobRes.new()
		res.read(row)
		mobs[res.id] = res
	return mobs

## Preenche com uma linha da tabela, com as colunas do mob_db e drop1Id/drop1Per
## até drop8Id/drop8Per, e chama o afterRead.
func read(row: Dictionary) -> void:
	name = str(row.get('name', ''))
	for column in INT_COLUMNS:
		set(RENAMED.get(column, column), int(row.get(column, '')))
	drops = []
	for n in range(1, 9):
		drops.append([int(row.get('drop%dId' % n, '')), int(row.get('drop%dPer' % n, ''))])
	afterRead()

## O que o mob_readdb acerta ao ler: a exp 0 vira a calculada, a chance de
## drop fica nos limites, e o drop de item 0 sai. Chame depois de preencher.
func afterRead() -> void:
	if exp == 0: exp = generateExp()
	var out := []
	for drop: Array in drops:
		if drop[0] > 0: out.append([drop[0], clampi(drop[1], DROP_MIN, DROP_MAX)])
	drops = out

## O mob_gen_exp do eAthena.
func generateExp() -> int:
	if hp <= 1: return 1
	var modDef := 100.0 - def
	if modDef == 0: modDef = 1
	var effectiveHp := ((50 - luck) * hp / 50.0) + (2 * luck * hp / modDef)
	var attack := (atk1 + atk2 + strength / 3.0 + dexterity / 2.0 + luck) * (1872.0 / maxi(adelay, 1)) / 4
	var dodge := pow(level + agility + luck / 2.0, 4.0 / 3.0)
	# divisão de inteiros no original
	@warning_ignore("integer_division")
	var chase := (3 + attackRange) * (mode % 2) * 1000 / maxi(speed, 1)
	var aggression := 10.0 / 9.0 if mode & Mode.AGGRESSIVE else 1.0
	var xp := floori(effectiveHp * pow(sqrt(attack) + sqrt(dodge) + sqrt(chase) + 55, 3) * aggression / 2000000.0)
	return maxi(xp, 1)
