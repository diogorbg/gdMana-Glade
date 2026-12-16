class_name Mob extends Node
## Um monstro do servidor (o mob_data do eAthena), filho do Map, criado por um
## MobSpawnNode. Anda tile a tile, pensa (o mob_ai_sub_hard), golpeia, morre e
## renasce no mesmo nó, ou sai do mapa, se é de script (docs/combate.md).

## O passeio (o mob_randomwalk): destino a até WALK_RADIUS tiles, WALK_TRIES
## sorteios, e de WALK_WAIT a WALK_WAIT + WALK_WAIT_RANDOM ms parado.
const WALK_RADIUS := 12
const WALK_TRIES := 20
const WALK_WAIT := 3000
const WALK_WAIT_RANDOM := 3000
## O primeiro passeio de quem renasce (o next_walktime do mob_spawn).
const FIRST_WALK := 5000
## O renascimento mais cedo depois da morte (o mob_setdelayspawn).
const RESPAWN_MIN := 5000
## A IA pensa a cada THINK_INTERVAL ms (o MIN_MOBTHINKTIME).
const THINK_INTERVAL := 100
## O agressivo vê a menos de VIEW_RANGE tiles e só vai atrás de quem alcança a
## até SEARCH_REACH tiles de caminho.
const VIEW_RANGE := 9
const SEARCH_REACH := 12
## A perseguição começa em CHASE (o min_chase); o revide aumenta pela
## distância até CHASE_MAX e esquece quem está a RETALIATE_MAX ou mais.
const CHASE := 13
const CHASE_MAX := 26
const RETALIATE_MAX := 32
## O agressivo com alvo troca por quem bateu nele com esta chance, em %.
const TARGET_SWITCH := 25
## Perseguindo, refaz o caminho até REPATH ms depois do último.
const REPATH := 500
## O mob_check_attack: o alvo a esta distância, ou mais, é esquecido.
const ATTACK_MAX := 13
## O golpe pedido no meio da espera do anterior espera por ela se faltam menos
## disso, em ms (também para o jogador: PlayerCombat).
const ATTACK_WAIT_MAX := 2000
## O bônus de exp de quem divide o monstro, pelo número de jogadores (o
## damage_bonus_factor; até 6).
const DAMAGE_BONUS_FACTOR: Array[float] = [1.0, 1.0, 2.0, 2.5, 2.75, 2.9, 3.0]
## Os drops caem DROP_DELAY ms depois da morte, mais 1 ms por drop.
const DROP_DELAY := 500
## O servo sem alvo fica a até FOLLOW_RANGE tiles do dono; a TELEPORT_RANGE ou
## mais (ou sem caminho), reaparece ao lado dele.
const FOLLOW_RANGE := 2
const TELEPORT_RANGE := MapGrid.AREA_SIZE
## O chase de quem está em fúria: a distância não o faz desistir.
const FURIOUS_CHASE := 1 << 16

static var _nextId := 1
## O que cada jogador ganha pela morte (regra do jogo, ver setupReward).
static var _reward := Callable()
## Ajusta o status do servo ao nascer (regra do jogo, ver setupServant).
static var _servant := Callable()
## O que cada servo ganha pela morte (regra do jogo, ver setupServantReward).
static var _servantReward := Callable()
## Ajusta o status de quem nasce em fúria (regra do jogo, ver setupFurious).
static var _furious := Callable()

var id := 0
var spawn: MobSpawnNode
## A classe (o id do Registry.getMob), que o effect das magias lê.
var mobClass: int:
	get: return spawn.mobClass
var cell := Vector2i.ZERO
## Novo a cada nascimento.
var status: MobStatus

