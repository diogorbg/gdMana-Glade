extends Node3D
## O mapa 007 (Praia do Porto) do TMW-BR em 3D, para ver como ficaria. As
## camadas antes da fringe viram o chão (deitadas, uma pouco acima da outra), a
## fringe fica de pé, e as depois dela (Top, Top2) também, mas sempre por cima,
## como no 2D. A colisão não aparece.
##
## A câmera olha para baixo a 45 graus, em perspectiva com FOV 10, a uma
## distância em que 1 pixel do sprite dá [member zoom] pixels na tela (no
## centro; longe dele, a perspectiva muda um pouco).
##
## De pé, um tile de altura h, visto a 45 graus, aparece com h·cos 45. Esticado
## no Y por √2 (ESTICA), ele volta a ter h pixels, alinhados com os da tela. O
## chão, visto a 45 graus, aparece com sen 45 da profundidade: com
## [member esticarChao], ele também é esticado (no Z) por √2, e o mapa fica
## igual ao 2D (os tiles de uma casa, empilhados na fringe, se encaixam). Sem
## ele, o chão fica com 70% da altura, como num chão 3D de verdade, mas os
## tiles de pé de linhas vizinhas se cobrem e o chão deixa de ter pixel exato.
##
## O jogador é o jogador.tscn do cliente 2D, andando (e colidindo) no mapa 2D,
## que fica escondido dentro do SubViewport Mundo2D: as camadas ficam
## invisíveis e só a colisão vale. O SubViewport desenha só o jogador, e a
## textura dele vai num Sprite3D de pé, no lugar do pé.
##
## Controles: setas/WASD andam, clique anda até o tile (TmxMap.findPath), roda
## muda o zoom, E liga/desliga o esticarChao e F11 a tela cheia.

const MAPA := '007'
const TMX := 'res://client/tmwBr/maps/%s.tmx'
const CENA := 'res://client/tmwBr/maps/%s.scn'
## √2: quanto esticar o que fica de pé (e o chão, com esticarChao).
const ESTICA := 1.4142135623730951
## Linha do pé do jogador na textura do Mundo2D (o resto fica acima dele).
const PE_Y := 112
const ZOOM_MIN := 1
const ZOOM_MAX := 8
## Folga no UV de cada tile, em pixels da textura, para não pegar o vizinho no atlas.
const FOLGA_UV := 0.01

enum Tipo { CHAO, FRINGE, TOPO }

## Pixels da tela por pixel do sprite.
@export_range(ZOOM_MIN, ZOOM_MAX) var zoom := 3
## Campo de visão vertical da câmera, em graus.
@export var fov := 10.0
## Estica também o chão por √2 (ver o começo do script).
@export var esticarChao := true
## Tile onde o jogador começa (o cell do p1 no testePraiaPorto).
@export var inicio := Vector2i(63, 31)

@onready var mundo: SubViewport = $Mundo2D
@onready var mapa: TmxMap = $Mundo2D/Mapa
@onready var jogador: CharacterBody2D = $Mundo2D/Jogador
@onready var spriteJogador: Sprite3D = $SpriteJogador
@onready var camera: Camera3D = $Camera
@onready var info: Label = $Interface/Info

## As camadas a montar (as visíveis no Tiled, menos a colisão), na ordem de desenho.
var _camadas: Array[TileMapLayer] = []
## O nó com as malhas montadas (refeito pelo montar).
var _malhas: Node3D
## Shaders dos tiles animados, por tipo (criados na primeira vez).
var _shaders: Dictionary[int, Shader] = {}


