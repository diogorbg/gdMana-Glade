class_name PlayerCombat extends PlayerLife
## O ataque do jogador nos monstros (o pc_attack do eAthena, contínuo). Uma
## camada do PlayerServer (ver PlayerBase; docs/combate.md).

var _attackMob: Mob
## Quando é o próximo golpe e quando pode golpear de novo (o attackabletime).
var _attackAt := 0
var _canAttackAt := 0
## O resultado do último golpe (o attacktarget_lv; -1 = nenhum), para a
## penalidade do monstro que apanha de muitos.
var lastHit := -1

## O pedido de ataque do cliente: golpeia o monstro `mobId` do mapa a cada
## adelay, enquanto ele estiver no alcance (fora dele, o ataque para, e o
## cliente pede de novo ao chegar). Atacar acaba a invencibilidade. Devolve
## false se não atacou (morto, conversando, monstro inexistente, morto ou servo).
func attack(mobId: int) -> bool:
	var map := get_parent() as Map
	var mob := map.getMob(mobId) if map else null
	if not mob or mob.isDead() or mob.master or not _canAct('attack'): return false
	endInvincible()
	stand() # o original deixa atacar sentado
	var now := Time.get_ticks_msec()
	var wait := _canAttackAt - now
	_attackMob = mob
	lastHit = -1
	_attackAt = now + wait if wait > 0 and wait < Mob.ATTACK_WAIT_MAX else now
	if _attackAt <= now: _hit()
	return true

## O pc_stopattack.
func stopAttack() -> void:
	_attackMob = null

## O monstro que ele está atacando (null = nenhum).
func attackTarget() -> Mob:
	return _attackMob

## Pegar um item para o ataque (o pc_stopattack do pc_takeitem).
func takeItem(floorId: int) -> bool:
	if not super(floorId): return false
	stopAttack()
	return true

## Sentar também.
func sit() -> bool:
	if not super(): return false
	stopAttack()
	return true

## Chamado pelo _process do PlayerServer.
func _attackTick(now: int) -> void:
	if _attackMob and now >= _attackAt: _hit()

## O pc_attack_timer: um golpe, se ainda dá. O servidor aceita um tile a mais
## que o alcance, menos com arco.
func _hit() -> void:
	var mob := _attackMob
	if not is_instance_valid(mob) or mob.isDead() or isDead() or mob.get_parent() != get_parent():
		stopAttack()
		return
	var distance := Map.distance(mob.cell, cell)
	if distance > attackRange + (0 if weaponType == Battle.BOW else 1):
		stopAttack()
		return
	var now := Time.get_ticks_msec()
	_canAttackAt = now + adelay
	_attackAt = _canAttackAt
	# parede no meio: tenta de novo no próximo golpe
	if distance >= 2 and not (get_parent() as Map).isPathClear(cell, mob.cell): return
	if (weaponType == Battle.BOW and not _useArrow()) or not _useWeaponMana():
		stopAttack()
		return
	var r := Battle.playerAttack(self, mob.status, distance, _othersOnMob(mob))
	lastHit = r['hit']
	(get_parent() as Map).playerHitMob.emit(self, mob.id, r['damage'], r['hit'], adelay)
	mob.takeDamage(self, r['damage'])

## O arco gasta uma flecha equipada por tiro, antes do dano (o arrow_decrement).
func _useArrow() -> bool:
	var arrow: int = equipment.get(ItemRes.Loc.AMMO, 0)
	if not arrow:
		debugVar('%s: sem flechas.' % playerName)
		return false
	delItem(arrow, 1)
	return true

## A arma com custo de mana (o ItemRes.mana; o cajado) o gasta a cada golpe.
func _useWeaponMana() -> bool:
	var weapon := Registry.getItem(equipment.get(ItemRes.Loc.WEAPON, 0))
	var cost := weapon.mana if weapon else 0
	if cost <= 0: return true
	if sp < cost:
		debugVar('%s: sem mana.' % playerName)
		return false
	heal(0, -cost)
	return true

## Os outros que atacam [param mob] (o mob_counttargeted; Map.attackersOf).
func _othersOnMob(mob: Mob) -> Array[int]:
	return (get_parent() as Map).attackersOf(mob, self)
