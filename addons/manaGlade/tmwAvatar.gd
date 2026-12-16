class_name TmwAvatar
extends Node2D
## Um jogador do TMW na tela, sem o andar: o corpo, o cabelo e o equipamento dos
## sprites do TMW, a forma de monstro e o golpe. É filho do ser que anda no mapa,
## na origem dele: o [TmwPlayer] (o deste cliente) ou o [TmwOtherPlayer].
##
## O equipamento vem do servidor. Cada posição tem uma camada (um TmwSprite), na
## ordem de desenho do ManaVerse (ver LAYERS), e o sprite do item vem do
## items.xml (o do [member gender], ou o dos dois).
##
## Quem o usa chama o [method animate] a cada quadro, dizendo se está andando.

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
	[Loc.FEET, 'Shoes'], [Loc.LEGS, 'Legs'], [Loc.TORSO, 'Torso'],
	[Loc.ACCESSORY_1, 'Misc1'], [Loc.ACCESSORY_2, 'Misc2'], [0, 'Hair'],
	[Loc.HEAD, 'Head'], [Loc.BACK, 'Cape'], [Loc.HANDS, 'Gloves'],
	[Loc.WEAPON, 'Weapon'], [Loc.SHIELD, 'Shield'],
]
## A camada de um item de várias posições: a primeira desta lista que ele
## ocupa (a arma de duas mãos, WEAPON | SHIELD, fica na da arma).
const LAYER_PRIORITY := [Loc.WEAPON, Loc.SHIELD, Loc.TORSO, Loc.LEGS, Loc.HEAD,
	Loc.FEET, Loc.HANDS, Loc.BACK, Loc.ACCESSORY_1, Loc.ACCESSORY_2]

## O corpo e os sprites de equipamento: "male" ou "female" (o gender do
## items.xml). Vem do PlayerSession.female.
var gender := 'male':
	set(value):
		gender = value
		if is_node_ready():
			_dress()
## O estilo do cabelo (o item -N do items.xml; 0 = sem cabelo) e a cor (o id
## do hair.xml, ver TmwHairColors). Vêm do PlayerSession (ver [method setLook]).
var hairStyle := 2:
	set(value):
		hairStyle = value
		if is_node_ready():
			_dressHair()
var hairColor := 0:
	set(value):
		hairColor = value
		if is_node_ready():
			_dressHair()

## Direção do sprite: down, left, up ou right.
var direction := 'down'
var body: TmwSprite
var hair: TmwSprite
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
## Morto (ver die): deitado na ação dead.
var dead := false
## Sentado: parado, fica na ação sit.
var sitting := false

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
	body = _newSprite('Body')
	for layer in LAYERS:
		var sprite := _newSprite(layer[1])
		if layer[0]:
			_layers[layer[0]] = sprite
		else:
			hair = sprite
	_sprites = _ownSprites.duplicate()
	_dress()


func _newSprite(layerName: String) -> TmwSprite:
	var sprite := TmwSprite.new()
	sprite.name = layerName
	add_child(sprite)
	_ownSprites.append(sprite)
	return sprite


## A animação deste quadro: o golpe, senão andar, sentar ou ficar de pé. Andar
## tira o golpe da tela.
func animate(walking: bool) -> void:
	if dead:
		return
	var now := _now()
	if walking:
		endAttack()
	else:
		_predictSwing(now)
	if _swing:
		_animateSwing(now)
	if not _swing:
		for sprite in _sprites:
			sprite.play('walk' if walking else 'sit' if sitting else 'stand', direction)


# --- O golpe ----------------------------------------------------------------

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
## servidor já deu vai até o fim (o que mata, com a flecha). Com o [param target],
## só se o golpe é nele.
func stopAttack(target: Node2D = null) -> void:
	if target and target != _nextTarget:
		return
	_nextAt = 0.0
	if _swing and not _swing.confirmed:
		_swing = null


## Para a previsão e tira o golpe da tela na hora (andou, morreu, saiu do mapa).
## O que o servidor já deu acerta agora: a flecha que ainda não saiu sai (o dano
## aparece quando ela chega), e sem flecha o dano já apareceu.
func endAttack() -> void:
	stopAttack()
	_endSwing()


