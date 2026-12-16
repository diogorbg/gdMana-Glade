class_name TmwMob
extends TmwBeing
## Monstro do TMW no cliente: desenha os sprites que o monsters.xml dá para a
## classe [member monster] (com a tinta e os efeitos de partículas) e anda pelo caminho que recebe em
## [method walk], de ponto em ponto, como o cliente que recebe o caminho do
## servidor. Não decide para onde ir: quem decide é quem chama o walk. O nome,
## o destaque, a seleção e a área do mouse vêm do [TmwBeing]. Para a ordem por
## Y, ponha o monstro no mapa com [method TmxMap.addBeing].

## Chegou ao fim do caminho do [method walk].
signal arrived(mob: TmwMob)

## Classe do monstro: o id do mob_db (ex.: 1002 = Verme). O monsters.xml soma
## o offset dele aos ids.
var monster: int:
	get:
		return (model as GladeMob).mobClass
	set(value):
		(model as GladeMob).mobClass = value
## O id do monstro no servidor.
var mobId: int:
	get:
		return (model as GladeMob).mobId
	set(value):
		(model as GladeMob).mobId = value
## Velocidade em pixels por segundo (no mob_db, a velocidade é em ms por tile).
@export var speed := 32.0 / 0.15

## Em fúria: os sprites ficam avermelhados. Antes de entrar na cena.
var furious := false

## Direção do sprite: down, left, up ou right.
var direction := 'down'

const MONSTERS_XML := 'monsters.xml'
## O tom dos sprites de quem está em fúria.
const FURIOUS_COLOR := Color(1.0, 0.55, 0.5)

## classe → {name, sprites: [[xml, tinta, variante], ...], effects: [xml, ...]} (lido uma vez)
static var _db: Dictionary[int, Dictionary] = {}

var _sprites: Array[TmwSprite] = []
var _path := PackedVector2Array()
## Até quando (Time.get_ticks_msec()) a animação do golpe fica na tela (ver attack).
var _attackUntil := 0


## Dados de uma classe: {name, sprites: [[xml, tinta, variante], ...], effects: [xml, ...]}
## (vazio = o monsters.xml não tem).
static func infoOf(id: int) -> Dictionary:
	if _db.is_empty():
		_loadDb()
	return _db.get(id, {})


static func _loadDb() -> void:
	var root := TmxMap.readXml(TmwData.path(MONSTERS_XML))
	if root == null:
		push_error('TmwMob: monsters.xml não encontrado: %s' % TmwData.path(MONSTERS_XML))
		return
	var offset := root.attrInt('offset')
	var spritesDir := TmwData.path('graphics/sprites')
	for node in root.children:
		if node.name != 'monster':
			continue
		var sprites := []
		for s in node.children:
			if s.name == 'sprite':
				var text := s.text.strip_edges()
				sprites.append([spritesDir.path_join(text.get_slice('|', 0)),
						text.get_slice('|', 1) if text.contains('|') else '', s.attrInt('variant')])
		_db[node.attrInt('id') + offset] = {'name': node.attr('name'), 'sprites': sprites,
				'effects': _readEffects(node)}


func _init() -> void:
	model = GladeMob.new()


## Se a classe tem sprite no monsters.xml.
func hasSprite() -> bool:
	return not infoOf(monster).get('sprites', []).is_empty()


## Se está andando (tem caminho pela frente).
func isWalking() -> bool:
	return not _path.is_empty()


## Anda pelos pontos de [param path] (coordenadas do mapa), em linha reta de um
## para o outro, e avisa no fim com [signal arrived]. Troca o caminho atual.
func walk(path: PackedVector2Array) -> void:
	_path = path
	if _path.is_empty():
		_play('stand')


## Para onde está.
func stop() -> void:
	walk(PackedVector2Array())


## Termina o passo até o próximo ponto do caminho e para lá (parado, fica).
func stopAtNextTile() -> void:
	if isWalking():
		walk(PackedVector2Array([_path[0]]))


