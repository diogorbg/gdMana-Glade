class_name TmwPlayer
extends CharacterBody2D
## Jogador do TMW andando livre pelo mapa, pelas ações move_left/right/up/down
## do projeto (teclado e controle, com o analógico), com o corpo, o cabelo e o
## equipamento dos sprites do TMW. A origem do nó é o centro do tile, e a
## colisão é um círculo pequeno nela; o pé dos sprites fica
## [constant TmwSprite.FOOT_Y] abaixo (a borda de baixo do tile, como no
## ManaVerse). Para ficar na frente ou atrás
## das árvores e casas, ponha o jogador no mapa com [method TmxMap.addBeing].
##
## O equipamento vem do servidor: ligue o PlayerSession.equipChanged ao
## [method equip]. Cada posição tem uma camada (um TmwSprite), na ordem de
## desenho do ManaVerse (ver LAYERS), e o sprite do item vem do items.xml
## (o do [member gender], ou o dos dois).
##
## Também anda sozinho por um caminho (ex.: o do clique, pelo
## [method TmxMap.findPath]): ver [method walk]. As ações move_* têm a
## preferência e cancelam o caminho (ver [method isWalkingByInput]).
##
## Segurando a ação move_grid (Alt), anda de tile em tile, de centro a centro
## (8 direções): ver [method _gridVelocity]. Segurando a sit, as move_* só o viram.

## Chegou ao fim do caminho do [method walk] (ou parou numa parede).
signal arrived

const Loc = ItemRes.Loc
const Look = PlayerSession.Look
## O corpo e o cabelo são itens de id negativo do items.xml (racesprite e
## hairsprite, como no ManaVerse): o corpo é fixo, e o cabelo é o item
## -[member hairStyle].
const BODY := -100
## As camadas do equipamento, de trás para a frente, como no ManaVerse com o
## tmwa (os slots do net/tmwa/sprite.h): [posição, nome do nó]. A posição 0 é
## o cabelo, que fica entre os acessórios e a cabeça. A munição não aparece.
const LAYERS := [
	[Loc.SHOES, 'Shoes'], [Loc.LEGS, 'Legs'], [Loc.TORSO, 'Torso'],
	[Loc.MISC1, 'Misc1'], [Loc.MISC2, 'Misc2'], [0, 'Hair'],
	[Loc.HEAD, 'Head'], [Loc.CAPE, 'Cape'], [Loc.GLOVES, 'Gloves'],
	[Loc.WEAPON, 'Weapon'], [Loc.SHIELD, 'Shield'],
]
## A camada de um item de várias posições: a primeira desta lista que ele
## ocupa (a arma de duas mãos, WEAPON | SHIELD, fica na da arma).
const LAYER_PRIORITY := [Loc.WEAPON, Loc.SHIELD, Loc.TORSO, Loc.LEGS, Loc.HEAD,
	Loc.SHOES, Loc.GLOVES, Loc.CAPE, Loc.MISC1, Loc.MISC2]

## Velocidade em pixels por segundo (no TMW, 1 tile a cada 150 ms). Com o
## analógico, inclinar pouco anda mais devagar.
@export var speed := 32.0 / 0.15
## Desligado, o jogador fica parado (ex.: durante uma conversa).
@export var canWalk := true
## Desligado, ele não segue as ações move_* (quem digita no chat), só o caminho.
var readKeys := true
## O tamanho do tile: o passo na grade (move_grid).
@export var tileSize := Vector2(32, 32)
## O corpo e os sprites de equipamento: "male" ou "female" (o gender do
## items.xml). Vem do PlayerSession.female.
@export_enum('male', 'female') var gender := 'male':
	set(value):
		gender = value
		if is_node_ready():
			_dress()
## O estilo do cabelo (o item -N do items.xml; 0 = sem cabelo) e a cor (o id
## do hair.xml, ver TmwHairColors). Vêm do PlayerSession (ver [method setLook]).
@export var hairStyle := 2:
	set(value):
		hairStyle = value
		if is_node_ready():
			_dressHair()
@export var hairColor := 0:
	set(value):
		hairColor = value
		if is_node_ready():
			_dressHair()

