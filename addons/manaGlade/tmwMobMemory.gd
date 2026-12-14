class_name TmwMobMemory
extends Node
## O que o cliente sabe de cada monstro: o que o servidor mandou e, no que ele
## não manda, a estimativa pelo que já se viu (por classe). Guarda também as
## classes que o jogador ignora. Ver docs/cliente-tmwBr.md, "A memória dos
## monstros".
##   memory.savePath = 'user://mobs.cfg'
##   memory.setup(session, view, world)     # uma vez, antes do session.enter(...)
##   memory.infoOf(mobId).maxHp

## Mudou o que se sabe de um monstro da classe [param mobClass].
signal changed(mobClass: int)
## A classe passou a ser ignorada, ou deixou de ser.
signal ignoredChanged(mobClass: int)

enum Temper { UNKNOWN, PASSIVE, AGGRESSIVE }

## As seções do savePath: os ignorados de cada personagem e as estimativas.
const IGNORED := 'ignored'
const ESTIMATES := 'estimates'


## O que se sabe de um monstro. Cada ...Sent diz se o número é do servidor
## (senão, é estimado).
class Info:
	## maxHp 0 = ainda não dá para estimar.
	var hp := 0
	var maxHp := 0
	var hpSent := false
	## O dano que ele já levou, pelos golpes vistos.
	var damageTaken := 0
	var temper := Temper.UNKNOWN
	var temperSent := false
	## Em tiles (0 = desconhecido).
	var attackRange := 0
	var rangeSent := false
	## O menor e o maior dano dele no jogador (0 = ainda não acertou).
	var minDamage := 0
	var maxDamage := 0
	## Milissegundos por tile.
	var speed := 0
	## O dono do servo ('' = selvagem).
	var master := ''


## O que se estima de uma classe (só os três primeiros são salvos). O monstro em
## fúria tem a dele, à parte (ver _keyOf).
class Estimate:
	const SAVED: Array[String] = ['maxHp', 'attackRange', 'temper']
	var maxHp := 0
	var attackRange := 0
	var temper := Temper.UNKNOWN
	var minDamage := 0
	var maxDamage := 0


## Onde a memória fica salva ('' = não salva).
var savePath := ''

var _session: PlayerSession
var _view: WorldView
var _world: TmwWorld
var _mapId := ''
var _ignored: Array[int] = []
## Pelo _keyOf.
var _estimates: Dictionary[int, Estimate] = {}
## Os monstros vivos que já levaram um golpe (até o que errou), pelo id:
## {key (o _keyOf), damage, partial}. O partial saiu de perto com vida: não se sabe o
## que lhe aconteceu longe, e a morte dele não diz a vida da classe.
var _hurt: Dictionary[int, Dictionary] = {}
## Há estimativa nova para salvar.
var _dirty := false


func setup(session: PlayerSession, view: WorldView, world: TmwWorld) -> void:
	_session = session
	_view = view
	_world = world
	session.entered.connect(_load)
	view.mapEntered.connect(_onMapEntered.unbind(1))
	view.mobSpawned.connect(_onMobSpawned)
	view.mobDied.connect(_onMobDied)
	view.mobLeft.connect(_onMobLeft)
	view.playerHitMob.connect(func(_player: String, mobId: int, damage: int, _hit: int, _delay: int) -> void:
		_onMobHurt(mobId, damage))
	view.mobHitMob.connect(func(_mobId: int, targetId: int, damage: int, _hit: int, _delay: int) -> void:
		_onMobHurt(targetId, damage))
	view.mobHitPlayer.connect(_onMobHitPlayer)


func _exit_tree() -> void:
	if _dirty:
		_save()


# --- Consultas --------------------------------------------------------------

## O que se sabe do monstro [param mobId] (null = não está no mapa).
func infoOf(mobId: int) -> Info:
	var sent: Dictionary = _view.mobs.get(mobId, {}) if _view else {}
	if sent.is_empty():
		return null
	var estimate := _estimateOf(_keyOf(sent))
	var info := Info.new()
	info.damageTaken = _hurt[mobId].damage if _hurt.has(mobId) else 0
	info.hpSent = sent.get('hp', 0) > 0 and sent.get('maxHp', 0) > 0
	info.maxHp = sent.maxHp if info.hpSent else estimate.maxHp
	if info.maxHp:
		# vivo, ele tem pelo menos 1
		info.hp = maxi((sent.hp if info.hpSent else info.maxHp) - info.damageTaken, 1)
	info.temperSent = sent.has('aggressive')
	info.temper = estimate.temper
	if info.temperSent:
		info.temper = Temper.AGGRESSIVE if sent.aggressive else Temper.PASSIVE
	info.rangeSent = sent.get('attackRange', 0) > 0
	info.attackRange = sent.attackRange if info.rangeSent else estimate.attackRange
	info.minDamage = estimate.minDamage
	info.maxDamage = estimate.maxDamage
	info.speed = sent.get('speed', 0)
	info.master = sent.get('master', '')
	return info


func isIgnored(mobClass: int) -> bool:
	return mobClass in _ignored


## Ignora os monstros da classe (a mira e o automático os pulam), e salva.
func setIgnored(mobClass: int, on: bool) -> void:
	if on == isIgnored(mobClass):
		return
	if on:
		_ignored.append(mobClass)
	else:
		_ignored.erase(mobClass)
	_save()
	ignoredChanged.emit(mobClass)