func _ready() -> void:
	if ResourceLoader.exists(CENA % MAPA):
		mapa.loadScene(CENA % MAPA)
	else:
		mapa.loadTmx(TMX % MAPA)
	for layer in mapa.layers:
		if layer.visible and layer != mapa.collision:
			_camadas.append(layer)
		layer.visible = false  # o mapa 2D só colide
	jogador.position = mapa.cellCenter(inicio)

	# a câmera 2D do jogador só enquadra o sprite dele no Mundo2D, com o pé em PE_Y
	var camera2d: Camera2D = jogador.camera
	camera2d.limit_left = -10000000
	camera2d.limit_top = -10000000
	camera2d.offset = Vector2(0, mundo.size.y / 2.0 - PE_Y)
	spriteJogador.texture = mundo.get_texture()
	spriteJogador.offset = Vector2(-mundo.size.x / 2.0, -(mundo.size.y - PE_Y))
	spriteJogador.pixel_size = 1.0 / mapa.tileSize.x
	spriteJogador.scale.y = ESTICA
	montar()


func _process(_delta: float) -> void:
	# o ponto do pé arredondado a 1 pixel da tela, para o mapa andar de pixel em pixel
	var pe := (jogador.position * zoom).round() / zoom
	var alvo := para3d(pe)
	spriteJogador.position = para3d(jogador.position)
	# a distância em que 1 unidade (um tile, mapa.tileSize.x pixels) dá zoom·tileSize pixels na tela
	var altura := get_viewport().get_visible_rect().size.y
	var distancia := altura / (2.0 * tan(deg_to_rad(fov) / 2.0) * zoom * mapa.tileSize.x)
	camera.fov = fov
	camera.near = distancia * 0.5
	camera.far = distancia * 2.0
	camera.rotation_degrees = Vector3(-45, 0, 0)
	camera.position = alvo + Vector3(0, sqrt(0.5), sqrt(0.5)) * distancia
	info.text = '%s (%s): %dx%d tiles, tile (%d, %d)\nzoom %dx · FOV %s · distância %.1f · chão %s\nsetas/WASD ou clique: andar · roda: zoom · E: esticar o chão · F11: tela cheia' % [
			mapa.properties.get('name', '?'), MAPA, mapa.mapSize.x, mapa.mapSize.y,
			mapa.cellAt(jogador.position).x, mapa.cellAt(jogador.position).y,
			zoom, fov, distancia, 'esticado (igual ao 2D)' if esticarChao else 'sem esticar (70%)']


