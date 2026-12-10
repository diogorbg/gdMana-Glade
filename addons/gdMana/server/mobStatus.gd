class_name MobStatus extends RefCounted
## O status de um monstro vivo (o mob_data do eAthena do TMW-BR): os atributos
## da classe com as mutações sorteadas ao nascer, a vida e os battle_get_* de
## monstro. Os nomes são os do PlayerServer, para o Battle tratar os dois igual.

## Os atributos que a mutação muda (o mob_stat do eAthena), na ordem de lá.
enum Stat { LV, MAX_HP, STR, AGI, VIT, INT, DEX, LUK, ATK1, ATK2, ADELAY, DEF, MDEF, SPEED }

## As tabelas da mutação, por Stat: o mutation_value, o mutation_scale e o
## mutation_base (-1 = nenhum) do mob.c.
const MUTATION_VALUE: Array[int] = [2, 3, 1, 2, 1, 0, 2, 2, 1, 1, 2, 2, 2, 2]
const MUTATION_SCALE: Array[int] = [16, 256, 32, 48, 48, 48, 48, 64, 48, 48, 80, 48, 48, 80]
const MUTATION_BASE: Array[int] = [30, -1, 20, 20, 20, 20, 20, 20, -1, -1, -1, -1, 20, -1]
## O bônus de exp sem mutação: 1024 = 100%.
const XP_BONUS_BASE := 1024
## O monster_max_aspd do TMW-BR, em ms: o adelay não fica abaixo do dobro.
const MIN_ASPD := 10

var res: MobRes
## Depois da mutação, por Stat.
var stats := PackedInt32Array()
var xpBonus := XP_BONUS_BASE
var hp := 0
## Quanto dano cada jogador causou (o dmglog), pelo get_instance_id(): divide a
## exp. Pelo id porque iterar um Dictionary tipado com uma chave já liberada
## (quem saiu do jogo) falha no meio.
var damageLog: Dictionary[int, int] = {}
## Quanto dano cada servo causou (o MDLF_HOMUN do Hercules), pelo id como no
## damageLog, onde ele também está pelo dono (ver Mob.setupServantReward).
var servantLog: Dictionary[int, int] = {}

var level: int: get = _lv
var maxHp: int: get = _maxHp
var strength: int: get = _str
var agility: int: get = _agi
var vitality: int: get = _vit
var intelligence: int: get = _int
var dexterity: int: get = _dex
var luck: int: get = _luk
var atk1: int: get = _atk1
var atk2: int: get = _atk2
var def: int: get = _def
var mdef: int: get = _mdef
## Milissegundos por tile.
var speed: int: get = _speed

var attackRange := 1
var amotion := 0
var dmotion := 0
var mode := 0
var element := 0

var hit := 1
var flee := 1
var flee2 := 1
var critical := 1
var baseAtk := 1
var def2 := 1
var mdef2 := 0
var adelay := 0

@warning_ignore_start("integer_division")

## O mob_init do eAthena: as mutações sorteadas e a vida cheia.
func _init(mobRes: MobRes) -> void:
	res = mobRes
	stats.resize(Stat.size())
	for s in Stat.size():
		# unsigned short no original: passa de 65535 e dá a volta, como lá
		stats[s] = baseStat(s) & 0xFFFF
	attackRange = res.attackRange
	amotion = maxi(res.amotion, MIN_ASPD)
	dmotion = res.dmotion
	mode = res.mode
	element = res.element
	for _i in res.mutationCount:
		# o sorteio passa um do último, que vira mais uma chance para a vida
		var s := randi() % (Stat.size() + 1)
		if s >= Stat.size(): s = Stat.MAX_HP
		var power := ((_mrand(res.mutationStrength >> 1) + _mrand(res.mutationStrength >> 1) + 2) * MUTATION_SCALE[s]) / 100
		if randi() % 2 == 0: power = -power
		_mutate(s, maxi(power, -240))
	if not stats[Stat.SPEED]: stats[Stat.SPEED] = res.speed
	recalc()
	hp = maxHp