## O evento de morte (o npc_event), como o eventOf devolve; vazio = nenhum.
var event: Array = []
## O dono do servo (o master_id; null = selvagem) e quando ele some
## (Time.get_ticks_msec; 0 = nunca). Ver Map.summon.
var master: PlayerServer
var endsAt := 0
## Em fúria: só persegue o prey, e some quando ele morre ou sai do mapa, ou no
## endsAt. Ver Map.furious.
var furious := false
var prey: PlayerServer
## Os jogadores que o veem (só a MapArea muda).
var viewers: Array[PlayerServer] = []

# A IA (os campos do mob_data que o mob_ai_sub_hard usa); as horas são do
# Time.get_ticks_msec.
## Quem ele persegue e ataca (o target_id): um PlayerServer ou, no servo, um Mob.
var target: Node
## Quem bateu nele e a IA ainda não viu (o attacked_id).
var attackedBy: PlayerServer
## O alvo veio do revide: o primeiro golpe espera o amotion.
var retaliating := false
var chase := CHASE
## O MS_ATTACK: o próximo golpe é em nextAttackAt.
var attacking := false
var nextAttackAt := 0
## O attackabletime e o canmove_tick (o dmotion do golpe recebido).
var canAttackAt := 0
var canMoveAt := 0
## O resultado do último golpe dele (o target_lv; -1 = nenhum), para a
## penalidade de quem apanha de muitos.
var lastHit := -1

var _asleep := false
var _thinkAt := 0
## O next_walktime (-1 = não anda).
var _nextWalkAt := -1
var _bornAt := 0
## -1 = vivo.
var _respawnAt := -1
## Os tiles que faltam, e quando termina o passo até o primeiro.
var _path: Array[Vector2i] = []
var _stepAt := 0

func _ready() -> void:
	id = _nextId
	_nextId += 1
	map().mobs[id] = self
	# sorteado, para não saírem todos juntos (no tmwa, 5 s depois)
	_spawn(randi_range(0, 6000))

func _exit_tree() -> void:
	if not map(): return
	map().area.remove(self)
	map().mobs.erase(id)

func map() -> Map: return get_parent() as Map

func isDead() -> bool: return _respawnAt >= 0

func isWalking() -> bool: return not _path.is_empty()

## O fim do caminho (o próprio tile, parado).
func destination() -> Vector2i: return _path[-1] if isWalking() else cell

## Um evento de morte como o Mob o guarda: [o NPC original, o nome da função,
## os argumentos do .bind]. O original, e não a cópia de quem pediu o monstro,
## porque o evento roda na cópia de quem matar. Vazio se [param e] não é uma
## função de um ScriptRes (ex.: um lambda). Compare os arrays, e não os
## Callable: f.bind(1) == f.bind(2) dá true (só o número de argumentos conta).
static func eventOf(e: Callable) -> Array:
	var npc := e.get_object() as ScriptRes
	if not npc or not npc.has_method(e.get_method()): return []
	return [npc.original, e.get_method(), e.get_bound_arguments()]

## O que o cliente recebe (ver Map.mobList).
func info() -> Dictionary:
	return {'id': id, 'mobClass': spawn.mobClass, 'cell': cell, 'speed': status.speed, 'path': _path.duplicate(),
		'aggressive': furious or status.mode & MobRes.Mode.AGGRESSIVE != 0, 'master': master.playerName if master else '',
		'furious': furious}

## Se a classe pode ficar em fúria: só quem anda e ataca.
static func canBeFurious(mobClass: int) -> bool:
	var res := Registry.getMob(mobClass)
	return res != null and res.mode & MobRes.Mode.CAN_MOVE != 0 and res.mode & MobRes.Mode.CAN_ATTACK != 0

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if isDead():
		if now >= _respawnAt: _spawn(FIRST_WALK + randi() % 50)
		return
	while isWalking() and now >= _stepAt:
		cell = _path.pop_front()
		if isWalking(): _stepAt += _stepTime(cell, _path[0])
		map().area.moved(self)
	if attacking and now >= nextAttackAt: _attack()
	if now >= _thinkAt:
		_thinkAt = now + THINK_INTERVAL
		if _canSleep(): _sleep()
		else: _think(now)

