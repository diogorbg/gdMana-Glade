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
## [method equipar]. Cada posição tem uma camada (um TmwSprite), na ordem de
## desenho do ManaVerse (ver CAMADAS), e o sprite do item vem do items.xml
## (o do [member genero], ou o dos dois).
##
## Também anda sozinho por um caminho (ex.: o do clique, pelo
## [method TmxMap.findPath]): ver [method andarPor]. As ações move_* têm a
## preferência e cancelam o caminho (ver [method andandoPelasAcoes]).
##
## Segurando a ação move_grid (Alt), anda de tile em tile, de centro a centro
## (8 direções): ver [method _velocidadeNaGrade].

## Chegou ao fim do caminho do [method andarPor] (ou parou numa parede).
signal chegou

const Loc = ItemRes.Loc
## O corpo e o cabelo são itens de id negativo do items.xml (racesprite e
## hairsprite, como no ManaVerse). Fixos, enquanto o personagem não traz os dele.
const CORPO := -100
const CABELO := -2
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
## O tamanho do tile: o passo na grade (move_grid).
@export var tamanhoTile := Vector2(32, 32)
## O corpo e os sprites de equipamento: "male" ou "female" (o gender do
## items.xml). Vem do PlayerSession.female.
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
## Morto (ver morrer): deitado na ação dead, sem andar.
var morto := false
## O passo na grade em andamento: o centro do tile aonde ele vai.
var _noPasso := false
var _alvoPasso := Vector2.ZERO
## Quando virou na grade (-1 = não virou): só anda depois de TEMPO_VIRAR.
var _virouEm := -1.0

## Na grade, a direção nova só vira o jogador (como o Alt do ManaVerse); se
## continua segurada por este tempo, ele anda.
const TEMPO_VIRAR := 0.12

## Andando pelo caminho e sem sair do lugar por este tempo (ex.: preso num
## canto de parede), desiste do caminho.
const TRAVADO := 0.3

## O quadro do impacto de cada ação de golpe: o índice, na animação, do quadro
## em que o golpe acerta (o soco esticado, a flecha solta). Os de antes são a
## preparação, e os de depois, a volta. Os XML do TMW não marcam isso; ação
## fora da tabela = o último quadro.
const IMPACTO := {'attack': 3, 'attack_bow': 4}
## O golpe que não deu para prever (o primeiro) mostra só os últimos
## PREPARO_CURTO_QUADROS quadros da preparação, em PREPARO_CURTO segundos,
## para o impacto ficar perto do número do dano, que sai na hora.
const PREPARO_CURTO_QUADROS := 2
const PREPARO_CURTO := 0.06
## Quanto o quadro do impacto (e os de depois dele) fica na tela.
const SEGURA_IMPACTO := 0.15
## O golpe previsto espera o do servidor no último quadro da preparação até
## este tempo depois da hora prevista; sem ele, desiste e para de prever.
const ESPERA_GOLPE := 0.2

## Um golpe na tela (ver atacar).
class Golpe:
	var acao := 'attack'
	var alvo: Node2D
	## O quadro em que a preparação começa e o do impacto.
	var primeiro := 0
	var quadroImpacto := 0
	## Em segundos (o _agora): o começo da preparação e o impacto, e quanto o
	## impacto fica na tela.
	var inicio := 0.0
	var impacto := 0.0
	var segura := 0.0
	## O servidor já mandou o golpe (o previsto começa sem).
	var confirmado := false
	## A arma, se ela atira (null = sem projétil), e a flecha depois de solta.
	var arma: TmwItems.Info
	var atirou := false
	var flecha: TmwMissile
	## O que fazer quando o golpe acerta (ver atacar).
	var aoAcertar := Callable()

## O golpe na tela. null = nenhum.
var _golpe: Golpe
## A previsão do próximo golpe do ataque contínuo: a hora em que o servidor
## deve golpear (0 = não prevê), o alvo e o tempo da preparação e do impacto
## (já apertados para caber no intervalo).
var _proximoEm := 0.0
var _proximoAlvo: Node2D
var _proximoPreparo := 0.0
var _proximoSegura := 0.0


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
	var entrada := _entrada()
	if entrada:
		_caminho.clear()
	velocity = entrada * velocidade
	var naGrade := false
	if podeAndar and _caminho:
		velocity = _velocidadeNoCaminho(delta)
	elif _noPasso or (podeAndar and Input.is_action_pressed('move_grid')):
		# o passo começado vai até o centro do tile, mesmo soltando o Alt
		naGrade = true
		var segurando := Input.is_action_pressed('move_grid')
		velocity = _velocidadeNaGrade(entrada if segurando else Vector2.ZERO, delta) if podeAndar else Vector2.ZERO
	move_and_slide()
	if velocity and not naGrade:
		direcao = _direcaoDe(velocity.normalized())
	var andou := get_real_velocity().length() > 1.0
	if _noPasso and podeAndar and not andou:
		_noPasso = false  # algo no caminho (a parede foi conferida antes)
	if _caminho:
		_parado = 0.0 if andou or not podeAndar else _parado + delta
		if _parado >= TRAVADO:
			parar()
			chegou.emit()
	# contra a parede, sem deslizar, ele fica parado (como no TMW). O golpe
	# fica até o fim, a não ser que ele ande
	var agora := _agora()
	if andou:
		_interromperGolpe()
	else:
		_preverGolpe(agora)
	if _golpe:
		_animarGolpe(agora)
	if not _golpe:
		for sprite in _sprites:
			sprite.play('walk' if andou else 'stand', direcao)


