class_name MobRes extends Resource
## Uma classe de monstro: uma linha do mob_db do eAthena. O jogo monta a tabela
## e a entrega pelo Registry.setupMobs (docs/combate.md).

## Os bits do mode.
enum Mode { CAN_MOVE = 1, AGGRESSIVE = 4, PLANT = 0x40, CAN_ATTACK = 0x80 }

## Os limites da chance de drop, em centésimos de % (o item_drop_*_min/max do
## battle_athena.conf do TMW-BR).
const DROP_MIN := 1
const DROP_MAX := 10000

@export var id: int
@export var name: String
@export var level: int
@export var hp: int
## 0 = a calculada pelo generateExp (ver afterRead).
@export var exp: int
@export var jobExp: int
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