# --- Dormir --------------------------------------------------------------------
# Quem está longe de todos para de pensar e de andar (o papel do mob_ai_lazy do
# eAthena). Dorme pelo process_mode, e não pelo set_process, que é de quem o usa.

## Tentativas de achar, ao dormir, um tile do spawn que ninguém vê.
const SLEEP_TRIES := 10

func isAsleep() -> bool: return _asleep

## Antes, ele acaba o que começou: o caminho, a perseguição, o revide, o
## renascimento. O servo e o furioso não dormem: são eles que veem que o dono
## (ou o alvo) saiu.
func _canSleep() -> bool:
	return viewers.is_empty() and not master and not furious and not target and not isWalking() \
		and not (attackedBy and status.mode) and not map().area.isAwakeZone(cell)

## Quem anda volta para um tile do spawn que ninguém vê, senão a borda da zona
## acordada juntaria os monstros; se esse tile é da zona, continua acordado.
func _sleep() -> void:
	if status.mode & MobRes.Mode.CAN_MOVE:
		for i in SLEEP_TRIES:
			var to := _randomSpawnCell()
			if map().isWall(to) or map().area.isAwakeZone(to, MapArea.KEEP): continue
			cell = to
			map().area.moved(self)
			break
		if map().area.isAwakeZone(cell): return
	_asleep = true
	process_mode = PROCESS_MODE_DISABLED

## Alguém o vê, ou algo aconteceu com ele.
func wake() -> void:
	if not _asleep: return
	_asleep = false
	process_mode = PROCESS_MODE_INHERIT
	var now := Time.get_ticks_msec()
	_thinkAt = now + randi() % THINK_INTERVAL
	# sorteado, para não saírem todos juntos quando o jogador chega
	if _nextWalkAt >= 0 and _nextWalkAt < now: _nextWalkAt = now + randi() % (WALK_WAIT + WALK_WAIT_RANDOM)

# --- Nascer e andar ------------------------------------------------------------

## O mob_spawn: um status novo, num tile sorteado da área do spawn.
func _spawn(firstWalk: int) -> void:
	status = MobStatus.new(Registry.getMob(spawn.mobClass))
	var now := Time.get_ticks_msec()
	cell = _randomSpawnCell()
	_path.clear()
	target = null
	attackedBy = null
	retaliating = false
	chase = CHASE
	attacking = false
	lastHit = -1
	_respawnAt = -1
	_bornAt = now
	# espalhados, para não pensarem todos no mesmo quadro
	_thinkAt = now + randi() % THINK_INTERVAL
	_nextWalkAt = now + firstWalk if status.mode & MobRes.Mode.CAN_MOVE else -1
	if master and _servant.is_valid(): _servant.call(self)
	if furious:
		target = prey
		chase = FURIOUS_CHASE
		if _furious.is_valid(): _furious.call(self)
	map().mobSpawned.emit(info())

## Como o mob_spawn do tmwa: x - xs / 2 mais um sorteio de 0 a xs (até 50
## tentativas). O spawn no (0, 0) sorteia no mapa todo.
func _randomSpawnCell() -> Vector2i:
	var at := spawn.cell()
	var result := at
	for i in 50:
		if at == Vector2i.ZERO and map().grid:
			result = Vector2i(randi_range(1, map().grid.size.x - 2), randi_range(1, map().grid.size.y - 2))
		else:
			@warning_ignore("integer_division")
			result = at - spawn.size / 2 + Vector2i(randi_range(0, spawn.size.x), randi_range(0, spawn.size.y))
		if not map().isWall(result): break
	return result

## Na diagonal, o passo leva 1,4 vez (o calc_next_walk_step).
func _stepTime(from: Vector2i, to: Vector2i) -> int:
	@warning_ignore("integer_division")
	return status.speed * 14 / 10 if from.x != to.x and from.y != to.y else status.speed

