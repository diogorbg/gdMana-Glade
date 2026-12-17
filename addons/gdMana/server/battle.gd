@abstract class_name Battle extends RefCounted
## As contas do golpe normal do eAthena do TMW-BR (o battle.c), sem
## habilidades, estados, cartas nem refino (docs/combate.md).

## O resultado de um golpe (fica no shared/, porque o cliente também o lê).
const Hit = WorldChannel.Hit

## A penalidade de quem apanha de muitos (o agi_penaly e o vit_penaly do
## TMW-BR, tipo 1): do PENALTY_ATTACKERS-ésimo atacante em diante, cada um tira
## PENALTY_FLEE% da esquiva e PENALTY_DEF% da defesa e da vitalidade.
const PENALTY_ATTACKERS := 3
const PENALTY_FLEE := 10
const PENALTY_DEF := 5
## Quem conta para cada penalidade, pelo último golpe (o target_lv).
const COUNTS_FOR_FLEE: Array[Hit] = [Hit.NORMAL, Hit.CRITICAL, Hit.MISS]
const COUNTS_FOR_DEF: Array[Hit] = [Hit.NORMAL, Hit.CRITICAL]

## O ataque neutro contra o elemento Fantasma (8), por nível (o attr_fix.txt).
const NEUTRAL_VS_GHOST: Array[int] = [25, 25, 0, 0]
## O ItemRes.view do cajado, do arco e do katar.
const STAFF := 10
const BOW := 11
const KATAR := 16
## O cajado (regra do jogo) é lento e forte: o aspd, e o ataque antes da
## defesa, em %.
const STAFF_DELAY_RATE := 200
const STAFF_ATK_RATE := 150
## O bônus do ataque de longe: até 80/256 a mais, pela distância.
const DISTANCE_BONUS := 80

@warning_ignore_start("integer_division")

## O battle_calc_pc_weapon_attack: o golpe do jogador [param p] no monstro, a
## [param distance] tiles. [param others]: os outros atacantes do monstro, [os
## que contam para a esquiva, os que contam para a defesa]. Devolve
## {damage, hit (Hit)}.
static func playerAttack(p: PlayerServer, target: MobStatus, distance: int, others: Array[int] = [0, 0]) -> Dictionary:
	if p.weaponType == STAFF: return _staffAttack(p, target)
	var hitRate := p.hit - penalty(target.flee, others[0], PENALTY_FLEE, 1) + 80
	hitRate -= distance * (distance + 1)
	var damage := p.baseAtk
	if p.attackRange > 2:
		damage = (damage * (256 + (DISTANCE_BONUS * distance) / p.attackRange)) >> 8
	# o size_fix.txt não existe no TMW-BR: 100% para todos
	var atkMin := p.dexterity
	var weapon := Registry.getItem(p.equipment.get(ItemRes.Loc.WEAPON, 0))
	if weapon: atkMin = atkMin * (80 + weapon.wlv * 20) / 100
	var bow := p.weaponType == BOW
	if bow: atkMin = p.watk * mini(atkMin, p.watk) / 100
	var atkMax := p.watk
	if atkMin > atkMax and not bow: atkMin = atkMax
	# o battle_get_critical tira a sorte de novo, e a do monstro tira 3 por ponto
	var cri := p.critical - p.luck
	if p.weaponType == KATAR: cri <<= 1
	cri -= target.luck * 3
	var hit := Hit.NORMAL
	if randi() % 1000 < cri:
		damage += atkMax
		if bow: damage += p.arrowAtk
		hit = Hit.CRITICAL
	else:
		damage += atkMin + randi() % (atkMax - atkMin + 1) if atkMax > atkMin else atkMin
		if bow and p.arrowAtk > 0: damage += randi() % (p.arrowAtk + 1)
		damage = _defense(damage, target.def, target.def2, target.vitality, others[1])
	damage = maxi(damage, 1)
	if hit == Hit.NORMAL and randi() % 100 >= maxi(hitRate, 5):
		damage = 0
		hit = Hit.MISS
	damage = attrFix(damage, 0, target.element)
	if target.mode & MobRes.Mode.PLANT and damage > 0: damage = 1
	return {'damage': damage, 'hit': hit}