## A direção das ações move_* (zero = nenhuma, ou ele não pode andar).
func _entrada() -> Vector2:
	return Input.get_vector('move_left', 'move_right', 'move_up', 'move_down') if podeAndar and not morto else Vector2.ZERO


## Se as ações move_* estão mandando nele agora.
func andandoPelasAcoes() -> bool:
	return _entrada() != Vector2.ZERO


## O servidor deu um golpe no [param alvo] (até o que errou): mostra o golpe,
## com a ação de golpe da arma em todas as camadas (o attack-action do
## items.xml, ex.: attack_bow no arco; sem arma ou sem ele, attack, como o
## Being::getWeaponAttackAction do ManaVerse). A camada da arma, no TMW, quase
## sempre só tem essa ação. A arma que tem projétil no items.xml (o arco)
## atira nele no quadro do impacto (o TmwMissile), e só no golpe do servidor:
## a flecha é o aviso do golpe, e nunca voa sem dano.
##
## Diferente do ManaVerse, que começa a animação na deixa do servidor (o
## impacto chega depois do dano), o golpe acerta o quadro do impacto (ver
## IMPACTO) com o servidor:
## - O golpe que não foi previsto tem a preparação curta (PREPARO_CURTO).
## - No ataque contínuo, o próximo golpe vem [param intervalo] segundos depois
##   (o adelay), e a preparação começa antes, para o impacto cair na hora dele.
##   Se o golpe vem antes, pula para o impacto; se demora, espera no fim da
##   preparação até ESPERA_GOLPE; se não vem, desiste. Andar, morrer e o
##   [method pararAtaque] param a previsão.
## A preparação e o impacto ficam no tempo do XML, apertados se não cabem no
## [param intervalo]. Andar tira o golpe da tela, mas a flecha que ainda não
## saiu sai na hora.
##
## [param aoAcertar] é chamado quando o golpe acerta, para mostrar o dano (e a
## morte): na hora, ou, com projétil, quando a flecha chega.
func atacar(alvo: Node2D, intervalo: float, aoAcertar := Callable()) -> void:
	var agora := _agora()
	var g := _golpe
	if g and (g.confirmado or g.alvo != alvo):
		_encerrarGolpe()
		g = null
	if g:
		g.impacto = agora  # o previsto: o impacto é agora
	else:
		olharPara(alvo.position)
		g = _novoGolpe(alvo)
		var kCurto := _escala(PREPARO_CURTO + SEGURA_IMPACTO, intervalo)
		g.primeiro = maxi(0, g.quadroImpacto - PREPARO_CURTO_QUADROS)
		g.inicio = agora
		g.impacto = agora + (PREPARO_CURTO * kCurto if g.primeiro < g.quadroImpacto else 0.0)
		g.segura = SEGURA_IMPACTO * kCurto
		_golpe = g
	g.confirmado = true
	g.aoAcertar = aoAcertar
	if not g.arma:
		_acertou(g)
	# o próximo golpe do ataque contínuo
	var preparo := _preparoDe(g)
	var k := _escala(preparo + SEGURA_IMPACTO, intervalo)
	_proximoEm = agora + intervalo if intervalo > 0.0 else 0.0
	_proximoAlvo = alvo
	_proximoPreparo = preparo * k
	_proximoSegura = SEGURA_IMPACTO * k
	_animarGolpe(agora)


## Para de prever o próximo golpe e tira da tela o previsto que ainda não
## aconteceu (o ataque acabou: trocou de alvo, o alvo morreu). O golpe que o
## servidor já deu vai até o fim (o que mata, com a flecha).
func pararAtaque() -> void:
	_proximoEm = 0.0
	if _golpe and not _golpe.confirmado:
		_golpe = null