func _unhandled_input(event: InputEvent) -> void:
	var botao := event as InputEventMouseButton
	if botao and botao.pressed:
		match botao.button_index:
			MOUSE_BUTTON_LEFT:
				_andarAte(botao.position)
			MOUSE_BUTTON_WHEEL_UP:
				zoom = mini(zoom + 1, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom = maxi(zoom - 1, ZOOM_MIN)
	var tecla := event as InputEventKey
	if tecla and tecla.pressed and not tecla.echo:
		match tecla.keycode:
			KEY_E:
				esticarChao = not esticarChao
				montar()
			KEY_F11:
				var cheia := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if cheia else Window.MODE_FULLSCREEN


## Ponto do mapa 2D (pixels) no chão do 3D (1 unidade = 1 tile de largura).
func para3d(ponto: Vector2) -> Vector3:
	var tile := float(mapa.tileSize.x)
	return Vector3(ponto.x / tile, 0, ponto.y / tile * _escalaZ())


## Ponto do chão do 3D no mapa 2D (pixels).
func para2d(ponto: Vector3) -> Vector2:
	var tile := float(mapa.tileSize.x)
	return Vector2(ponto.x * tile, ponto.z / _escalaZ() * tile)


func _escalaZ() -> float:
	return ESTICA if esticarChao else 1.0


## O clique: o raio da câmera até o chão (y = 0) dá o tile, e o jogador vai até
## ele desviando das paredes.
func _andarAte(posTela: Vector2) -> void:
	var origem := camera.project_ray_origin(posTela)
	var direcao := camera.project_ray_normal(posTela)
	if direcao.y >= 0:
		return
	var ponto := origem + direcao * (-origem.y / direcao.y)
	var caminho := mapa.findPath(mapa.cellAt(jogador.position), mapa.cellAt(para2d(ponto)))
	var pontos := PackedVector2Array()
	for cell in caminho.slice(1):
		pontos.append(mapa.cellCenter(cell))
	if pontos:
		jogador.andarPor(pontos)


## Monta (de novo) as malhas das camadas: uma MeshInstance3D por camada, com
## uma superfície por fonte do TileSet (a textura de um tileset, ou a de um
## tile animado).
func montar() -> void:
	if _malhas:
		_malhas.free()
	_malhas = Node3D.new()
	_malhas.name = 'Camadas'
	add_child(_malhas)
	var tipo := Tipo.CHAO
	var indice := 0
	for layer in _camadas:
		if layer == mapa.fringe:
			tipo = Tipo.FRINGE
		elif tipo == Tipo.FRINGE:
			tipo = Tipo.TOPO
		_montarCamada(layer, tipo, indice)
		indice += 1


func _montarCamada(layer: TileMapLayer, tipo: Tipo, indice: int) -> void:
	var cells := layer.get_used_cells()
	# de trás para a frente: as camadas transparentes desenham na ordem dos triângulos
	cells.sort_custom(_antes)
	var grupos: Dictionary[int, SurfaceTool] = {}
	# as camadas do chão ficam um pouco acima uma da outra
	var altura := indice * 0.002 if tipo == Tipo.CHAO else 0.0
	for cell in cells:
		var id := layer.get_cell_source_id(cell)
		var source := mapa.tileSet.get_source(id) as TileSetAtlasSource
		if source == null:
			continue
		var st: SurfaceTool = grupos.get(id)
		if st == null:
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			grupos[id] = st
		var regiao := source.get_tile_texture_region(layer.get_cell_atlas_coords(cell), 0)
		_quad(st, cell, layer.position, regiao, Vector2(source.texture.get_size()),
				layer.get_cell_alternative_tile(cell), tipo != Tipo.CHAO, altura)

	var malha := ArrayMesh.new()
	for id in grupos:
		grupos[id].commit(malha)
		var source := mapa.tileSet.get_source(id) as TileSetAtlasSource
		malha.surface_set_material(malha.get_surface_count() - 1, _material(source, tipo, indice, layer.modulate.a))
	var instancia := MeshInstance3D.new()
	instancia.name = layer.name
	instancia.mesh = malha
	instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malhas.add_child(instancia)


static func _antes(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


## Um tile como dois triângulos. Como no Tiled, o tile fica alinhado pelo canto
## de baixo à esquerda da célula. De pé ([param emPe]), ele fica em cima da
## linha de baixo da célula, esticado no Y por √2; deitado, ele cobre a célula
## (e, se é alto, as de cima).
func _quad(st: SurfaceTool, cell: Vector2i, desloc: Vector2, regiao: Rect2i, tamTextura: Vector2,
		alt: int, emPe: bool, altura: float) -> void:
	var tile := float(mapa.tileSize.x)
	var tam := Vector2(regiao.size)
	if alt & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		tam = Vector2(tam.y, tam.x)
	var esquerda := cell.x * mapa.tileSize.x + desloc.x
	var baixo := (cell.y + 1) * mapa.tileSize.y + desloc.y
	var x0 := esquerda / tile
	var x1 := (esquerda + tam.x) / tile
	var zBaixo := baixo / tile * _escalaZ()
	# cantos: em cima à esquerda, em cima à direita, embaixo à direita, embaixo à esquerda
	var cantos: Array[Vector3]
	if emPe:
		var topo := tam.y / tile * ESTICA
		cantos = [Vector3(x0, topo, zBaixo), Vector3(x1, topo, zBaixo), Vector3(x1, 0, zBaixo), Vector3(x0, 0, zBaixo)]
	else:
		var zTopo := (baixo - tam.y) / tile * _escalaZ()
		cantos = [Vector3(x0, altura, zTopo), Vector3(x1, altura, zTopo), Vector3(x1, altura, zBaixo), Vector3(x0, altura, zBaixo)]
	var locais: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var uvs: Array[Vector2] = []
	var inicio := Vector2(regiao.position) + Vector2(FOLGA_UV, FOLGA_UV)
	var tamUv := Vector2(regiao.size) - Vector2(FOLGA_UV, FOLGA_UV) * 2
	for local in locais:
		uvs.append((inicio + _transformar(local, alt) * tamUv) / tamTextura)
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[i])
		st.add_vertex(cantos[i])


## O ponto [param local] (0 a 1) do tile na tela no ponto da textura: desfaz os
## espelhamentos e depois a transposição (a Godot transpõe e depois espelha;
## TileMapLayer.compute_transformed_tile_dest_rect).
static func _transformar(local: Vector2, alt: int) -> Vector2:
	if alt & TileSetAtlasSource.TRANSFORM_FLIP_H:
		local.x = 1.0 - local.x
	if alt & TileSetAtlasSource.TRANSFORM_FLIP_V:
		local.y = 1.0 - local.y
	if alt & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		local = Vector2(local.y, local.x)
	return local


## O material de uma fonte: o chão é transparente, desenhado na ordem das
## camadas (render_priority); a fringe é recortada (alpha scissor), para a
## profundidade decidir quem fica na frente (como o Y-sort do 2D); o topo é
## transparente e sem teste de profundidade, sempre por cima.
func _material(source: TileSetAtlasSource, tipo: Tipo, indice: int, alfa: float) -> Material:
	var coords := source.get_tile_id(0)
	var quadros := source.get_tile_animation_frames_count(coords)
	var prioridade := indice - 50 if tipo == Tipo.CHAO else indice + 50
	if quadros > 1:
		return _materialAnimado(source, coords, quadros, tipo, prioridade, alfa)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = source.texture
	material.albedo_color.a = alfa
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.texture_repeat = false
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	match tipo:
		Tipo.FRINGE:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.5
		Tipo.CHAO:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.render_priority = prioridade
		Tipo.TOPO:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.no_depth_test = true
			material.render_priority = prioridade
	return material


## Os quadros da animação ficam lado a lado na textura da fonte: o shader
## desloca o UV de um quadro ao seguinte, com a duração de cada um.
func _materialAnimado(source: TileSetAtlasSource, coords: Vector2i, quadros: int, tipo: Tipo,
		prioridade: int, alfa: float) -> ShaderMaterial:
	var passo := Vector2(source.get_tile_texture_region(coords, 1).position - source.get_tile_texture_region(coords, 0).position)
	var fins := PackedFloat32Array()
	var tempo := 0.0
	for i in mini(quadros, 32):
		tempo += source.get_tile_animation_frame_duration(coords, i) / source.get_tile_animation_speed(coords)
		fins.append(tempo)
	var material := ShaderMaterial.new()
	material.shader = _shaderAnimado(tipo)
	material.set_shader_parameter('textura', source.texture)
	material.set_shader_parameter('passo', passo / Vector2(source.texture.get_size()))
	material.set_shader_parameter('quadros', fins.size())
	material.set_shader_parameter('fins', fins)
	material.set_shader_parameter('total', tempo)
	material.set_shader_parameter('alfa', alfa)
	if tipo != Tipo.FRINGE:
		material.render_priority = prioridade
	return material


func _shaderAnimado(tipo: Tipo) -> Shader:
	if not _shaders.has(tipo):
		var modo := ', depth_test_disabled' if tipo == Tipo.TOPO else ''
		var recorte := 'ALPHA_SCISSOR_THRESHOLD = 0.5;' if tipo == Tipo.FRINGE else ''
		var shader := Shader.new()
		shader.code = '''shader_type spatial;
render_mode unshaded, cull_disabled%s;

uniform sampler2D textura : source_color, filter_nearest, repeat_disable;
uniform vec2 passo;
uniform int quadros = 1;
uniform float fins[32];
uniform float total = 1.0;
uniform float alfa = 1.0;

void fragment() {
	float t = mod(TIME, total);
	int quadro = 0;
	for (int i = 0; i < quadros - 1; i++) {
		if (t >= fins[i]) {
			quadro = i + 1;
		}
	}
	vec4 cor = texture(textura, UV + passo * float(quadro));
	ALBEDO = cor.rgb;
	ALPHA = cor.a * alfa;
	%s
}
''' % [modo, recorte]
		_shaders[tipo] = shader
	return _shaders[tipo]