@onready var body: TmwSprite = $Body
@onready var hair: TmwSprite = $Hair
@onready var camera: Camera2D = $Camera2D
@onready var hpBar: TmwHpBar = $HpBar

## Direção do sprite: down, left, up ou right.
var direction := 'down'
## A camada de cada posição (as de LAYERS, menos o cabelo).
var _layers: Dictionary[int, TmwSprite] = {}
## O item mostrado em cada camada, pela posição dela.
var _items: Dictionary[int, int] = {}
## Os sprites na tela, de trás para a frente: os do jogador (o corpo primeiro)
## ou, na forma de monstro, os do monstro.
var _sprites: Array[TmwSprite] = []
## Os sprites do jogador, que a forma de monstro esconde.
var _ownSprites: Array[TmwSprite] = []
## A classe do monstro cuja forma o jogador tem (0 = a dele). Ver [method setForm].
var form := 0
## Os pontos que faltam do caminho do walk.
var _path := PackedVector2Array()
## Segundos andando pelo caminho sem sair do lugar (ver STUCK_TIME).
var _stuckFor := 0.0
## Morto (ver die): deitado na ação dead, sem andar.
var dead := false
## Sentado (o PlayerSession.sitting): parado, fica na ação sit.
var sitting := false
## As move_* só viram o jogador: a ação sit está segurada, ou foi solta antes
## delas (senão, ele andaria e levantaria).
var _turning := false
## O passo na grade em andamento: o centro do tile aonde ele vai.
var _stepping := false
var _stepTarget := Vector2.ZERO
## Quando virou na grade (-1 = não virou): só anda depois de TURN_TIME.
var _turnedAt := -1.0

## Na grade, a direção nova só vira o jogador (como o Alt do ManaVerse); se
## continua segurada por este tempo, ele anda.
const TURN_TIME := 0.12

## Andando pelo caminho e sem sair do lugar por este tempo (ex.: preso num
## canto de parede), desiste do caminho.
const STUCK_TIME := 0.3

## O quadro do impacto de cada ação de golpe: o índice, na animação, do quadro
## em que o golpe acerta (o soco esticado, a flecha solta). Os de antes são a
## preparação, e os de depois, a volta. Os XML do TMW não marcam isso; ação
## fora da tabela = o último quadro.
const IMPACT_FRAME := {'attack': 3, 'attack_bow': 4}
## O golpe que não deu para prever (o primeiro) mostra só os últimos
## SHORT_WINDUP_FRAMES quadros da preparação, em SHORT_WINDUP segundos,
## para o impacto ficar perto do número do dano, que sai na hora.
const SHORT_WINDUP_FRAMES := 2
const SHORT_WINDUP := 0.06
## Quanto o quadro do impacto (e os de depois dele) fica na tela.
const IMPACT_HOLD := 0.15
## O golpe previsto espera o do servidor no último quadro da preparação até
## este tempo depois da hora prevista; sem ele, desiste e para de prever.
const SWING_WAIT := 0.2

## Um golpe na tela (ver attack).
class Swing:
	var action := 'attack'
	var target: Node2D
	## O quadro em que a preparação começa e o do impacto.
	var firstFrame := 0
	var impactFrame := 0
	## Em segundos (o _now): o começo da preparação e o impacto, e quanto o
	## impacto fica na tela.
	var start := 0.0
	var impact := 0.0
	var hold := 0.0
	## O servidor já mandou o golpe (o previsto começa sem).
	var confirmed := false
	## A arma, se ela atira (null = sem projétil), e a flecha depois de solta.
	var weapon: TmwItems.Info
	var fired := false
	var missile: TmwMissile
	## O que fazer quando o golpe acerta (ver attack).
	var onHit := Callable()

## O golpe na tela. null = nenhum.
var _swing: Swing
## A previsão do próximo golpe do ataque contínuo: a hora em que o servidor
## deve golpear (0 = não prevê), o alvo e o tempo da preparação e do impacto
## (já apertados para caber no intervalo).
var _nextAt := 0.0
var _nextTarget: Node2D
var _nextWindup := 0.0
var _nextHold := 0.0