## Troca o caminho. Andando, termina o passo em curso e segue dele (o
## change_walk_target do eAthena).
func _setPath(path: Array[Vector2i]) -> void:
	if path.is_empty(): return
	if isWalking():
		var next: Array[Vector2i] = [_path[0]]
		next.append_array(path)
		_path = next
	else:
		_path = path
		_stepAt = Time.get_ticks_msec() + _stepTime(cell, _path[0])
	map().mobWalked.emit(id, _path.duplicate())

## O mob_stop_walking(3): termina o passo e para.
func stopAtNextTile() -> void:
	if _path.size() > 1:
		_path.resize(1)
		map().mobWalked.emit(id, _path.duplicate())

## O mob_walktoxy, com o caminho de verdade (Map.findPath). Devolve se andou.
func _walkTo(to: Vector2i) -> bool:
	var from := _path[0] if isWalking() else cell
	if to == from or map().isWall(to): return false
	var path := map().findPath(from, to)
	if path.is_empty() or path[-1] != to: return false
	path.remove_at(0)
	_setPath(path)
	return true

## O mob_randomwalk: o primeiro dos WALK_TRIES destinos com caminho fácil.
## Devolve quanto tempo ele leva (0 = não achou).
func _randomWalk() -> int:
	for i in WALK_TRIES:
		var to := cell + Vector2i(randi_range(-WALK_RADIUS, WALK_RADIUS), randi_range(-WALK_RADIUS, WALK_RADIUS))
		if map().isWall(to) or not map().grid: continue
		var path := map().grid.easyPath(cell, to)
		if path.is_empty(): continue
		var time := 0
		var from := cell
		for c in path:
			time += _stepTime(from, c)
			from = c
		_setPath(path)
		return time
	return 0

# --- IA ------------------------------------------------------------------------

## O mob_ai_sub_hard, sem habilidades, lacaios, saque nem ligação (o bit 8).
func _think(now: int) -> void:
	if master:
		_thinkServant(now)
		return
	if furious:
		_thinkFurious(now)
		return
	if not status.mode & MobRes.Mode.CAN_ATTACK: target = null
	_retaliate()
	if not target and status.mode & MobRes.Mode.AGGRESSIVE: _search()
	if target:
		_followTarget(now)
	elif _nextWalkAt >= 0 and now >= canMoveAt and now >= _nextWalkAt and not isWalking():
		_nextWalkAt = now + WALK_WAIT + randi() % WALK_WAIT_RANDOM + _randomWalk()

## O revide (o attacked_id).
func _retaliate() -> void:
	if not status.mode or not attackedBy: return
	if target and not (status.mode & MobRes.Mode.AGGRESSIVE and randi() % 100 < TARGET_SWITCH): return
	var p := attackedBy
	attackedBy = null
	if not _canTarget(p): return
	var d := Map.distance(cell, p.cell)
	if d >= RETALIATE_MAX: return
	target = p
	retaliating = true
	chase = mini(d + CHASE, CHASE_MAX)

## O mob_ai_sub_hard_activesearch: um dos jogadores que ele vê, com chances iguais.
func _search() -> void:
	var seen := 0
	for p in viewers:
		# na forma da mesma espécie, só o revide o acha
		if p.transformMob == spawn.mobClass: continue
		if not _canTarget(p) or Map.distance(cell, p.cell) >= VIEW_RANGE or not _canReach(p.cell, SEARCH_REACH): continue
		seen += 1
		# o n-ésimo fica com chance 1/n
		@warning_ignore("integer_division")
		if randi() % 1000 < 1000 / seen:
			target = p
			retaliating = false
			chase = CHASE