## O ponto final do caminho (a própria posição, parado).
func destination() -> Vector2:
	return _path[-1] if isWalking() else position


## Mostra um golpe na direção do [param point] (coordenadas do mapa), com a
## ação attack no tempo do XML, como o ManaVerse, e depois a stand. Se ela não
## cabe no [param interval] (o adelay do servidor, o tempo até o próximo golpe),
## é apertada para caber. Monstro sem a ação attack fica na stand. Andar
## interrompe.
func attack(point: Vector2, interval: float) -> void:
	var d := point - position
	if d:
		direction = _directionOf(d)
	var length := 0.0
	for s in _sprites:
		length = maxf(length, s.durationOf('attack', direction))
	if interval > 0.0:
		length = minf(length, interval)
	_attackUntil = Time.get_ticks_msec() + roundi(length * 1000.0)
	for s in _sprites:
		s.play('attack', direction, true, length)


## O corpo do monstro morto: um nó só com os sprites dele na ação dead, na
## mesma posição e direção, sem nome, área do mouse (não é mais um ser) nem efeitos. É
## o cliente quem o mostra e tira, como no ManaVerse: o servidor tira o monstro
## na hora, e ele pode renascer com o corpo ainda no chão. Quanto tempo ele fica
## é o corpseTime().
func corpse() -> Node2D:
	var node := Node2D.new()
	node.name = '%s_morto' % name
	node.position = position
	for s in _sprites:
		var copy := TmwSprite.new()
		copy.variant = s.variant
		copy.dye = s.dye
		copy.xmlPath = s.xmlPath
		copy.action = 'dead'
		copy.direction = direction
		copy.modulate = s.modulate
		node.add_child(copy)
	return node


## O tempo do corpo na tela, em segundos, como o ManaVerse (o
## removeDeadBeings): [param msPerTile] (a velocidade do monstro, em ms por
## tile) vezes os quadros da ação dead, no mínimo 10.
func corpseTime(msPerTile: int) -> float:
	var frames := 1
	for s in _sprites:
		frames = maxi(frames, s.frameCountOf('dead'))
	return msPerTile * maxi(frames, 10) / 1000.0


func _ready() -> void:
	var info := infoOf(monster)
	if info.is_empty():
		push_warning('TmwMob: monstro %d não está no monsters.xml' % monster)
	if not displayName:
		displayName = info.get('name', '')
	var rect := Rect2()
	for entry in info.get('sprites', []):
		var s := TmwSprite.new()
		s.variant = entry[2]
		s.dye = entry[1]
		s.xmlPath = entry[0]
		if furious:
			s.modulate = FURIOUS_COLOR
		add_child(s)
		_sprites.append(s)
		rect = rect.merge(s.frameRect()) if rect.has_area() else s.frameRect()
	_addEffects(info.get('effects', []))
	_setupBeing(rect)
	_play('stand')


func _process(delta: float) -> void:
	if _path.is_empty():
		if _attackUntil and Time.get_ticks_msec() >= _attackUntil:
			_attackUntil = 0
			_play('stand')
		return
	_attackUntil = 0
	var step := speed * delta
	while step > 0.0 and not _path.is_empty():
		var d := _path[0] - position
		if d:
			direction = _directionOf(d)
		if d.length() <= step:
			position = _path[0]
			step -= d.length()
			_path.remove_at(0)
		else:
			position += d.normalized() * step
			step = 0.0
	if _path.is_empty():
		_play('stand')
		arrived.emit(self)
	else:
		_play('walk')


## Como no ManaVerse, na diagonal o sprite olha para cima ou para baixo.
static func _directionOf(d: Vector2) -> String:
	if absf(d.y) > 0.01:
		return 'up' if d.y < 0 else 'down'
	return 'left' if d.x < 0 else 'right'


func _play(action: String) -> void:
	for s in _sprites:
		s.play(action, direction)