func _ready() -> void:
	_sprites = [body]
	for layer in LAYERS:
		var sprite := hair
		if layer[0]:
			sprite = TmwSprite.new()
			sprite.name = layer[1]
			add_child(sprite)
			_layers[layer[0]] = sprite
		move_child(sprite, body.get_index() + _sprites.size())
		_sprites.append(sprite)
	_ownSprites = _sprites.duplicate()
	_dress()


func _physics_process(delta: float) -> void:
	if dead:
		return
	var input := _inputDirection()
	_turning = Input.is_action_pressed('sit') or (_turning and input != Vector2.ZERO)
	if _turning:
		if input and not _swing:
			direction = _directionOf(input.normalized())
		input = Vector2.ZERO
	if input:
		_path.clear()
	velocity = input * speed
	var onGrid := false
	if canWalk and _path:
		velocity = _pathVelocity(delta)
	elif _stepping or (canWalk and readKeys and Input.is_action_pressed('move_grid')):
		# o passo começado vai até o centro do tile, mesmo soltando o Alt
		onGrid = true
		var holding := readKeys and Input.is_action_pressed('move_grid')
		velocity = _gridVelocity(input if holding else Vector2.ZERO, delta) if canWalk else Vector2.ZERO
	move_and_slide()
	if velocity and not onGrid:
		direction = _directionOf(velocity.normalized())
	var walked := get_real_velocity().length() > 1.0
	if _stepping and canWalk and not walked:
		_stepping = false  # algo no caminho (a parede foi conferida antes)
	if _path:
		_stuckFor = 0.0 if walked or not canWalk else _stuckFor + delta
		if _stuckFor >= STUCK_TIME:
			stop()
			arrived.emit()
	# contra a parede, sem deslizar, ele fica parado (como no TMW). O golpe
	# fica até o fim, a não ser que ele ande
	var now := _now()
	if walked:
		_interruptSwing()
	else:
		_predictSwing(now)
	if _swing:
		_animateSwing(now)
	if not _swing:
		for sprite in _sprites:
			sprite.play('walk' if walked else 'sit' if sitting else 'stand', direction)


## A direção das ações move_* (zero = nenhuma, ou ele não pode andar).
func _inputDirection() -> Vector2:
	return Input.get_vector('move_left', 'move_right', 'move_up', 'move_down') if canWalk and readKeys and not dead else Vector2.ZERO


## Se as ações move_* estão fazendo ele andar agora (e não só virar).
func isWalkingByInput() -> bool:
	return _inputDirection() != Vector2.ZERO and not (_turning or Input.is_action_pressed('sit'))


## O servidor deu um golpe no [param target] (até o que errou): mostra o golpe,
## com a ação de golpe da arma em todas as camadas (o attack-action do
## items.xml, ex.: attack_bow no arco; sem arma ou sem ele, attack, como o
## Being::getWeaponAttackAction do ManaVerse). A camada da arma, no TMW, quase
## sempre só tem essa ação. A arma que tem projétil no items.xml (o arco)
## atira nele no quadro do impacto (o TmwMissile), e só no golpe do servidor:
## a flecha é o aviso do golpe, e nunca voa sem dano.
##
## Diferente do ManaVerse, que começa a animação na deixa do servidor (o
## impacto chega depois do dano), o golpe acerta o quadro do impacto (ver
## IMPACT_FRAME) com o servidor:
## - O golpe que não foi previsto tem a preparação curta (SHORT_WINDUP).
## - No ataque contínuo, o próximo golpe vem [param interval] segundos depois
##   (o adelay), e a preparação começa antes, para o impacto cair na hora dele.
##   Se o golpe vem antes, pula para o impacto; se demora, espera no fim da
##   preparação até SWING_WAIT; se não vem, desiste. Andar, morrer e o
##   [method stopAttack] param a previsão.
## A preparação e o impacto ficam no tempo do XML, apertados se não cabem no
## [param interval]. Andar tira o golpe da tela, mas a flecha que ainda não
## saiu sai na hora.
##
## [param onHit] é chamado quando o golpe acerta, para mostrar o dano (e a
## morte): na hora, ou, com projétil, quando a flecha chega.
func attack(target: Node2D, interval: float, onHit := Callable()) -> void:
	var now := _now()
	var swing := _swing
	if swing and (swing.confirmed or swing.target != target):
		_endSwing()
		swing = null
	if swing:
		swing.impact = now  # o previsto: o impacto é agora
	else:
		faceTo(target.position)
		swing = _newSwing(target)
		var kShort := _squeeze(SHORT_WINDUP + IMPACT_HOLD, interval)
		swing.firstFrame = maxi(0, swing.impactFrame - SHORT_WINDUP_FRAMES)
		swing.start = now
		swing.impact = now + (SHORT_WINDUP * kShort if swing.firstFrame < swing.impactFrame else 0.0)
		swing.hold = IMPACT_HOLD * kShort
		_swing = swing
	swing.confirmed = true
	swing.onHit = onHit
	if not swing.weapon:
		_notifyHit(swing)
	# o próximo golpe do ataque contínuo
	var windup := _windupOf(swing)
	var k := _squeeze(windup + IMPACT_HOLD, interval)
	_nextAt = now + interval if interval > 0.0 else 0.0
	_nextTarget = target
	_nextWindup = windup * k
	_nextHold = IMPACT_HOLD * k
	_animateSwing(now)


