class_name TmxMap3D
extends Node3D
## Um mapa do TMW (um [TmxMap] já carregado) em 3D, para uma câmera olhando
## para baixo a 45 graus. As camadas antes da fringe ficam deitadas no chão
## (uma pouco acima da outra), a fringe fica de pé, e as depois dela (Top,
## Top2) também, mas sempre por cima, como no 2D. A colisão não aparece.
##
## Unidades: 1 = um tile de largura (tileSize.x pixels). O pixel (x, y) do mapa
## 2D fica no ponto (x, 0, y) / tileSize.x deste nó (ver [method toLocal3d]).
##
## De pé, um tile de altura h, visto a 45 graus, aparece com h·cos 45: ele é
## esticado no Y por √2 (ESTICA) para ter h pixels na tela, alinhados com os
## dela. O chão aparece com sen 45 da profundidade: o [member esticarChao]
## estica este nó no Z por √2 (o que fica de pé não muda, só vai para trás), e
## o mapa fica igual ao 2D. Sem ele, o chão fica com 70% da altura.
##
## Cada camada vira uma MeshInstance3D, com uma superfície por fonte do TileSet
## (a textura de um tileset, ou a de um tile animado, com um shader que anda o
## UV de quadro em quadro).
##
## O bakeTmx.gd salva a cena montada de cada mapa ao lado da 2D
## (maps/007_3d.scn); o [method forMap] a carrega, ou monta na hora se ela não
## existe.

## √2: quanto esticar o que fica de pé (e o chão, com esticarChao).
const ESTICA := 1.4142135623730951
## Folga no UV de cada tile, em pixels da textura, para não pegar o vizinho no atlas.
const FOLGA_UV := 0.01
## A altura entre as camadas do chão, em tiles.
const ENTRE_CAMADAS := 0.002

enum Tipo { CHAO, FRINGE, TOPO }

## O .tmx de onde o mapa veio.
@export_storage var tmxPath := ''
## Tamanho da grade, em pixels (o do TmxMap).
@export_storage var tileSize := Vector2i.ZERO
## Tamanho do mapa, em tiles.
@export_storage var mapSize := Vector2i.ZERO
## Estica o chão por √2 (a escala Z deste nó).
var esticarChao := true:
	set(valor):
		esticarChao = valor
		scale.z = ESTICA if valor else 1.0

## caminho → cena montada, já carregada (segura as texturas na memória, como o
## TmxMap._scenes).
static var _scenes: Dictionary[String, PackedScene] = {}
## Shaders dos tiles animados, por tipo (criados na primeira vez).
static var _shaders: Dictionary[int, Shader] = {}


func _ready() -> void:
	esticarChao = esticarChao  # aplica a escala


## Onde fica a cena montada pelo bakeTmx.gd para o .tmx [param tmx].
static func scenePathOf(tmx: String) -> String:
	return tmx.get_basename() + '_3d.scn'


## O mapa [param map] em 3D: a cena montada, se existe, senão montado agora
## (ver [method build]).
static func forMap(map: TmxMap) -> TmxMap3D:
	var path := scenePathOf(map.tmxPath)
	if not _scenes.has(path) and ResourceLoader.exists(path):
		_scenes[path] = load(path) as PackedScene
	if _scenes.get(path):
		var node := _scenes[path].instantiate() as TmxMap3D
		if node:
			return node
		push_error('TmxMap3D: a cena não é de um TmxMap3D: %s' % path)
	return build(map)


## Monta as malhas das camadas visíveis de [param map] (menos a colisão).
static func build(map: TmxMap) -> TmxMap3D:
	var node := TmxMap3D.new()
	node.name = 'Mapa3D'
	node.tmxPath = map.tmxPath
	node.tileSize = map.tileSize
	node.mapSize = map.mapSize
	var tipo := Tipo.CHAO
	var indice := 0
	for layer in map.layers:
		if not layer.visible or layer == map.collision:
			continue
		if layer == map.fringe:
			tipo = Tipo.FRINGE
		elif tipo == Tipo.FRINGE:
			tipo = Tipo.TOPO
		node._addLayer(map.tileSet, layer, tipo, indice)
		indice += 1
	return node


## Ponto do mapa 2D (pixels) nas coordenadas deste nó, no chão.
func toLocal3d(ponto: Vector2) -> Vector3:
	return Vector3(ponto.x, 0, ponto.y) / tileSize.x


## Ponto deste nó (no chão) no mapa 2D, em pixels.
func toMap(ponto: Vector3) -> Vector2:
	return Vector2(ponto.x, ponto.z) * tileSize.x


func _addLayer(tileSet: TileSet, layer: TileMapLayer, tipo: Tipo, indice: int) -> void:
	var cells := layer.get_used_cells()
	# de trás para a frente: as camadas transparentes desenham na ordem dos triângulos
	cells.sort_custom(_antes)
	var grupos: Dictionary[int, SurfaceTool] = {}
	var altura := indice * ENTRE_CAMADAS if tipo == Tipo.CHAO else 0.0
	for cell in cells:
		var id := layer.get_cell_source_id(cell)
		var source := tileSet.get_source(id) as TileSetAtlasSource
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
		var source := tileSet.get_source(id) as TileSetAtlasSource
		malha.surface_set_material(malha.get_surface_count() - 1, _material(source, tipo, indice, layer.modulate.a))
	var instancia := MeshInstance3D.new()
	instancia.name = layer.name
	instancia.mesh = malha
	instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instancia)


static func _antes(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


## Um tile como dois triângulos. Como no Tiled, o tile fica alinhado pelo canto
## de baixo à esquerda da célula. De pé ([param emPe]), ele fica em cima da
## linha de baixo da célula, esticado no Y por √2; deitado, ele cobre a célula
## (e, se é alto, as de cima).
func _quad(st: SurfaceTool, cell: Vector2i, desloc: Vector2, regiao: Rect2i, tamTextura: Vector2,
		alt: int, emPe: bool, altura: float) -> void:
	var tile := float(tileSize.x)
	var tam := Vector2(regiao.size)
	if alt & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		tam = Vector2(tam.y, tam.x)
	var esquerda := cell.x * tileSize.x + desloc.x
	var baixo := (cell.y + 1) * tileSize.y + desloc.y
	var x0 := esquerda / tile
	var x1 := (esquerda + tam.x) / tile
	var zBaixo := baixo / tile
	# cantos: em cima à esquerda, em cima à direita, embaixo à direita, embaixo à esquerda
	var cantos: Array[Vector3]
	if emPe:
		var topo := tam.y / tile * ESTICA
		cantos = [Vector3(x0, topo, zBaixo), Vector3(x1, topo, zBaixo), Vector3(x1, 0, zBaixo), Vector3(x0, 0, zBaixo)]
	else:
		var zTopo := (baixo - tam.y) / tile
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
static func _material(source: TileSetAtlasSource, tipo: Tipo, indice: int, alfa: float) -> Material:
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
static func _materialAnimado(source: TileSetAtlasSource, coords: Vector2i, quadros: int, tipo: Tipo,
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


static func _shaderAnimado(tipo: Tipo) -> Shader:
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