## O servo (docs/combate.md, "Servos"): some com o tempo, a morte ou a saída
## do dono; ataca o monstro que o dono ataca ou, sem ele, o que ataca o dono;
## sem alvo, vai atrás do dono.
func _thinkServant(now: int) -> void:
	if (endsAt and now >= endsAt) or not _onMap(master) or master.isDead():
		remove()
		return
	if status.mode & MobRes.Mode.CAN_ATTACK: _assist()
	else: target = null
	if target:
		_followTarget(now)
	elif status.mode & MobRes.Mode.CAN_MOVE and now >= canMoveAt:
		_followMaster(now)

## O furioso (docs/combate.md, "O monstro em fúria"): só vê o prey, quem quer que
## bata nele. Sem caminho, tenta de novo depois da espera do _unlockTarget.
func _thinkFurious(now: int) -> void:
	if now >= endsAt or not _onMap(prey) or prey.isDead():
		remove()
		return
	if not target and now >= _nextWalkAt: target = prey
	if target: _followTarget(now)

## O alvo do servo: o do dono, senão o atual, senão o mais perto dos que
## atacam o dono, a menos de VIEW_RANGE tiles.
func _assist() -> void:
	var foe := master.attackTarget()
	if not _isFoe(foe):
		if _isFoe(target): return
		foe = null
		var best := VIEW_RANGE
		for mob: Mob in map().mobs.values():
			if mob.target == master and _isFoe(mob) and Map.distance(cell, mob.cell) < best:
				foe = mob
				best = Map.distance(cell, mob.cell)
	if foe == target: return
	target = foe
	retaliating = false
	chase = CHASE

## O monstro que o servo pode atacar: vivo, no mapa e selvagem (os servos não
## se atacam).
func _isFoe(t: Object) -> bool:
	if not is_instance_valid(t) or t is not Mob or t == self: return false
	var mob := t as Mob
	return _onMap(mob) and not mob.isDead() and not mob.master

## Sem alvo: perto do dono, fica; longe, anda até o lado dele; longe demais ou
## sem caminho, reaparece ao lado dele.
func _followMaster(now: int) -> void:
	var d := Map.distance(cell, master.cell)
	if d <= FOLLOW_RANGE: return
	if d < TELEPORT_RANGE:
		if isWalking() and (now < _nextWalkAt or Map.distance(destination(), master.cell) <= FOLLOW_RANGE): return
		_nextWalkAt = now + REPATH
		if _walkBeside(master.cell) == Vector2i.ZERO: return
	var cells := map().freeCells(master.cell, FOLLOW_RANGE, 1)
	if cells.is_empty(): return
	_path.clear()
	cell = cells[0]
	map().mobSpawned.emit(info())

## Com alvo: longe demais, esquece; fora do alcance, persegue (ou esquece, se
## não anda); no alcance, para e ataca.
func _followTarget(now: int) -> void:
	if not _onMap(target) or Map.distance(cell, _cellOf(target)) >= chase:
		_unlockTarget()
		return
	var to := _cellOf(target)
	if map().checkRange(cell, to, status.attackRange):
		stopAtNextTile()
		if not attacking: _startAttack(now)
		return
	if not status.mode & MobRes.Mode.CAN_MOVE:
		_unlockTarget()
		return
	if now < canMoveAt: return
	# assim no original: não refaz enquanto o destino está perto do alvo, nem depois do REPATH
	if isWalking() and not attacking and (now > _nextWalkAt or Map.distance(destination(), to) < 2): return
	if not _canReach(to, maxi(chase, CHASE)):
		_unlockTarget()
		return
	_nextWalkAt = now + REPATH
	_chase(to)

## O mob_unlocktarget: volta a passear daqui a 3 a 6 s.
func _unlockTarget() -> void:
	target = null
	retaliating = false
	attacking = false
	if _nextWalkAt >= 0: _nextWalkAt = Time.get_ticks_msec() + WALK_WAIT + randi() % WALK_WAIT_RANDOM