## Andou: para a previsão e tira o golpe da tela na hora. O que o servidor já
## deu acerta agora: a flecha que ainda não saiu sai (o dano aparece quando
## ela chega), e sem flecha o dano já apareceu.
func _interromperGolpe() -> void:
	pararAtaque()
	_encerrarGolpe()


## Um golpe da arma equipada no [param alvo], com a ação e o quadro do impacto.
func _novoGolpe(alvo: Node2D) -> Golpe:
	var g := Golpe.new()
	g.alvo = alvo
	var arma: int = _itens.get(Loc.WEAPON, 0)
	var info := TmwItems.infoOf(arma) if arma else null
	g.acao = info.attackAction if info else 'attack'
	g.arma = info if info and info.missile else null
	var quadros := corpo.frameCountOf(g.acao, direcao)
	g.quadroImpacto = clampi(IMPACTO.get(g.acao, quadros - 1), 0, maxi(0, quadros - 1))
	return g


## Começa o golpe previsto do ataque contínuo, se está na hora da preparação.
func _preverGolpe(agora: float) -> void:
	if not _proximoEm or _golpe:
		return
	if not (is_instance_valid(_proximoAlvo) and _proximoAlvo.is_visible_in_tree()):
		_proximoEm = 0.0
		return
	if agora < _proximoEm - _proximoPreparo:
		return
	olharPara(_proximoAlvo.position)
	var g := _novoGolpe(_proximoAlvo)
	g.inicio = agora
	g.impacto = maxf(_proximoEm, agora)
	g.segura = _proximoSegura
	_golpe = g
	_proximoEm = 0.0  # o próximo vem do atacar, quando o servidor confirmar


## Mostra o quadro do golpe na hora [param agora], solta a flecha no impacto e
## tira o golpe quando ele acaba (ou quando o previsto desiste).
func _animarGolpe(agora: float) -> void:
	var g := _golpe
	if agora < g.impacto:
		_mostrarQuadro(g.acao, _quadroDoPreparo(g, agora))
	elif g.confirmado:
		_soltarFlecha(g)
		if agora >= g.impacto + g.segura:
			_golpe = null
			return
		# o impacto e a volta (os quadros depois dele), no tempo do segura
		var depois := corpo.frameCountOf(g.acao, direcao) - g.quadroImpacto
		var i := g.quadroImpacto
		if g.segura > 0.0:
			i += floori((agora - g.impacto) / g.segura * depois)
		_mostrarQuadro(g.acao, i)
	elif agora < g.impacto + ESPERA_GOLPE:
		# o previsto espera o servidor no fim da preparação
		_mostrarQuadro(g.acao, maxi(g.primeiro, g.quadroImpacto - 1))
	else:
		# o servidor não golpeou (o alvo morreu, saiu do alcance, parede no
		# meio): desiste e para de prever
		_golpe = null
		_proximoEm = 0.0


## Solta a flecha do golpe confirmado (uma vez só) e liga o aoAcertar à
## chegada dela. Sem projétil, não faz nada (o dano já apareceu).
func _soltarFlecha(g: Golpe) -> void:
	if not g.arma or g.atirou:
		return
	g.atirou = true
	if is_instance_valid(g.alvo) and g.alvo.is_visible_in_tree():
		g.flecha = TmwMissile.fire(self, g.alvo, g.arma.missile, g.arma.missileZ, g.arma.missileSpeed,
				g.arma.missileDieDistance, g.arma.missileLifetime)
	_acertou(g)


## O quadro da preparação na hora [param agora]: os quadros do primeiro até o
## do impacto, no tempo do XML esticado ou apertado entre o início e o impacto.
func _quadroDoPreparo(g: Golpe, agora: float) -> int:
	var atrasos := corpo.delaysOf(g.acao, direcao)
	var fim := mini(g.quadroImpacto, atrasos.size())
	var total := 0.0
	for i in range(g.primeiro, fim):
		total += atrasos[i]
	var fracao := clampf((agora - g.inicio) / (g.impacto - g.inicio), 0.0, 1.0) if g.impacto > g.inicio else 1.0
	if total <= 0.0:
		return g.primeiro + floori(fracao * (fim - g.primeiro))
	var t := fracao * total
	for i in range(g.primeiro, fim):
		if t < atrasos[i]:
			return i
		t -= atrasos[i]
	return maxi(g.primeiro, fim - 1)


## A preparação inteira do golpe no tempo do XML (do quadro 0 ao do impacto).
func _preparoDe(g: Golpe) -> float:
	var atrasos := corpo.delaysOf(g.acao, direcao)
	var total := 0.0
	for i in mini(g.quadroImpacto, atrasos.size()):
		total += atrasos[i]
	return total


