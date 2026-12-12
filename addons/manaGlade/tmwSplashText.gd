class_name TmwSplashText
extends Node2D
## O texto no mapa, em cima de um ser, com as contas da partícula do ManaVerse
## (100 passos por segundo). O new() pula (o dano): sobe, cai, quica e some.
## O rising() sobe, freando (o item pego, o nível novo), e o still() fica
## parado (o message do servidor). Ver docs/cliente-tmwBr.md, "Textos no mapa".
##   var splash := TmwSplashText.ofHit(damage, type)
##   splash.position = mob.position + TmwSplashText.OFFSET
##   add_child(splash)

## Da origem do ser ao ponto de onde o texto sai: 16 pixels acima do pé.
const OFFSET := Vector2(0, TmwSprite.FOOT_Y - 16)

## As cores do golpe do jogador no monstro, as do ManaVerse (o UserPalette).
const COLOR_HIT := Color('#00ff00')
const COLOR_CRITICAL := Color('#ff0000')
const COLOR_MISS := Color('#00ffa6')
## As do golpe do monstro no jogador (o crítico e o "desviou" são o
## COLOR_CRITICAL, como lá).
const COLOR_PLAYER_HIT := Color('#ff3232')
const COLOR_PLAYER_MISS := Color('#ffff00')
## O item pego (o PICKUP_INFO do ManaVerse).
const COLOR_PICKUP := Color('#28dc28')
const COLOR_LEVEL := Color.GOLD
const COLOR_EXP := Color('#ffff00')
## O aviso do servidor, que no ManaVerse vai para o chat.
const COLOR_MESSAGE := Color.WHITE

const STEP := 0.01
const LIFETIME := 2.0
const FADE_OUT := 1.0
const GRAVITY := 0.1
const BOUNCE := 0.5
const SIN45 := 0.707106781
## O rising() e o still() (o addTextRiseFadeOutEffect de lá).
const RISE_SPEED := 0.5
const RISE_GRAVITY := 0.0015
const RISE_LIFETIME := 3.0

## A posição (x, y no chão e z de altura) e a velocidade por passo.
var _pos := Vector3.ZERO
var _vel := Vector3((randi() % 100 - 50) / 200.0, (randi() % 100 - 50) / 200.0, (randi() % 100) / 200.0 + 4.0)
var _gravity := GRAVITY
var _lifetime := LIFETIME
var _time := 0.0
var _rest := 0.0
var _label := Label.new()


func _init(text: String, color: Color) -> void:
	z_index = 100  # por cima do mapa e dos seres
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override('font_size', 11)
	_label.add_theme_color_override('font_color', color)
	_label.add_theme_constant_override('outline_size', 3)
	_label.add_theme_color_override('font_outline_color', Color.BLACK)
	_label.size = Vector2(80, 16)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_place()


## O texto que sobe reto e vai parando, para ler (o aviso do jogador).
static func rising(text: String, color: Color) -> TmwSplashText:
	var splash := TmwSplashText.new(text, color)
	splash._vel = Vector3(0.0, 0.0, RISE_SPEED)
	splash._gravity = RISE_GRAVITY
	splash._lifetime = RISE_LIFETIME
	return splash


## O texto parado, que só desbota.
static func still(text: String, color: Color) -> TmwSplashText:
	var splash := rising(text, color)
	splash._vel = Vector3.ZERO
	splash._gravity = 0.0
	return splash


## O texto de um golpe: o dano, ou "errou"/"desviou" no dano 0, na cor do
## ManaVerse. [param onPlayer] é o golpe que o jogador levou.
static func ofHit(damage: int, type: WorldChannel.Hit, onPlayer := false) -> TmwSplashText:
	var color := COLOR_PLAYER_HIT if onPlayer else COLOR_HIT
	match type:
		WorldChannel.Hit.CRITICAL, WorldChannel.Hit.DODGE:
			color = COLOR_CRITICAL
		WorldChannel.Hit.MISS:
			color = COLOR_PLAYER_MISS if onPlayer else COLOR_MISS
	var splash := TmwSplashText.new(str(damage), color)
	if not damage:
		splash._label.text = splash.tr('dodge') if type == WorldChannel.Hit.DODGE else splash.tr('miss')
	return splash


func _process(delta: float) -> void:
	_time += delta
	_rest += delta
	while _rest >= STEP:
		_rest -= STEP
		_vel.z -= _gravity
		_pos += Vector3(_vel.x, _vel.y * SIN45, _vel.z * SIN45)
		if _pos.z < 0.0:
			_pos.z *= -BOUNCE
			_vel *= BOUNCE
			_vel.z = -_vel.z
	if _time >= _lifetime:
		queue_free()
		return
	modulate.a = clampf((_lifetime - _time) / FADE_OUT, 0.0, 1.0)
	_place()


## O texto centrado no ponto, subindo com a altura.
func _place() -> void:
	_label.position = Vector2(_pos.x - _label.size.x / 2.0, _pos.y - _pos.z - _label.size.y)
