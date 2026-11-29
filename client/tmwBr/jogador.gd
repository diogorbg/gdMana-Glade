extends CharacterBody2D
## Jogador do TMW andando livre pelo mapa, pelas ações move_left/right/up/down
## do projeto (teclado e controle, com o analógico), com o corpo, o cabelo e o
## equipamento dos sprites do TMW. A origem do nó é o pé (no TMW, o centro do
## tile), e a colisão é um círculo pequeno nele. Para ficar na frente ou atrás
## das árvores e casas, ponha o jogador no mapa com [method TmxMap.addBeing].
##
## O equipamento vem do servidor: ligue o PlayerServer.equipChanged ao
## [method equipar]. Cada posição tem uma camada (um TmwSprite), na ordem de
## desenho do ManaVerse (ver CAMADAS), e o sprite do item vem do items.xml
## (o do [member genero], ou o dos dois).
##
## Também anda sozinho por um caminho (ex.: o do clique, pelo
## [method TmxMap.findPath]): ver [method andarPor]. As ações move_* têm a
## preferência e cancelam o caminho (sinal [signal interrompido]).

## Chegou ao fim do caminho do [method andarPor] (ou parou numa parede).
signal chegou
## As ações move_* cancelaram o caminho do [method andarPor].
signal interrompido

const Loc = ItemRes.Loc
const BASE := 'res://client/tmwBr/graphics/sprites/player_%s_base.xml'
## As camadas do equipamento, de trás para a frente, como no ManaVerse com o
## tmwa (os slots do net/tmwa/sprite.h): [posição, nome do nó]. A posição 0 é
## o cabelo, que fica entre os acessórios e a cabeça. A munição não aparece.
const CAMADAS := [
	[Loc.SHOES, 'Pes'], [Loc.LEGS, 'Pernas'], [Loc.TORSO, 'Torso'],
	[Loc.MISC1, 'Acessorio1'], [Loc.MISC2, 'Acessorio2'], [0, 'Cabelo'],
	[Loc.HEAD, 'Cabeca'], [Loc.CAPE, 'Capa'], [Loc.GLOVES, 'Luvas'],
	[Loc.WEAPON, 'Arma'], [Loc.SHIELD, 'Escudo'],
]
## A camada de um item de várias posições: a primeira desta lista que ele
## ocupa (a arma de duas mãos, WEAPON | SHIELD, fica na da arma).
const PRIORIDADE := [Loc.WEAPON, Loc.SHIELD, Loc.TORSO, Loc.LEGS, Loc.HEAD,
	Loc.SHOES, Loc.GLOVES, Loc.CAPE, Loc.MISC1, Loc.MISC2]

## Velocidade em pixels por segundo (no TMW, 1 tile a cada 150 ms). Com o
## analógico, inclinar pouco anda mais devagar.
@export var velocidade := 32.0 / 0.15
## Desligado, o jogador fica parado (ex.: durante uma conversa).
@export var podeAndar := true
## O corpo e os sprites de equipamento: "male" ou "female" (o gender do
## items.xml). Deve ser o sex do PlayerServer.
@export_enum('male', 'female') var genero := 'male':
	set(valor):
		genero = valor
		if is_node_ready():
			_vestir()

@onready var corpo: TmwSprite = $Corpo
@onready var cabelo: TmwSprite = $Cabelo
@onready var camera: Camera2D = $Camera2D

## Direção do sprite: down, left, up ou right.
var direcao := 'down'
## A camada de cada posição (as de CAMADAS, menos o cabelo).
var _camadas: Dictionary[int, TmwSprite] = {}
## O item mostrado em cada camada, pela posição dela.
var _itens: Dictionary[int, int] = {}
## Todos os sprites, de trás para a frente (o corpo primeiro).
var _sprites: Array[TmwSprite] = []
## Os pontos que faltam do caminho do andarPor.
var _caminho := PackedVector2Array()
## Segundos andando pelo caminho sem sair do lugar (ver TRAVADO).
var _parado := 0.0
## Até quando (Time.get_ticks_msec(), em ms) a animação do golpe fica na tela
## (ver atacar).
var _golpeAte := 0
## Morto (ver morrer): deitado na ação dead, sem andar.
var morto := false