## O golpe do cajado (regra do jogo, e não do TMW-BR): dano mágico, como o
## battle_calc_magic_attack. Não erra, não tem crítico nem o bônus da distância,
## e passa pelo mdef (em %) e pelo mdef2 do alvo no lugar da defesa. A
## inteligência faz o papel da destreza no dano mínimo.
static func _staffAttack(p: PlayerServer, target: MobStatus) -> Dictionary:
	var atkMin := p.intelligence
	var weapon := Registry.getItem(p.equipment.get(ItemRes.Loc.WEAPON, 0))
	if weapon: atkMin = atkMin * (80 + weapon.wlv * 20) / 100
	var atkMax := p.watk
	atkMin = mini(atkMin, atkMax)
	var damage := p.baseAtk + (atkMin + randi() % (atkMax - atkMin + 1) if atkMax > atkMin else atkMin)
	damage = damage * STAFF_ATK_RATE / 100
	damage = maxi(damage * (100 - target.mdef) / 100 - target.mdef2, 1)
	damage = attrFix(damage, 0, target.element)
	if target.mode & MobRes.Mode.PLANT and damage > 0: damage = 1
	return {'damage': damage, 'hit': Hit.NORMAL}

## O battle_calc_mob_weapon_attack com o battle_athena.conf do TMW-BR: a força
## conta, há crítico, e o jogador tem a esquiva perfeita (até do crítico).
## [param others] como no playerAttack. Devolve {damage, hit (Hit)}.
static func mobAttack(mob: MobStatus, target: PlayerServer, others: Array[int] = [0, 0]) -> Dictionary:
	var r := _mobHit(mob, target.flee, target.luck, target.def, target.def2, target.vitality, others)
	if randi() % 1000 < target.flee2:
		r = {'damage': 0, 'hit': Hit.DODGE}
	return r

## O mesmo golpe no monstro (o do servo, ver Mob.master): sem a esquiva
## perfeita (o enemy_perfect_flee do TMW-BR é "no"), com o elemento do alvo, e
## a planta só leva 1.
static func mobAttackMob(mob: MobStatus, target: MobStatus, others: Array[int] = [0, 0]) -> Dictionary:
	var r := _mobHit(mob, target.flee, target.luck, target.def, target.def2, target.vitality, others)
	r['damage'] = attrFix(r['damage'], 0, target.element)
	if target.mode & MobRes.Mode.PLANT and r['damage'] > 0: r['damage'] = 1
	return r

static func _mobHit(mob: MobStatus, flee: int, luck: int, def: int, def2: int, vit: int, others: Array[int]) -> Dictionary:
	var hitRate := mob.hit - penalty(flee, others[0], PENALTY_FLEE, 1) + 80
	var damage := mob.baseAtk
	var atkMin := mini(mob.atk1, mob.atk2)
	var atkMax := mob.atk2
	var hit := Hit.NORMAL
	if randi() % 1000 < mob.critical - luck * 3:
		damage += atkMax
		hit = Hit.CRITICAL
	else:
		damage += atkMin + randi() % (atkMax - atkMin + 1) if atkMax > atkMin else atkMin
		damage = _defense(damage, def, def2, vit, others[1])
	damage = maxi(damage, 1)
	if hit == Hit.NORMAL and randi() % 100 >= clampi(hitRate, 5, 95):
		damage = 0
		hit = Hit.MISS
	return {'damage': damage, 'hit': hit}

## A defesa (o tipo 0 dos dois lados): o def em %, e a vitalidade, 80% do def2
## e um sorteio a partir de 40 de vitalidade.
static func _defense(damage: int, def: int, def2: int, vit: int, others: int) -> int:
	def = penalty(def, others, PENALTY_DEF, 0)
	def2 = penalty(def2, others, PENALTY_DEF, 1)
	vit = penalty(vit, others, PENALTY_DEF, 1)
	var vitBonusMax := (vit / 20) * (vit / 20) - 1
	return damage * (100 - def) / 100 - def2 * 8 / 10 - (0 if vitBonusMax < 1 else randi() % (vitBonusMax + 1))

## O [param value] (esquiva ou defesa) de quem apanha de [param others]
## atacantes além deste, sem ficar abaixo de [param minimum].
static func penalty(value: int, others: int, percent: int, minimum: int) -> int:
	var attackers := others + 1
	if attackers < PENALTY_ATTACKERS: return value
	return maxi(value * (100 - (attackers - (PENALTY_ATTACKERS - 1)) * percent) / 100, minimum)

## O battle_attr_fix: só o ataque neutro (0), o único do TMW-BR. Elemento fora
## da tabela não muda o dano, como lá.
static func attrFix(damage: int, attack: int, defense: int) -> int:
	var type := defense % 10
	var level := defense / 10 / 2
	if attack < 0 or attack > 9 or type < 0 or level < 1 or level > 4: return damage
	if attack != 0:
		ManaLog.warning('Battle.attrFix: só o ataque neutro está na tabela (veio %d)' % attack)
		return damage
	return damage * NEUTRAL_VS_GHOST[level - 1] / 100 if type == 8 else damage

@warning_ignore_restore("integer_division")