## Para de prever o próximo golpe e tira da tela o previsto que ainda não
## aconteceu (o ataque acabou: trocou de alvo, o alvo morreu). O golpe que o
## servidor já deu vai até o fim (o que mata, com a flecha).
func stopAttack() -> void:
	_nextAt = 0.0
	if _swing and not _swing.confirmed:
		_swing = null


## Andou: para a previsão e tira o golpe da tela na hora. O que o servidor já
## deu acerta agora: a flecha que ainda não saiu sai (o dano aparece quando
## ela chega), e sem flecha o dano já apareceu.
func _interruptSwing() -> void:
	stopAttack()
	_endSwing()


## Um golpe da arma equipada no [param target], com a ação e o quadro do impacto.
func _newSwing(target: Node2D) -> Swing:
	var swing := Swing.new()
	swing.target = target
	# na forma de monstro, a arma não aparece: o golpe é o attack dele, sem flecha
	var weapon: int = _items.get(Loc.WEAPON, 0) if not form else 0
	var info := TmwItems.infoOf(weapon) if weapon else null
	swing.action = info.attackAction if info else 'attack'
	swing.weapon = info if info and info.missile else null
	var frames := _lead().frameCountOf(swing.action, direction)
	swing.impactFrame = clampi(IMPACT_FRAME.get(swing.action, frames - 1), 0, maxi(0, frames - 1))
	return swing


## Começa o golpe previsto do ataque contínuo, se está na hora da preparação.
func _predictSwing(now: float) -> void:
	if not _nextAt or _swing:
		return
	if not (is_instance_valid(_nextTarget) and _nextTarget.is_visible_in_tree()):
		_nextAt = 0.0
		return
	if now < _nextAt - _nextWindup:
		return
	faceTo(_nextTarget.position)
	var swing := _newSwing(_nextTarget)
	swing.start = now
	swing.impact = maxf(_nextAt, now)
	swing.hold = _nextHold
	_swing = swing
	_nextAt = 0.0  # o próximo vem do attack, quando o servidor confirmar


## Mostra o quadro do golpe na hora [param now], solta a flecha no impacto e
## tira o golpe quando ele acaba (ou quando o previsto desiste).
func _animateSwing(now: float) -> void:
	var swing := _swing
	if now < swing.impact:
		_showFrame(swing.action, _windupFrame(swing, now))
	elif swing.confirmed:
		_fireMissile(swing)
		if now >= swing.impact + swing.hold:
			_swing = null
			return
		# o impacto e a volta (os quadros depois dele), no tempo do hold
		var rest := _lead().frameCountOf(swing.action, direction) - swing.impactFrame
		var i := swing.impactFrame
		if swing.hold > 0.0:
			i += floori((now - swing.impact) / swing.hold * rest)
		_showFrame(swing.action, i)
	elif now < swing.impact + SWING_WAIT:
		# o previsto espera o servidor no fim da preparação
		_showFrame(swing.action, maxi(swing.firstFrame, swing.impactFrame - 1))
	else:
		# o servidor não golpeou (o alvo morreu, saiu do alcance, parede no
		# meio): desiste e para de prever
		_swing = null
		_nextAt = 0.0