## O atributo [param s] (um Stat) da classe, sem as mutações.
func baseStat(s: int) -> int:
	return baseOf(res, s)

## O atributo [param s] (um Stat) da classe [param mobRes], sem um monstro.
static func baseOf(mobRes: MobRes, s: int) -> int:
	match s:
		Stat.LV: return mobRes.level
		Stat.MAX_HP: return mobRes.hp
		Stat.STR: return mobRes.strength
		Stat.AGI: return mobRes.agility
		Stat.VIT: return mobRes.vitality
		Stat.INT: return mobRes.intelligence
		Stat.DEX: return mobRes.dexterity
		Stat.LUK: return mobRes.luck
		Stat.ATK1: return mobRes.atk1
		Stat.ATK2: return mobRes.atk2
		Stat.ADELAY: return mobRes.adelay
		Stat.DEF: return mobRes.def
		Stat.MDEF: return mobRes.mdef
		Stat.SPEED: return mobRes.speed
	return 0

## O mob_mutate do eAthena.
func _mutate(s: int, power: int) -> void:
	if power == 0: return
	var scale := MUTATION_SCALE[s]
	while power > scale:
		_mutate(s, scale)
		power -= scale
	while power < -scale:
		# assim no original: o passo fortalece em vez de enfraquecer (o TMW-BR não chega aqui)
		_mutate(s, scale)
		power += scale
	if power == 0: return
	# no adelay e no speed, menor é mais forte
	var sign_ := -1 if s == Stat.ADELAY or s == Stat.SPEED else 1
	var before := stats[s]
	var after := maxi(before + (before * sign_ * power) / 256, 0) & 0xFFFF
	var real := 0 if before == 0 else ((after - before) * 256) / before
	if MUTATION_BASE[s] != -1:
		var real2 := ((after - before) * 256) / MUTATION_BASE[s]
		if real < 0 and real2 > real: real = real2
		if real > 0 and real2 < real: real = real2
	stats[s] = after
	xpBonus = maxi(xpBonus + MUTATION_VALUE[s] * real * sign_, 1)
	if stats[Stat.ATK1] > stats[Stat.ATK2]:
		var swap := stats[Stat.ATK2]
		stats[Stat.ATK2] = stats[Stat.ATK1]
		stats[Stat.ATK1] = swap

## Os battle_get_* de monstro, sem os estados. Chame depois de mudar os stats
## (a vida não muda).
func recalc() -> void:
	hit = maxi(dexterity + level, 1)
	flee = maxi(agility + level, 1)
	flee2 = maxi(luck + 1, 1)
	critical = maxi(luck * 3 + 1, 1)
	var dstr := strength / 10
	baseAtk = maxi(dstr * dstr + strength, 1)
	def2 = maxi(vitality, 1)
	mdef2 = maxi(intelligence + (vitality >> 1), 0)
	adelay = maxi(stats[Stat.ADELAY], MIN_ASPD * 2)

@warning_ignore_restore("integer_division")

func isDead() -> bool: return hp <= 0

## O MRAND do eAthena (com n = 0, lá divide por zero).
static func _mrand(n: int) -> int: return randi() % n if n > 0 else 0

func _lv() -> int: return stats[Stat.LV]
func _maxHp() -> int: return stats[Stat.MAX_HP]
func _str() -> int: return stats[Stat.STR]
func _agi() -> int: return stats[Stat.AGI]
func _vit() -> int: return stats[Stat.VIT]
func _int() -> int: return stats[Stat.INT]
func _dex() -> int: return stats[Stat.DEX]
func _luk() -> int: return stats[Stat.LUK]
func _atk1() -> int: return stats[Stat.ATK1]
func _atk2() -> int: return stats[Stat.ATK2]
func _def() -> int: return stats[Stat.DEF]
func _mdef() -> int: return stats[Stat.MDEF]
func _speed() -> int: return stats[Stat.SPEED]