## A classe ou, em fúria, o negativo dela: a vida e o dano são outros.
static func _keyOf(sent: Dictionary) -> int:
	return -sent.mobClass if sent.get('furious', false) else sent.mobClass


func _estimateOf(key: int) -> Estimate:
	if not _estimates.has(key):
		_estimates[key] = Estimate.new()
	return _estimates[key]


# --- Aprender ---------------------------------------------------------------

## No warp dentro do mapa, o dano já visto continua valendo (menos com a vida
## mandada de novo pelo servidor).
func _onMapEntered(mapId: String) -> void:
	for mobId: int in _hurt.keys():
		var sent: Dictionary = _view.mobs.get(mobId, {})
		if mapId != _mapId or sent.is_empty() or sent.has('hp'):
			_hurt.erase(mobId)
	_mapId = mapId


func _onMobSpawned(info: Dictionary) -> void:
	if _hurt.has(info.id) and not _hurt[info.id].partial:
		_hurt.erase(info.id)
	changed.emit(info.mobClass)


func _onMobLeft(mobId: int) -> void:
	if _hurt.has(mobId):
		_hurt[mobId].damage = 0
		_hurt[mobId].partial = true


func _onMobHurt(mobId: int, damage: int) -> void:
	var sent: Dictionary = _view.mobs.get(mobId, {})
	if sent.is_empty():
		return
	var hurt: Dictionary = _hurt.get_or_add(mobId, {key = _keyOf(sent), damage = 0, partial = false})
	var estimate := _estimateOf(hurt.key)
	if estimate.maxHp and hurt.damage >= estimate.maxHp:
		# sobreviveu ao golpe anterior: tem mais vida do que se pensava
		estimate.maxHp = 0
		_dirty = true
	hurt.damage += damage
	changed.emit(sent.mobClass)


## O dano até a morte é a vida dele, mais o que sobrou do último golpe: vale o
## menor já visto.
func _onMobDied(mobId: int) -> void:
	if not _hurt.has(mobId):
		return
	var hurt := _hurt[mobId]
	_hurt.erase(mobId)
	var estimate := _estimateOf(hurt.key)
	if not hurt.partial and hurt.damage > 0 and (estimate.maxHp == 0 or hurt.damage < estimate.maxHp):
		estimate.maxHp = hurt.damage
		_dirty = true
		changed.emit(absi(hurt.key))
	if _dirty:
		_save()


func _onMobHitPlayer(mobId: int, playerName: String, damage: int, _hit: WorldChannel.Hit, _delay: int) -> void:
	var sent: Dictionary = _view.mobs.get(mobId, {})
	if sent.is_empty() or playerName != _session.playerName:
		return
	var estimate := _estimateOf(_keyOf(sent))
	if damage > 0:
		estimate.minDamage = mini(estimate.minDamage, damage) if estimate.minDamage else damage
		estimate.maxDamage = maxi(estimate.maxDamage, damage)
	# golpeou sem ter levado nenhum golpe: é agressivo. O que só revidou pode ser
	# um agressivo atacado antes, e muda se golpear primeiro
	var temper := Temper.PASSIVE if _hurt.has(mobId) else Temper.AGGRESSIVE
	if temper > estimate.temper:
		estimate.temper = temper
		_dirty = true
	var mob: TmwMob = _world.mobs.get(mobId) if _world.mapId == _view.mapId else null
	# andando, o monstro da tela ainda não chegou ao tile dele no servidor
	if mob and not mob.isWalking():
		var distance := MapGrid.distance(_world.cellOf(mob), _world.map.cellAt(_world.player.position))
		if distance > estimate.attackRange:
			estimate.attackRange = distance
			_dirty = true
	changed.emit(sent.mobClass)


# --- Salvar -----------------------------------------------------------------

func _load() -> void:
	_ignored.clear()
	_estimates.clear()
	_dirty = false
	if not savePath or not FileAccess.file_exists(savePath):
		return
	var file := ConfigFile.new()
	var err := file.load(savePath)
	if err:
		push_warning('TmwMobMemory: não consegui ler %s (%s).' % [savePath, error_string(err)])
		return
	var ignored: Variant = file.get_value(IGNORED, _session.playerName, [])
	if ignored is Array:
		for mobClass: Variant in ignored:
			if mobClass is int:
				_ignored.append(mobClass)
	if not file.has_section(ESTIMATES):
		return
	for key in file.get_section_keys(ESTIMATES):
		var saved: Variant = file.get_value(ESTIMATES, key)
		if not key.is_valid_int() or saved is not Dictionary:
			continue
		var estimate := _estimateOf(int(key))
		for field in Estimate.SAVED:
			if saved.get(field) is int:
				estimate.set(field, saved[field])


func _save() -> void:
	_dirty = false
	if not savePath or not _session or not _session.playerName:
		return
	var file := ConfigFile.new()
	# os ignorados dos outros personagens continuam
	if FileAccess.file_exists(savePath):
		file.load(savePath)
	file.set_value(IGNORED, _session.playerName, _ignored)
	for key in _estimates:
		var saved := {}
		for field in Estimate.SAVED:
			if _estimates[key].get(field):
				saved[field] = int(_estimates[key].get(field))
		# sem nada, tira a chave (a estimativa descartada)
		file.set_value(ESTIMATES, str(key), saved if saved else null)
	var err := file.save(savePath)
	if err:
		push_warning('TmwMobMemory: não consegui salvar %s (%s).' % [savePath, error_string(err)])