## Solta a flecha do golpe confirmado (uma vez só) e liga o onHit à
## chegada dela. Sem projétil, não faz nada (o dano já apareceu).
func _fireMissile(swing: Swing) -> void:
	if not swing.weapon or swing.fired:
		return
	swing.fired = true
	if is_instance_valid(swing.target) and swing.target.is_visible_in_tree():
		swing.missile = TmwMissile.fire(self, swing.target, swing.weapon.missile, swing.weapon.missileZ, swing.weapon.missileSpeed,
				swing.weapon.missileDieDistance, swing.weapon.missileLifetime)
	_notifyHit(swing)


## O quadro da preparação na hora [param now]: os quadros do primeiro até o
## do impacto, no tempo do XML esticado ou apertado entre o início e o impacto.
func _windupFrame(swing: Swing, now: float) -> int:
	var delays := _lead().delaysOf(swing.action, direction)
	var end := mini(swing.impactFrame, delays.size())
	var total := 0.0
	for i in range(swing.firstFrame, end):
		total += delays[i]
	var fraction := clampf((now - swing.start) / (swing.impact - swing.start), 0.0, 1.0) if swing.impact > swing.start else 1.0
	if total <= 0.0:
		return swing.firstFrame + floori(fraction * (end - swing.firstFrame))
	var t := fraction * total
	for i in range(swing.firstFrame, end):
		if t < delays[i]:
			return i
		t -= delays[i]
	return maxi(swing.firstFrame, end - 1)


## A preparação inteira do golpe no tempo do XML (do quadro 0 ao do impacto).
func _windupOf(swing: Swing) -> float:
	var delays := _lead().delaysOf(swing.action, direction)
	var total := 0.0
	for i in mini(swing.impactFrame, delays.size()):
		total += delays[i]
	return total


## Quanto apertar um golpe de [param duration] segundos para caber no
## [param interval] (1 = cabe; sem intervalo, não aperta).
func _squeeze(duration: float, interval: float) -> float:
	return minf(1.0, interval / duration) if interval > 0.0 and duration > 0.0 else 1.0


## O golpe confirmado acertou: chama o onHit, na hora ou, com a flecha
## ainda voando, quando ela chegar.
func _notifyHit(swing: Swing) -> void:
	if not swing.onHit.is_valid():
		return
	# a que acabou neste quadro ainda está na árvore, mas já avisou o finished
	if is_instance_valid(swing.missile) and swing.missile.is_inside_tree() and not swing.missile.is_queued_for_deletion():
		swing.missile.finished.connect(swing.onHit, CONNECT_ONE_SHOT)
	else:
		swing.onHit.call()
	swing.onHit = Callable()


## Tira o golpe da tela. O confirmado cuja flecha ainda não saiu atira agora.
func _endSwing() -> void:
	var swing := _swing
	_swing = null
	if swing and swing.confirmed:
		_fireMissile(swing)
		_notifyHit(swing)


func _showFrame(action: String, index: int) -> void:
	for sprite in _sprites:
		sprite.showFrame(action, direction, index)


## A hora, em segundos, para o golpe.
static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## O servidor disse que ele morreu (PlayerSession.died): esquece o caminho e
## fica deitado (a ação dead), sem andar, até o [method revive].
func die() -> void:
	dead = true
	stop()
	velocity = Vector2.ZERO
	_nextAt = 0.0
	_endSwing()
	for sprite in _sprites:
		sprite.play('dead', direction)


## Volta a ficar de pé (o PlayerSession.respawned).
func revive() -> void:
	dead = false
	for sprite in _sprites:
		sprite.play('stand', direction)


## Tem a assinatura do PlayerSession.sitChanged.
func setSitting(on: bool) -> void:
	sitting = on


## Anda sozinho pelos [param path] (coordenadas do mapa, ex.: os centros dos
## tiles do caminho), em linha reta de um para o outro, e avisa no fim com
## [signal arrived]. Troca o caminho atual. Só anda com [member canWalk].
func walk(path: PackedVector2Array) -> void:
	_path = path
	_stuckFor = 0.0
	_stepping = false