## Andando pelo caminho e sem sair do lugar por este tempo (ex.: preso num
## canto de parede), desiste do caminho.
const TRAVADO := 0.3


func _ready() -> void:
	_sprites = [corpo]
	for camada in CAMADAS:
		var sprite := cabelo
		if camada[0]:
			sprite = TmwSprite.new()
			sprite.name = camada[1]
			add_child(sprite)
			_camadas[camada[0]] = sprite
		move_child(sprite, corpo.get_index() + _sprites.size())
		_sprites.append(sprite)
	_vestir()


func _physics_process(delta: float) -> void:
	if morto:
		return
	var entrada := Input.get_vector('move_left', 'move_right', 'move_up', 'move_down') if podeAndar else Vector2.ZERO
	if entrada and _caminho:
		_caminho.clear()
		interrompido.emit()
	velocity = entrada * velocidade
	if podeAndar and _caminho:
		velocity = _velocidadeNoCaminho(delta)
	move_and_slide()
	if velocity:
		direcao = _direcaoDe(velocity.normalized())
	var andou := get_real_velocity().length() > 1.0
	if _caminho:
		_parado = 0.0 if andou or not podeAndar else _parado + delta
		if _parado >= TRAVADO:
			parar()
			chegou.emit()
	# contra a parede, sem deslizar, ele fica parado (como no TMW). O golpe
	# fica até o fim, a não ser que ele ande
	if andou or Time.get_ticks_msec() >= _golpeAte:
		_golpeAte = 0
		for sprite in _sprites:
			sprite.play('walk' if andou else 'stand', direcao)


## Mostra um golpe na direção do [param ponto] (coordenadas do mapa), com a ação
## attack de todas as camadas (a da arma, no TMW, quase sempre só tem essa
## ação), esticada para durar [param duracao] segundos (o amotion do servidor).
## Quem chama é a deixa do servidor de que o golpe aconteceu (até o que errou).
## Com o [param alvo], a arma que tem projétil no items.xml (o arco) atira nele
## (o TmwMissile, como o Being::handleAttack do ManaVerse).
func atacar(ponto: Vector2, duracao: float, alvo: Node2D = null) -> void:
	olharPara(ponto)
	_golpeAte = Time.get_ticks_msec() + roundi(duracao * 1000.0)
	for sprite in _sprites:
		sprite.play('attack', direcao, true, duracao)
	var arma: int = _itens.get(Loc.WEAPON, 0)
	var info := TmwItems.infoOf(arma) if arma and alvo else null
	if info and info.missile:
		TmwMissile.fire(self, alvo, info.missile, info.missileZ, info.missileSpeed,
				info.missileDieDistance, info.missileLifetime)


## O servidor disse que ele morreu (PlayerServer.died): esquece o caminho e
## fica deitado (a ação dead), sem andar, até o [method reviver].
func morrer() -> void:
	morto = true
	parar()
	velocity = Vector2.ZERO
	_golpeAte = 0
	for sprite in _sprites:
		sprite.play('dead', direcao)


## Volta a ficar de pé (o PlayerServer.respawned).
func reviver() -> void:
	morto = false
	for sprite in _sprites:
		sprite.play('stand', direcao)


## Anda sozinho pelos [param pontos] (coordenadas do mapa, ex.: os centros dos
## tiles do caminho), em linha reta de um para o outro, e avisa no fim com
## [signal chegou]. Troca o caminho atual. Só anda com [member podeAndar].
func andarPor(pontos: PackedVector2Array) -> void:
	_caminho = pontos
	_parado = 0.0


## Esquece o caminho do [method andarPor] (fica onde está).
func parar() -> void:
	_caminho.clear()