## O tile vizinho do alvo do lado de cá; senão, um sorteado em volta dele (5
## tentativas ao todo); sem caminho nenhum, recua 2 tiles.
func _chase(to: Vector2i) -> void:
	var d := _walkBeside(to)
	if d != Vector2i.ZERO: _walkTo(cell - d.sign() * 2)

## As tentativas do _chase: devolve ZERO se andou; senão, o último
## deslocamento tentado.
func _walkBeside(to: Vector2i) -> Vector2i:
	var d := Vector2i.ZERO
	for i in 5:
		if i == 0:
			d = to - cell
			d -= d.sign()
		else:
			d = to - cell + Vector2i(randi() % 3 - 1, randi() % 3 - 1)
		if _walkTo(cell + d): return Vector2i.ZERO
	return d

## O mob_changestate(MS_ATTACK): o primeiro golpe espera o anterior, se falta
## menos de ATTACK_WAIT_MAX; senão, o do revide espera o amotion.
func _startAttack(now: int) -> void:
	var wait := canAttackAt - now
	if wait <= 0 or wait >= ATTACK_WAIT_MAX:
		canAttackAt = now + (status.amotion if retaliating else 1)
	attacking = true
	nextAttackAt = canAttackAt

## O mob_attack (com o mob_check_attack): fora do alcance (um tile a mais para
## quem anda), o ataque para e a IA volta a perseguir.
func _attack() -> void:
	attacking = false
	var t := target
	if not t or not status.mode & MobRes.Mode.CAN_ATTACK or not _canTarget(t) or Map.distance(cell, _cellOf(t)) >= ATTACK_MAX:
		target = null
		return
	var to := _cellOf(t)
	var d := Map.distance(cell, to)
	if d > status.attackRange + (1 if status.mode & MobRes.Mode.CAN_MOVE else 0): return
	canAttackAt = Time.get_ticks_msec() + status.adelay
	nextAttackAt = canAttackAt
	attacking = true
	# parede no meio: não golpeia, mas continua tentando
	if d >= 2 and not map().isPathClear(cell, to): return
	if t is Mob:
		_hitMob(t as Mob)
		return
	var p := t as PlayerServer
	var r := Battle.mobAttack(status, p, _othersOnPlayer(p))
	lastHit = r['hit']
	map().mobHitPlayer.emit(id, p, r['damage'], r['hit'], status.adelay)
	p.takeDamage(r['damage'], self)

## O golpe do servo: o dano conta para o dono (a exp, os drops, o evento), e o
## monstro revida no dono, e não no servo (o mob_damage do eAthena).
func _hitMob(foe: Mob) -> void:
	var r := Battle.mobAttackMob(status, foe.status, map().attackersOf(foe, self))
	lastHit = r['hit']
	map().mobHitMob.emit(id, foe.id, r['damage'], r['hit'], status.adelay)
	foe.takeDamage(master, r['damage'], self)

## O mob_target e o mob_check_attack: o jogador no mapa, vivo e sem a
## invencibilidade; o monstro, se o servo pode atacá-lo (_isFoe).
func _canTarget(t: Node) -> bool:
	if t is Mob: return _isFoe(t)
	var p := t as PlayerServer
	return _onMap(p) and not p.isDead() and not p.isInvincible()

func _onMap(t: Node) -> bool:
	return is_instance_valid(t) and t.get_parent() == map()

func _cellOf(t: Node) -> Vector2i:
	return (t as Mob).cell if t is Mob else (t as PlayerServer).cell

## O mob_can_reach: a até [param reach] tiles e com caminho até [param to] (ou um vizinho).
func _canReach(to: Vector2i, reach: int) -> bool:
	if reach > 0 and Map.distance(cell, to) > reach: return false
	if cell == to or _hasPath(to): return true
	for y in range(-1, 2):
		for x in range(-1, 2):
			var c := to + Vector2i(x, y)
			if c == cell or (not map().isWall(c) and _hasPath(c)): return true
	return false