## Esquece o caminho do [method walk] e o passo na grade (fica onde está).
func stop() -> void:
	_path.clear()
	_stepping = false


## Se está andando por um caminho do [method walk].
func isFollowingPath() -> bool:
	return not _path.is_empty()


## O ponto final do caminho (o próprio lugar, sem caminho).
func destination() -> Vector2:
	return _path[-1] if _path else position


## A velocidade para o próximo ponto do caminho. Chegando num ponto do meio,
## já vira para o seguinte; no último, para em cima dele (e avisa o arrived).
func _pathVelocity(delta: float) -> Vector2:
	var step := speed * delta
	while _path:
		var remaining := _path[0] - position
		if _path.size() == 1:
			if remaining.length() < 0.5:
				stop()
				arrived.emit()
				return Vector2.ZERO
			return remaining.normalized() * minf(speed, remaining.length() / delta)
		if remaining.length() > step:
			return remaining.normalized() * speed
		_path.remove_at(0)
	return Vector2.ZERO


## A velocidade na grade (com move_grid), de tile em tile como no ManaVerse.
## A direção nova primeiro só vira o jogador; segurada por TURN_TIME (ou já
## virado para ela), ele anda um tile, do centro do tile em que está ao do
## vizinho. Na diagonal, só passa com os dois vizinhos livres (o círculo
## encosta na quina), como o can_move do tmwa. Seguindo na mesma direção, os
## passos emendam sem parar no centro.
func _gridVelocity(input: Vector2, delta: float) -> Vector2:
	if _stepping:
		var remaining := _stepTarget - position
		if remaining.length() > tileSize.length() * 2.0:
			_stepping = false  # foi levado para outro lugar (o warp)
		elif remaining.length() > speed * delta:
			return remaining.normalized() * speed
		else:
			_stepping = false
			position = _stepTarget
	var d := _gridDirection(input)
	if not d:
		_turnedAt = -1.0
		return Vector2.ZERO
	var newDirection := _directionOf(d)
	if newDirection != direction:
		direction = newDirection
		_turnedAt = _now()
	if _turnedAt >= 0.0 and _now() - _turnedAt < TURN_TIME:
		return Vector2.ZERO
	var target := ((position / tileSize).floor() + Vector2(0.5, 0.5) + d) * tileSize
	var motion := target - position
	var parent := get_parent() as CanvasItem
	if test_move(global_transform, parent.get_global_transform().basis_xform(motion) if parent else motion):
		return Vector2.ZERO  # parede: só vira
	_stepping = true
	_stepTarget = target
	return motion.normalized() * speed


## A direção de um passo na grade (cada eixo -1, 0 ou 1; zero = nenhuma): a
## mais perto das 8, para o analógico.
static func _gridDirection(input: Vector2) -> Vector2:
	if input.length() < 0.5:
		return Vector2.ZERO
	return Vector2.from_angle(snappedf(input.angle(), PI / 4)).round()


## Mostra o [param item] no corpo, na camada das posições [param pos] (a soma
## dos bits de ItemRes.Loc), ou tira ele de lá se [param equipped] é falso.
## Tem a assinatura do PlayerSession.equipChanged, para ligar direto:
##   session.equipChanged.connect(player.equip)
func equip(item: int, pos: int, equipped := true) -> void:
	var loc := _layerOf(pos)
	if not loc:
		return  # munição: não aparece
	if equipped:
		_items[loc] = item
	elif _items.get(loc) == item:
		_items.erase(loc)
	else:
		return  # a camada já mostra outro item
	_showItem(loc)


## Muda uma parte da aparência. Tem a assinatura do
## PlayerSession.lookChanged, para ligar direto:
##   session.lookChanged.connect(player.setLook)
func setLook(type: Look, value: int) -> void:
	match type:
		Look.HAIR: hairStyle = value
		Look.HAIR_COLOR: hairColor = value