## Se há um golpe na tela, também o previsto.
func isSwinging() -> bool:
	return _swing != null


## Se há na tela um golpe que o servidor já deu.
func isHitting() -> bool:
	return _swing != null and _swing.confirmed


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
		swing.missile = TmwMissile.fire(_being(), swing.target, swing.weapon.missile, swing.weapon.missileZ, swing.weapon.missileSpeed,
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


## O servidor disse que ele morreu: fica deitado (a ação dead) até o [method revive].
func die() -> void:
	dead = true
	endAttack()
	for sprite in _sprites:
		sprite.play('dead', direction)


## Volta a ficar de pé.
func revive() -> void:
	dead = false
	for sprite in _sprites:
		sprite.play('stand', direction)


## Tem a assinatura do PlayerSession.sitChanged.
func setSitting(on: bool) -> void:
	sitting = on


# --- O que ele veste --------------------------------------------------------

## Mostra o personagem inteiro, no lugar do que havia: o gênero, a aparência (as
## PlayerSession.LOOK_VARS das [param vars]; a que falta fica como está) e o
## [param equipment] (o item de cada posição, por um bit de ItemRes.Loc).
func wear(female: bool, vars: Dictionary, equipment: Dictionary) -> void:
	for type: int in PlayerSession.LOOK_VARS:
		if PlayerSession.LOOK_VARS[type] in vars:
			setLook(type as Look, vars[PlayerSession.LOOK_VARS[type]])
	var positions: Dictionary[int, int] = {}
	for loc: int in equipment:
		positions[equipment[loc]] = positions.get(equipment[loc], 0) | loc
	_items.clear()
	for item in positions:
		var layer := _layerOf(positions[item])
		if layer:
			_items[layer] = item
	gender = 'female' if female else 'male'


## Mostra o [param item] no corpo, na camada das posições [param pos] (a soma
## dos bits de ItemRes.Loc), ou tira ele de lá se [param equipped] é falso.
## Tem a assinatura do PlayerSession.equipChanged, para ligar direto:
##   session.equipChanged.connect(player.avatar.equip)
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
##   session.lookChanged.connect(player.avatar.setLook)
func setLook(type: Look, value: int) -> void:
	match type:
		Look.HAIR: hairStyle = value
		Look.HAIR_COLOR: hairColor = value


## Toma a forma do monstro [param mobClass] (os sprites do monsters.xml, como o
## [TmwMob]), ou volta à do jogador com 0. A forma esconde o corpo, o cabelo e o
## equipamento, que continuam mudando por baixo e voltam com ela. Tem a
## assinatura do PlayerSession.transformChanged, para ligar direto:
##   session.transformChanged.connect(player.avatar.setForm)
func setForm(mobClass: int) -> void:
	if mobClass == form:
		return
	endAttack()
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
		push_warning('TmwAvatar: o monstro %d não tem sprite no monsters.xml; o jogador fica com a forma dele.' % mobClass)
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
	var d := point - _being().position
	if d:
		direction = ('left' if d.x < 0 else 'right') if absf(d.x) > absf(d.y) else ('up' if d.y < 0 else 'down')


## Vira para onde [param way] (de tamanho 1) aponta.
func turn(way: Vector2) -> void:
	direction = _directionOf(way)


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
			push_warning('TmwAvatar: sprite do item %d não encontrado: %s' % [item, sprite[0]])
			return []
	return []


func _layerOf(pos: int) -> int:
	for loc: int in LAYER_PRIORITY:
		if pos & loc:
			return loc
	return 0


## O ser de quem é o visual: é ele que está no mapa.
func _being() -> Node2D:
	return get_parent() as Node2D


## Na diagonal, mantém a direção atual se ela é uma das duas; no analógico, o
## eixo mais inclinado decide.
func _directionOf(input: Vector2) -> String:
	var horizontal := 'left' if input.x < 0 else 'right'
	var vertical := 'up' if input.y < 0 else 'down'
	if absf(absf(input.x) - absf(input.y)) < 0.2 and direction in [horizontal, vertical]:
		return direction
	return horizontal if absf(input.x) > absf(input.y) else vertical
