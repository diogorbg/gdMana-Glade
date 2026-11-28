extends CharacterBody2D
## Jogador do TMW andando livre pelo mapa, pelas ações move_left/right/up/down
## do projeto (teclado e controle, com o analógico), com o corpo e o cabelo dos
## sprites do TMW. A origem do nó é o pé (no TMW, o centro do tile), e a colisão
## é um círculo pequeno nele. Para ficar na frente ou atrás das árvores e casas,
## ponha o jogador no mapa com [method TmxMap.addBeing].

## Velocidade em pixels por segundo (no TMW, 1 tile a cada 150 ms). Com o
## analógico, inclinar pouco anda mais devagar.
@export var velocidade := 32.0 / 0.15
## Desligado, o jogador fica parado (ex.: durante uma conversa).
@export var podeAndar := true

@onready var corpo: TmwSprite = $Corpo
@onready var cabelo: TmwSprite = $Cabelo
@onready var camera: Camera2D = $Camera2D

## Direção do sprite: down, left, up ou right.
var direcao := 'down'


func _physics_process(_delta: float) -> void:
	var entrada := Input.get_vector('move_left', 'move_right', 'move_up', 'move_down') if podeAndar else Vector2.ZERO
	velocity = entrada * velocidade
	move_and_slide()
	if entrada:
		direcao = _direcaoDe(entrada)
	# contra a parede, sem deslizar, ele fica parado (como no TMW)
	var acao := 'walk' if get_real_velocity().length() > 1.0 else 'stand'
	corpo.play(acao, direcao)
	cabelo.play(acao, direcao)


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


## Na diagonal, mantém a direção atual se ela é uma das duas; no analógico, o
## eixo mais inclinado decide.
func _direcaoDe(entrada: Vector2) -> String:
	var horizontal := 'left' if entrada.x < 0 else 'right'
	var vertical := 'up' if entrada.y < 0 else 'down'
	if absf(absf(entrada.x) - absf(entrada.y)) < 0.2 and direcao in [horizontal, vertical]:
		return direcao
	return horizontal if absf(entrada.x) > absf(entrada.y) else vertical