## Quanto apertar um golpe de [param duracao] segundos para caber no
## [param intervalo] (1 = cabe; sem intervalo, não aperta).
func _escala(duracao: float, intervalo: float) -> float:
	return minf(1.0, intervalo / duracao) if intervalo > 0.0 and duracao > 0.0 else 1.0


## O golpe confirmado acertou: chama o aoAcertar, na hora ou, com a flecha
## ainda voando, quando ela chegar.
func _acertou(g: Golpe) -> void:
	if not g.aoAcertar.is_valid():
		return
	# a que acabou neste quadro ainda está na árvore, mas já avisou o finished
	if is_instance_valid(g.flecha) and g.flecha.is_inside_tree() and not g.flecha.is_queued_for_deletion():
		g.flecha.finished.connect(g.aoAcertar, CONNECT_ONE_SHOT)
	else:
		g.aoAcertar.call()
	g.aoAcertar = Callable()


## Tira o golpe da tela. O confirmado cuja flecha ainda não saiu atira agora.
func _encerrarGolpe() -> void:
	var g := _golpe
	_golpe = null
	if g and g.confirmado:
		_soltarFlecha(g)
		_acertou(g)


func _mostrarQuadro(acao: String, indice: int) -> void:
	for sprite in _sprites:
		sprite.showFrame(acao, direcao, indice)


## A hora, em segundos, para o golpe.
static func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0


## O servidor disse que ele morreu (PlayerSession.died): esquece o caminho e
## fica deitado (a ação dead), sem andar, até o [method reviver].
func morrer() -> void:
	morto = true
	parar()
	velocity = Vector2.ZERO
	_proximoEm = 0.0
	_encerrarGolpe()
	for sprite in _sprites:
		sprite.play('dead', direcao)


## Volta a ficar de pé (o PlayerSession.respawned).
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
	_noPasso = false


## Esquece o caminho do [method andarPor] e o passo na grade (fica onde está).
func parar() -> void:
	_caminho.clear()
	_noPasso = false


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


## A velocidade na grade (com move_grid), de tile em tile como no ManaVerse.
## A direção nova primeiro só vira o jogador; segurada por TEMPO_VIRAR (ou já
## virado para ela), ele anda um tile, do centro do tile em que está ao do
## vizinho. Na diagonal, só passa com os dois vizinhos livres (o círculo
## encosta na quina), como o can_move do tmwa. Seguindo na mesma direção, os
## passos emendam sem parar no centro.
func _velocidadeNaGrade(entrada: Vector2, delta: float) -> Vector2:
	if _noPasso:
		var falta := _alvoPasso - position
		if falta.length() > tamanhoTile.length() * 2.0:
			_noPasso = false  # foi levado para outro lugar (o warp)
		elif falta.length() > velocidade * delta:
			return falta.normalized() * velocidade
		else:
			_noPasso = false
			position = _alvoPasso
	var d := _direcaoNaGrade(entrada)
	if not d:
		_virouEm = -1.0
		return Vector2.ZERO
	var nova := _direcaoDe(d)
	if nova != direcao:
		direcao = nova
		_virouEm = _agora()
	if _virouEm >= 0.0 and _agora() - _virouEm < TEMPO_VIRAR:
		return Vector2.ZERO
	var alvo := ((position / tamanhoTile).floor() + Vector2(0.5, 0.5) + d) * tamanhoTile
	var movimento := alvo - position
	var pai := get_parent() as CanvasItem
	if test_move(global_transform, pai.get_global_transform().basis_xform(movimento) if pai else movimento):
		return Vector2.ZERO  # parede: só vira
	_noPasso = true
	_alvoPasso = alvo
	return movimento.normalized() * velocidade


## A direção de um passo na grade (cada eixo -1, 0 ou 1; zero = nenhuma): a
## mais perto das 8, para o analógico.
static func _direcaoNaGrade(entrada: Vector2) -> Vector2:
	if entrada.length() < 0.5:
		return Vector2.ZERO
	return Vector2.from_angle(snappedf(entrada.angle(), PI / 4)).round()


## Mostra o [param item] no corpo, na camada das posições [param pos] (a soma
## dos bits de ItemRes.Loc), ou tira ele de lá se [param equipado] é falso.
## Tem a assinatura do PlayerSession.equipChanged, para ligar direto:
##   session.equipChanged.connect(jogador.equipar)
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


## O corpo e o cabelo do gênero e o sprite de cada camada (de novo, ao trocar o
## gênero). A tinta do cabelo é a da cena.
func _vestir() -> void:
	var sprite := _spriteDe(CORPO)
	corpo.dye = sprite[1] if sprite else ''
	corpo.xmlPath = sprite[0] if sprite else ''
	sprite = _spriteDe(CABELO)
	cabelo.xmlPath = sprite[0] if sprite else ''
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