## Se está andando por um caminho do [method andarPor].
func andandoSozinho() -> bool:
	return not _caminho.is_empty()


## O ponto final do caminho (o próprio lugar, sem caminho).
func destino() -> Vector2:
	return _caminho[-1] if _caminho else position


## A velocidade para o próximo ponto do caminho. Chegando num ponto do meio,
## já vira para o seguinte; no último, para em cima dele (e avisa o chegou).
func _velocidadeNoCaminho(delta: float) -> Vector2:
	var passo := velocidade * delta
	while _caminho:
		var falta := _caminho[0] - position
		if _caminho.size() == 1:
			if falta.length() < 0.5:
				parar()
				chegou.emit()
				return Vector2.ZERO
			return falta.normalized() * minf(velocidade, falta.length() / delta)
		if falta.length() > passo:
			return falta.normalized() * velocidade
		_caminho.remove_at(0)
	return Vector2.ZERO


## Mostra o [param item] no corpo, na camada das posições [param pos] (a soma
## dos bits de ItemRes.Loc), ou tira ele de lá se [param equipado] é falso.
## Tem a assinatura do PlayerServer.equipChanged, para ligar direto:
##   p1.equipChanged.connect(jogador.equipar)
func equipar(item: int, pos: int, equipado := true) -> void:
	var loc := _camadaDe(pos)
	if not loc:
		return  # munição: não aparece
	if equipado:
		_itens[loc] = item
	elif _itens.get(loc) == item:
		_itens.erase(loc)
	else:
		return  # a camada já mostra outro item
	_mostrar(loc)


## Vira para um ponto do mapa (ex.: o NPC com quem vai conversar).
func olharPara(ponto: Vector2) -> void:
	var d := ponto - position
	if d:
		direcao = ('left' if d.x < 0 else 'right') if absf(d.x) > absf(d.y) else ('up' if d.y < 0 else 'down')


## Para onde o jogador está virado, como vetor de tamanho 1.
func frente() -> Vector2:
	match direcao:
		'left': return Vector2.LEFT
		'right': return Vector2.RIGHT
		'up': return Vector2.UP
	return Vector2.DOWN


## O corpo do gênero e o sprite de cada camada (de novo, ao trocar o gênero).
func _vestir() -> void:
	corpo.xmlPath = BASE % genero
	for loc in _camadas:
		_mostrar(loc)


## Põe na camada [param loc] o sprite do item dela (ou nada), no mesmo passo
## da animação do corpo.
func _mostrar(loc: int) -> void:
	var sprite := _spriteDe(_itens.get(loc, 0))
	var camada := _camadas[loc]
	camada.dye = sprite[1] if sprite else ''
	camada.xmlPath = sprite[0] if sprite else ''
	camada.syncTo(corpo)


## O sprite do item para o [member genero]: [xml, tinta], ou [] se o item não
## tem (ou o arquivo não está no projeto).
func _spriteDe(item: int) -> Array:
	var info := TmwItems.infoOf(item) if item else null
	if not info:
		return []
	for sprite: Array in info.sprites:
		if sprite[2] in ['', genero]:
			if FileAccess.file_exists(sprite[0]):
				return sprite
			push_warning('Jogador: sprite do item %d não encontrado: %s' % [item, sprite[0]])
			return []
	return []


func _camadaDe(pos: int) -> int:
	for loc: int in PRIORIDADE:
		if pos & loc:
			return loc
	return 0


## Na diagonal, mantém a direção atual se ela é uma das duas; no analógico, o
## eixo mais inclinado decide.
func _direcaoDe(entrada: Vector2) -> String:
	var horizontal := 'left' if entrada.x < 0 else 'right'
	var vertical := 'up' if entrada.y < 0 else 'down'
	if absf(absf(entrada.x) - absf(entrada.y)) < 0.2 and direcao in [horizontal, vertical]:
		return direcao
	return horizontal if absf(entrada.x) > absf(entrada.y) else vertical