## Toma a forma do monstro [param mobClass] (os sprites do monsters.xml, como o
## [TmwMob]), ou volta à do jogador com 0. A forma esconde o corpo, o cabelo e o
## equipamento, que continuam mudando por baixo e voltam com ela. Tem a
## assinatura do PlayerSession.transformChanged, para ligar direto:
##   session.transformChanged.connect(player.setForm)
func setForm(mobClass: int) -> void:
	if mobClass == form:
		return
	_swing = null
	_nextAt = 0.0
	for sprite in _sprites:
		if sprite not in _ownSprites:
			sprite.queue_free()
	form = mobClass
	_sprites = []
	for entry: Array in TmwMob.infoOf(mobClass).get('sprites', []) if mobClass else []:
		var sprite := TmwSprite.new()
		sprite.variant = entry[2]
		sprite.dye = entry[1]
		sprite.xmlPath = entry[0]
		add_child(sprite)
		move_child(sprite, body.get_index())
		_sprites.append(sprite)
	if mobClass and _sprites.is_empty():
		push_warning('TmwPlayer: o monstro %d não tem sprite no monsters.xml; o jogador fica com a forma dele.' % mobClass)
	var own := _sprites.is_empty()
	for sprite in _ownSprites:
		sprite.visible = own
	if own:
		_sprites = _ownSprites.duplicate()
	for sprite in _sprites:
		sprite.play('dead' if dead else 'stand', direction, true)


## O sprite que dá os quadros e os tempos do golpe: o corpo, ou o primeiro do
## monstro na forma dele.
func _lead() -> TmwSprite:
	return _sprites[0] if _sprites else body


## Vira para um ponto do mapa (ex.: o NPC com quem vai conversar).
func faceTo(point: Vector2) -> void:
	var d := point - position
	if d:
		direction = ('left' if d.x < 0 else 'right') if absf(d.x) > absf(d.y) else ('up' if d.y < 0 else 'down')


## Para onde o jogador está virado, como vetor de tamanho 1.
func facing() -> Vector2:
	match direction:
		'left': return Vector2.LEFT
		'right': return Vector2.RIGHT
		'up': return Vector2.UP
	return Vector2.DOWN


## O corpo e o cabelo do gênero e o sprite de cada camada (de novo, ao trocar o
## gênero).
func _dress() -> void:
	var sprite := _spriteOf(BODY)
	body.dye = sprite[1] if sprite else ''
	body.xmlPath = sprite[0] if sprite else ''
	_dressHair()
	for loc in _layers:
		_showItem(loc)


## O sprite do cabelo, com a tinta da cor, no mesmo passo da animação do corpo.
func _dressHair() -> void:
	var sprite := _spriteOf(-hairStyle) if hairStyle > 0 else []
	hair.dye = TmwHairColors.dyeOf(hairColor)
	hair.xmlPath = sprite[0] if sprite else ''
	hair.syncTo(body)


## Põe na camada [param loc] o sprite do item dela (ou nada), no mesmo passo
## da animação do corpo.
func _showItem(loc: int) -> void:
	var sprite := _spriteOf(_items.get(loc, 0))
	var layer := _layers[loc]
	layer.dye = sprite[1] if sprite else ''
	layer.xmlPath = sprite[0] if sprite else ''
	layer.syncTo(body)


## O sprite do item para o [member gender]: [xml, tinta], ou [] se o item não
## tem (ou o arquivo não está no projeto).
func _spriteOf(item: int) -> Array:
	var info := TmwItems.infoOf(item) if item else null
	if not info:
		return []
	for sprite: Array in info.sprites:
		if sprite[2] in ['', gender]:
			if FileAccess.file_exists(sprite[0]):
				return sprite
			push_warning('TmwPlayer: sprite do item %d não encontrado: %s' % [item, sprite[0]])
			return []
	return []


func _layerOf(pos: int) -> int:
	for loc: int in LAYER_PRIORITY:
		if pos & loc:
			return loc
	return 0


## Na diagonal, mantém a direção atual se ela é uma das duas; no analógico, o
## eixo mais inclinado decide.
func _directionOf(input: Vector2) -> String:
	var horizontal := 'left' if input.x < 0 else 'right'
	var vertical := 'up' if input.y < 0 else 'down'
	if absf(absf(input.x) - absf(input.y)) < 0.2 and direction in [horizontal, vertical]:
		return direction
	return horizontal if absf(input.x) > absf(input.y) else vertical