func _hasPath(to: Vector2i) -> bool:
	var path := map().findPath(cell, to)
	return not path.is_empty() and path[-1] == to

## Os outros monstros que atacam [param p] (o pc_counttargeted): [para a
## esquiva, para a defesa] (Battle.COUNTS_FOR_*).
func _othersOnPlayer(p: PlayerServer) -> Array[int]:
	var count: Array[int] = [0, 0]
	for other in map().mobs.values():
		if other != self and not other.isDead() and other.target == p and other.attacking:
			if other.lastHit in Battle.COUNTS_FOR_FLEE: count[0] += 1
			if other.lastHit in Battle.COUNTS_FOR_DEF: count[1] += 1
	return count

# --- Dano, morte e renascimento ------------------------------------------------

## O mob_damage: o golpe de [param p] (quem chama é o PlayerCombat), ou do
## servo [param servant] dele, que também conta no servantLog. O dano que passa
## da vida não conta para a exp.
func takeDamage(p: PlayerServer, damage: int, servant: Mob = null) -> void:
	if isDead(): return
	wake()
	stopAtNextTile()
	var now := Time.get_ticks_msec()
	if canMoveAt < now: canMoveAt = now + status.dmotion
	damage = mini(damage, status.hp)
	var pid := p.get_instance_id()
	status.damageLog[pid] = status.damageLog.get(pid, 0) + damage
	if servant:
		var sid := servant.get_instance_id()
		status.servantLog[sid] = status.servantLog.get(sid, 0) + damage
	if not attackedBy: attackedBy = p
	status.hp -= damage
	if status.hp <= 0: _die(p)

## O evento roda depois do mobDied (no eAthena, antes), para o morto já não
## contar no Map.mobCount, como lá faz o -1 do mobcount.
## O servo morto não dá exp nem drops (o alchemist_summon_reward do TMW-BR é "no").
func _die(killer: PlayerServer) -> void:
	if not master: _dropItems(_giveExp(killer))
	_vanish()
	if event: killer.runEvent(event[0], event[1], [self] + event[2])

## O mob_delete (o Map.killMonster, o servo guardado ou que acabou): some sem
## exp, drops nem evento. Quem o vê recebe o hideMob, e não a morte.
func remove() -> void:
	if isDead(): return
	map().area.remove(self)
	_vanish()

## Quem o atacava para. O de spawn renasce depois; o de script sai do mapa no
## fim do quadro.
func _vanish() -> void:
	wake() # quem dorme não renasce
	for p in map().players():
		if p.attackTarget() == self: p.stopAttack()
	for other: Mob in map().mobs.values():
		if other.target == self: other._unlockTarget()
	target = null
	attacking = false
	_path.clear()
	var now := Time.get_ticks_msec()
	if spawn.temporary:
		_respawnAt = now
		set_process(false)
		queue_free()
	else:
		# o mob_setdelayspawn: o mais tarde entre o nascimento + delay1, a morte + delay2 e RESPAWN_MIN
		_respawnAt = maxi(maxi(_bornAt + spawn.delay1, now + spawn.delay2), now + RESPAWN_MIN)
	map().mobDied.emit(id)
	if spawn.temporary: map().mobs.erase(id)

## Troca o que cada jogador ganha pela morte de um monstro (docs/combate.md,
## "Recompensa"): [param reward] recebe (player, mob, share), a parte dele de
## 1/256 a 2. Sem ele (ou com Callable()), só a exp do nível.
##   Mob.setupReward(func(p, mob, share): p.getExp(mob.expFor(share) * 2))
static func setupReward(reward: Callable) -> void:
	_reward = reward

## Troca o ajuste do status de cada servo, ao nascer e a cada warp do dono,
## antes do cliente o ver (docs/combate.md, "Servos"): [param prepare] recebe
## o Mob. Ex.: a velocidade do dono, como o hom_setting 0x8 do Hercules.
##   Mob.setupServant(func(mob): mob.status.stats[MobStatus.Stat.SPEED] = 150)
static func setupServant(prepare: Callable) -> void:
	_servant = prepare

