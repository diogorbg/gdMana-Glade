extends CharacterBody2D
## Jogador do TMW andando livre pelo mapa com o teclado (setas ou WASD), com o
## corpo e o cabelo dos sprites do TMW. A origem do nó é o pé (no TMW, o centro
## do tile), e a colisão é um círculo pequeno nele. Para ficar na frente ou atrás
## das árvores e casas, ponha o jogador no mapa com [method TmxMap.addBeing].

## Velocidade em pixels por segundo (no TMW, 1 tile a cada 150 ms).
@export var velocidade := 32.0 / 0.15

@onready var corpo: TmwSprite = $Corpo
@onready var cabelo: TmwSprite = $Cabelo
@onready var camera: Camera2D = $Camera2D

## Direção do sprite: down, left, up ou right.
var direcao := 'down'


func _physics_process(_delta: float) -> void:
	var entrada := Vector2(
			_tecla(KEY_RIGHT, KEY_D) - _tecla(KEY_LEFT, KEY_A),
			_tecla(KEY_DOWN, KEY_S) - _tecla(KEY_UP, KEY_W))
	velocity = entrada.normalized() * velocidade
	move_and_slide()
	if entrada:
		direcao = _direcaoDe(entrada)
	# contra a parede, sem deslizar, ele fica parado (como no TMW)
	var acao := 'walk' if get_real_velocity().length() > 1.0 else 'stand'
	corpo.play(acao, direcao)
	cabelo.play(acao, direcao)


func _tecla(seta: Key, letra: Key) -> int:
	return int(Input.is_physical_key_pressed(seta) or Input.is_physical_key_pressed(letra))


## Na diagonal, mantém a direção atual se ela é uma das duas.
func _direcaoDe(entrada: Vector2) -> String:
	var pressionadas := {'left': entrada.x < 0, 'right': entrada.x > 0, 'up': entrada.y < 0, 'down': entrada.y > 0}
	if pressionadas[direcao]:
		return direcao
	if entrada.x:
		return 'left' if entrada.x < 0 else 'right'
	return 'up' if entrada.y < 0 else 'down'