## Troca o ajuste do status de cada monstro em fúria, ao nascer e antes do cliente
## o ver (docs/combate.md, "O monstro em fúria"): [param prepare] recebe o Mob.
## Sem ele, o status da classe.
static func setupFurious(prepare: Callable) -> void:
	_furious = prepare

## Troca o que cada servo ganha pela morte de um monstro, além do que o dono
## ganha pelo dano dele (docs/combate.md, "Servos"): [param reward] recebe
## (servant, mob, share), a parte do dano do servo, como no setupReward. Como o
## homúnculo do Hercules (o MDLF_HOMUN). Sem ele, nada.
##   Mob.setupServantReward(func(servant, mob, share): print(mob.expFor(share)))
static func setupServantReward(reward: Callable) -> void:
	_servantReward = reward

## A exp da fórmula do Fate para a parte [param share] (ver setupReward), com
## o xpBonus das mutações. Pelo menos 1.
func expFor(share: float) -> int:
	return maxi(int(((status.res.exp * status.xpBonus) >> 10) * share), 1)

## A fórmula do Fate: cada jogador vivo do mapa ganha pela parte da vida que
## tirou, com o bônus de grupo (o quê, decide o setupReward). Devolve os donos
## dos drops: [o mvp, o second, o third]. Assim no original: o 2º e o 3º são os
## que eram o mvp antes de outro passar, e não os do 2º e 3º maior dano.
func _giveExp(killer: PlayerServer) -> Array[PlayerServer]:
	var valid: Array[PlayerServer] = []
	var damages: Array[int] = []
	for pid in status.damageLog:
		var p := instance_from_id(pid) as PlayerServer
		if p:
			valid.append(p)
			damages.append(status.damageLog[pid])
	var owners: Array[PlayerServer] = [killer, null, null]
	var mvpDamage := 0
	for i in valid.size():
		var p := valid[i]
		if _onMap(p) and not p.isDead() and damages[i] > mvpDamage:
			owners = [p, owners[0], owners[1]]
			mvpDamage = damages[i]
	var bonus := DAMAGE_BONUS_FACTOR[mini(valid.size(), DAMAGE_BONUS_FACTOR.size() - 1)]
	for i in valid.size():
		var p := valid[i]
		if not _onMap(p) or p.isDead(): continue
		var share := _share(damages[i], bonus)
		if _reward.is_valid(): _reward.call(p, self, share)
		else: p.getExp(expFor(share))
	if _servantReward.is_valid():
		for sid in status.servantLog:
			var s := instance_from_id(sid) as Mob
			if s and not s.isDead() and s.map() == map() and is_instance_valid(s.master) and not s.master.isDead():
				_servantReward.call(s, self, _share(status.servantLog[sid], bonus))
	return owners

## A parte do dano [param damage] na vida, com o bônus de grupo: de 1/256 a 2.
func _share(damage: int, bonus: float) -> float:
	return clampf(float(damage) * 256 / status.maxHp * bonus, 1, 512) / 256

## Cada drop sai com a chance dele e cai no chão DROP_DELAY depois (o
## item_auto_get do TMW-BR é "no"), com a vez dos [param owners].
func _dropItems(owners: Array[PlayerServer]) -> void:
	var drops := status.res.drops
	for i in drops.size():
		if drops[i][1] <= randi() % 10000: continue
		if not Registry.getItem(drops[i][0]):
			ManaLog.warning('Mob: o drop %d do monstro %d não está na tabela de itens.' % [drops[i][0], spawn.mobClass])
			continue
		map().createTimer((DROP_DELAY + i) / 1000.0).timeout.connect(map().addFloorItem.bind(drops[i][0], 1, cell, owners))
