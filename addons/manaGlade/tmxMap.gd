class_name TmxMap
extends Node2D
## Carrega um mapa do Tiled (.tmx) do TMW em tempo de execução: monta um
## TileSet com os tilesets do mapa e cria uma TileMapLayer por camada, na
## mesma ordem do Tiled.
##
## Suporta mapas ortogonais e finitos, camadas em base64 (gzip, zlib ou sem
## compressão), CSV ou XML, tilesets externos (.tsx), tiles maiores que a grade
## (alinhados pelo canto de baixo à esquerda, como no Tiled), tiles espelhados e
## as animações do ManaVerse (propriedades animation-frameN/animation-delayN) ou
## do Tiled (<animation>).
##
## Como no ManaVerse, a camada cujo nome começa com "collision" vira física
## (as paredes ganham um quadrado na camada de física 0 do TileSet; a camada
## continua com a visibilidade do Tiled), e a que começa com "fringe" é onde
## os seres andam: ela tem Y-sort, então os filhos dela (ver [method addBeing])
## ficam na frente ou atrás das árvores e casas pela altura do pé. O mapa
## também ganha uma borda de física em volta.

# as divisões inteiras daqui são de propósito (tiles e índices)
@warning_ignore_start("integer_division")

## Mapa carregado no _ready (vazio = não carrega). Numa cena montada pelo
## bakeTmx.gd, é o .tmx de onde ela veio, e o _ready usa as camadas da cena.
@export_file("*.tmx") var tmxPath := ''

# os quatro @export_storage vão na cena montada pelo bakeTmx.gd
## Tamanho do mapa, em tiles.
@export_storage var mapSize := Vector2i.ZERO
## Tamanho da grade, em pixels.
@export_storage var tileSize := Vector2i.ZERO
## Propriedades do mapa (name, music, minimap...).
@export_storage var properties: Dictionary[String, String] = {}
## Camadas de tiles, na ordem de desenho.
var layers: Array[TileMapLayer] = []
## Objetos dos objectgroups, só como dados (warps, scripts...):
## {group, name, type, rect: Rect2, properties: Dictionary[String, String]}.
@export_storage var objects: Array[Dictionary] = []
## TileSet montado com os tilesets do mapa.
var tileSet: TileSet
## Camada de colisão (null se o mapa não tem).
var collision: TileMapLayer
## Camada onde os seres andam (null se o mapa não tem).
var fringe: TileMapLayer

## Tipos de colisão do ManaVerse (o id do tile no tileset de colisão), nos
## mapas com a propriedade version >= 1. Nos antigos, todo tile não 0 é parede.
enum Collision { EMPTY, WALL, AIR, WATER, GROUNDTOP, PLAYER_WALL, MONSTER_WALL }

var _border: StaticBody2D

const FLIP_H := 0x80000000
const FLIP_V := 0x40000000
const FLIP_D := 0x20000000
const GID_MASK := 0x1FFFFFFF
## O animation-delay do ManaVerse é em ticks de 10 ms.
const TICK := 0.01
## Quantos pixels do mini mapa tem cada tile (por lado), como nos do TMW.
const MINIMAP_SCALE := 2


## Nó de XML lido pelo readXml.
class XmlNode:
	var name := ''
	var attrs: Dictionary[String, String] = {}
	var children: Array[XmlNode] = []
	var text := ''

	func attr(key: String, default := '') -> String:
		return attrs.get(key, default)

	func attrInt(key: String, default := 0) -> int:
		return int(attrs[key]) if attrs.has(key) else default

	func child(childName: String) -> XmlNode:
		for c in children:
			if c.name == childName:
				return c
		return null

	func properties() -> Dictionary[String, String]:
		var props: Dictionary[String, String] = {}
		var node := child('properties')
		if node:
			for p in node.children:
				if p.name == 'property':
					props[p.attr('name')] = p.attr('value', p.text)
		return props


## Um tileset do mapa e a fonte (TileSetAtlasSource) que ele virou.
class Tileset:
	var firstGid := 0
	var name := ''
	var tileSize := Vector2i.ZERO
	var columns := 0
	var margin := 0
	var spacing := 0
	var texture: Texture2D
	var source: TileSetAtlasSource
	var sourceId := -1
	## id do tile → [[id do quadro, segundos], ...]
	var animations: Dictionary[int, Array] = {}
	## id do tile → [fonte montada para a animação dele, coords do tile nela].
	var animSources: Dictionary[int, Array] = {}

	func coordsOf(id: int) -> Vector2i:
		return Vector2i(id % columns, id / columns)

	func regionOf(id: int) -> Rect2i:
		var c := coordsOf(id)
		return Rect2i(Vector2i(margin, margin) + c * (tileSize + Vector2i(spacing, spacing)), tileSize)


var _tilesets: Array[Tileset] = []
## As paredes como o servidor as vê (ver [method grid]; null = ainda não
## montada para este mapa).
var _grid: MapGrid


## caminho → cena montada (.scn do bakeTmx.gd) já carregada. Guardar a cena é
## o que segura as texturas dela na memória (a Godot só mantém um recurso
## enquanto alguém tem referência a ele), então voltar ao mapa não lê do disco.
static var _scenes: Dictionary[String, PackedScene] = {}


func _ready() -> void:
	if not layers and find_children('*', 'TileMapLayer', false, false):
		_adoptLayers()  # cena montada pelo bakeTmx.gd
	elif tmxPath and not layers:
		loadTmx(tmxPath)


## Carrega uma cena montada pelo bakeTmx.gd (o mapa já com as camadas e o
## TileSet), trocando o atual como o [method loadTmx]: as camadas da cena vêm
## para este nó. A cena fica guardada para as próximas vezes. Devolve se deu certo.
func loadScene(path: String) -> bool:
	clear()
	if not _scenes.has(path):
		var scene := load(path) as PackedScene if TmwData.hasScene(path) else null
		if scene == null:
			push_error('TmxMap: cena não encontrada: %s' % path)
			return false
		_scenes[path] = scene
	var baked := _scenes[path].instantiate() as TmxMap
	if baked == null:
		push_error('TmxMap: a cena não é de um TmxMap: %s' % path)
		return false
	tmxPath = baked.tmxPath
	mapSize = baked.mapSize
	tileSize = baked.tileSize
	properties = baked.properties
	objects = baked.objects
	# o dono dos nós da cena é o baked, que vai ser apagado
	for node in baked.find_children('*', '', true, false):
		node.owner = null
	for child in baked.get_children():
		baked.remove_child(child)
		add_child(child)
	baked.free()
	_adoptLayers()
	return true


## Acha as camadas, a colisão, a fringe e a borda entre os filhos (os de uma
## cena montada), com as mesmas regras do [method _addLayer].
func _adoptLayers() -> void:
	layers.clear()
	collision = null
	fringe = null
	for child in get_children():
		if child is TileMapLayer:
			layers.append(child)
			var lowerName := String(child.name).to_lower()
			if collision == null and lowerName.begins_with('collision'):
				collision = child
			elif fringe == null and lowerName.begins_with('fringe'):
				fringe = child
	tileSet = layers[0].tile_set if layers else null
	_border = get_node_or_null('Borda') as StaticBody2D


## Apaga o mapa carregado. Os seres postos com [method addBeing] saem junto
## com a camada fringe: tire antes os que ficam (ex.: o jogador, num warp).
func clear() -> void:
	# sai da árvore já, para as camadas do próximo mapa ficarem com os mesmos nomes
	for layer in layers:
		remove_child(layer)
		layer.queue_free()
	layers.clear()
	if _border:
		remove_child(_border)
		_border.queue_free()
		_border = null
	collision = null
	fringe = null
	_grid = null
	objects.clear()
	properties.clear()
	_tilesets.clear()
	tileSet = null
	mapSize = Vector2i.ZERO
	tileSize = Vector2i.ZERO


## Carrega o mapa de [param path], trocando o atual (ver [method clear]).
## Devolve se deu certo.
func loadTmx(path: String) -> bool:
	clear()
	tmxPath = path
	var map := readXml(path)
	if map == null or map.name != 'map':
		push_error('TmxMap: não é um mapa do Tiled: %s' % path)
		return false
	if map.attr('orientation', 'orthogonal') != 'orthogonal':
		push_error('TmxMap: só mapas ortogonais (%s): %s' % [map.attr('orientation'), path])
		return false
	if map.attr('infinite') == '1':
		push_error('TmxMap: mapa infinito não é suportado: %s' % path)
		return false

	mapSize = Vector2i(map.attrInt('width'), map.attrInt('height'))
	tileSize = Vector2i(map.attrInt('tilewidth'), map.attrInt('tileheight'))
	properties = map.properties()
	tileSet = TileSet.new()
	tileSet.tile_size = tileSize
	tileSet.add_physics_layer()

	var dir := path.get_base_dir()
	for node in map.children:
		match node.name:
			'tileset':
				if not _addTileset(node, dir):
					clear()
					return false
			'layer':
				_addLayer(node)
			'objectgroup':
				_addObjects(node)
	_addBorder()
	return true


## Põe um ser (jogador, NPC...) na camada fringe, com o Y-sort dela. Sem
## fringe, ele vai no próprio mapa, por cima das camadas.
func addBeing(being: Node2D) -> void:
	var parent: Node = self
	if fringe:
		parent = fringe
	if being.get_parent():
		being.reparent(parent, false)
	else:
		parent.add_child(being)


## Se o tile [param cell] é parede (sem camada de colisão, nada é).
func isWall(cell: Vector2i) -> bool:
	if collision == null:
		return false
	var data := collision.get_cell_tile_data(cell)
	return data != null and data.get_collision_polygons_count(0) > 0


## Caminho de [param from] até [param to] desviando das paredes, tile a tile:
## o [method MapGrid.findPath] da [method grid], a mesma regra do servidor.
## Vazio = sem mapa.
func findPath(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return grid().findPath(from, to)


## As paredes do mapa (as da camada de colisão, ver [method isWall]) num
## MapGrid do gdMana, o que o servidor também usa (o bakeTmx.gd a salva para
## o Map). Montada na primeira vez de cada mapa.
func grid() -> MapGrid:
	if _grid == null:
		_grid = MapGrid.create(mapSize)
		if collision:
			for cell in collision.get_used_cells():
				if isWall(cell):
					_grid.setWall(cell)
	return _grid


## Centro do tile [param cell], em coordenadas do mapa (é onde o TMW põe os seres).
func cellCenter(cell: Vector2i) -> Vector2:
	return Vector2(cell * tileSize) + Vector2(tileSize) / 2


## Tile em que fica o ponto [param pos] (coordenadas do mapa).
func cellAt(pos: Vector2) -> Vector2i:
	return Vector2i((pos / Vector2(tileSize)).floor())


## O mapa visto de longe, em tons de cinza: as camadas visíveis (menos a de
## colisão), com MINIMAP_SCALE pixels por tile. null = sem mapa.
func renderMinimap() -> Image:
	if mapSize == Vector2i.ZERO:
		return null
	var result := Image.create_empty(mapSize.x * MINIMAP_SCALE, mapSize.y * MINIMAP_SCALE, false, Image.FORMAT_RGBA8)
	var atlases: Dictionary[int, Image] = {}
	for layer in layers:
		if layer == collision or not layer.visible:
			continue
		var tiles := {}  # [fonte, coords, alternativo] → Image
		for cell in layer.get_used_cells():
			var sourceId := layer.get_cell_source_id(cell)
			var key := [sourceId, layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
			var tile: Image = tiles.get(key)
			if tile == null:
				var source := tileSet.get_source(sourceId) as TileSetAtlasSource
				if not atlases.has(sourceId):
					atlases[sourceId] = _imageOf(source.texture)
				tile = _shrinkTile(atlases[sourceId], source.get_tile_texture_region(key[1]), key[2], layer.modulate.a)
				tiles[key] = tile
			# o tile alto sobe a partir da célula, como no mapa
			var pos := Vector2i(cell.x, cell.y + 1) * MINIMAP_SCALE - Vector2i(0, tile.get_height())
			result.blend_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), pos)
	result.convert(Image.FORMAT_L8)
	return result


static func _imageOf(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


## O tile [param region] do [param atlas] na escala do mini mapa: cada pixel é a
## média dos que ele cobre.
func _shrinkTile(atlas: Image, region: Rect2i, alternative: int, opacity: float) -> Image:
	var tile := atlas.get_region(region)
	if alternative & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		tile.rotate_90(CLOCKWISE)
		tile.flip_x()
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_H:
		tile.flip_x()
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_V:
		tile.flip_y()
	# na média, o pixel transparente não pode pesar na cor
	tile.premultiply_alpha()
	var small := (tile.get_size() * MINIMAP_SCALE / tileSize).max(Vector2i.ONE)
	# sem os mipmaps já prontos, a trilinear da Godot vira bilinear (sem média)
	tile.generate_mipmaps()
	tile.resize(small.x, small.y, Image.INTERPOLATE_TRILINEAR)
	tile.clear_mipmaps()
	for y in small.y:
		for x in small.x:
			var color := tile.get_pixel(x, y)
			if color.a > 0.0:
				tile.set_pixel(x, y, Color(color.r / color.a, color.g / color.a, color.b / color.a, color.a * opacity))
	return tile


func _addTileset(node: XmlNode, dir: String) -> bool:
	var ts := Tileset.new()
	ts.firstGid = node.attrInt('firstgid')
	if node.attrs.has('source'):
		var tsxPath := dir.path_join(node.attr('source')).simplify_path()
		node = readXml(tsxPath)
		if node == null or node.name != 'tileset':
			push_error('TmxMap: tileset não encontrado: %s' % tsxPath)
			return false
		dir = tsxPath.get_base_dir()
	ts.name = node.attr('name')
	ts.tileSize = Vector2i(node.attrInt('tilewidth'), node.attrInt('tileheight'))
	ts.margin = node.attrInt('margin')
	ts.spacing = node.attrInt('spacing')

	var image := node.child('image')
	if image == null:
		push_error('TmxMap: tileset sem imagem (coleção de imagens não é suportada): %s' % ts.name)
		return false
	var imagePath := dir.path_join(image.attr('source')).simplify_path()
	ts.texture = TmwData.texture(imagePath)
	if ts.texture == null:
		push_error('TmxMap: imagem do tileset não encontrada: %s' % imagePath)
		return false
	var width := image.attrInt('width', ts.texture.get_width())
	ts.columns = node.attrInt('columns', (width - 2 * ts.margin + ts.spacing) / (ts.tileSize.x + ts.spacing))

	for tile in node.children:
		if tile.name == 'tile':
			var frames := _readAnimation(tile)
			if frames:
				ts.animations[tile.attrInt('id')] = frames

	ts.source = TileSetAtlasSource.new()
	ts.source.resource_name = ts.name
	ts.source.texture = ts.texture
	ts.source.texture_region_size = ts.tileSize
	ts.source.margins = Vector2i(ts.margin, ts.margin)
	ts.source.separation = Vector2i(ts.spacing, ts.spacing)
	ts.sourceId = tileSet.add_source(ts.source)
	_tilesets.append(ts)
	return true


## Quadros da animação de um tile, no formato do ManaVerse ou do Tiled.
func _readAnimation(tile: XmlNode) -> Array:
	var frames := []
	var props := tile.properties()
	var i := 0
	while props.has('animation-frame%d' % i) and props.has('animation-delay%d' % i):
		frames.append([int(props['animation-frame%d' % i]), int(props['animation-delay%d' % i]) * TICK])
		i += 1
	var animation := tile.child('animation')
	if not frames and animation:
		for frame in animation.children:
			if frame.name == 'frame':
				frames.append([frame.attrInt('tileid'), frame.attrInt('duration') / 1000.0])
	return frames


func _addLayer(node: XmlNode) -> void:
	var layer := TileMapLayer.new()
	layer.name = node.attr('name')
	layer.tile_set = tileSet
	layer.visible = node.attr('visible', '1') != '0'
	layer.modulate.a = float(node.attr('opacity', '1'))
	layer.position = Vector2(float(node.attr('offsetx', '0')), float(node.attr('offsety', '0')))
	add_child(layer)
	layers.append(layer)
	var lowerName := layer.name.to_lower()
	var isCollision := collision == null and lowerName.begins_with('collision')
	if isCollision:
		collision = layer
	elif fringe == null and lowerName.begins_with('fringe'):
		fringe = layer
		layer.y_sort_enabled = true
		# o tile entra na ordem pelo alto da célula: o ser fica na frente dos
		# tiles da fileira em que a origem dele está (o cellAt) e atrás dos da
		# de baixo. Não é a regra do ManaVerse (pelo pé): ver
		# docs/cliente-tmwBr.md, "Ordem na fringe"
		layer.y_sort_origin = -tileSize.y / 2

	var size := Vector2i(node.attrInt('width', mapSize.x), node.attrInt('height', mapSize.y))
	var gids := _readData(node.child('data'), size.x * size.y)
	if gids.is_empty():
		push_error('TmxMap: camada sem dados: %s' % layer.name)
		return
	var cache := {}  # gid → [fonte, coords, alternativo]
	for i in gids.size():
		var gid := gids[i]
		if gid == 0:
			continue
		var cell: Array = cache.get(gid, [])
		if not cell:
			cell = _cellFor(gid)
			cache[gid] = cell
			if isCollision and cell[0] >= 0 and _isWallGid(gid):
				_makeWall(tileSet.get_source(cell[0]).get_tile_data(cell[1], 0))
		if cell[0] >= 0:
			layer.set_cell(Vector2i(i % size.x, i / size.x), cell[0], cell[1], cell[2])


## Se o gid, na camada de colisão, é parede (para o jogador).
func _isWallGid(gid: int) -> bool:
	var id := gid & GID_MASK
	var ts := _tilesetOf(id)
	if ts == null:
		return false
	id -= ts.firstGid
	if int(properties.get('version', '0')) >= 1:
		return id == Collision.WALL or id == Collision.PLAYER_WALL
	return id != 0


func _makeWall(data: TileData) -> void:
	if data.get_collision_polygons_count(0) > 0:
		return
	var half := Vector2(tileSize) / 2
	data.add_collision_polygon(0)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]))


## Paredes em volta do mapa, para ninguém sair por onde não há colisão.
func _addBorder() -> void:
	_border = StaticBody2D.new()
	_border.name = 'Borda'
	var size := Vector2(mapSize * tileSize)
	var segments := [[Vector2.ZERO, Vector2(size.x, 0)], [Vector2(size.x, 0), size],
			[size, Vector2(0, size.y)], [Vector2(0, size.y), Vector2.ZERO]]
	for points in segments:
		var shape := CollisionShape2D.new()
		shape.shape = SegmentShape2D.new()
		shape.shape.a = points[0]
		shape.shape.b = points[1]
		_border.add_child(shape)
	add_child(_border)


## Os gids da camada (com os bits de espelhamento), na ordem das linhas.
func _readData(data: XmlNode, count: int) -> PackedInt64Array:
	var gids := PackedInt64Array()
	if data == null:
		return gids
	match data.attr('encoding'):
		'base64':
			var bytes := Marshalls.base64_to_raw(data.text.strip_edges())
			match data.attr('compression'):
				'gzip':
					bytes = bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
				'zlib':
					bytes = bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
				'zstd':
					bytes = bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_ZSTD)
				'':
					pass
				var other:
					push_error('TmxMap: compressão desconhecida: %s' % other)
					return gids
			gids.resize(bytes.size() / 4)
			for i in gids.size():
				gids[i] = bytes.decode_u32(i * 4)
		'csv':
			for value in data.text.split(',', false):
				gids.append(int(value.strip_edges()))
		'':
			for tile in data.children:
				if tile.name == 'tile':
					gids.append(tile.attrInt('gid'))
		var other:
			push_error('TmxMap: codificação desconhecida: %s' % other)
			return gids
	if gids.size() != count:
		push_error('TmxMap: camada com %d tiles, esperava %d' % [gids.size(), count])
		gids.resize(count)
	return gids


## O tileset de um gid (sem os bits de espelhamento): o de maior firstgid <= gid.
func _tilesetOf(id: int) -> Tileset:
	var ts: Tileset = null
	for t in _tilesets:
		if t.firstGid <= id and (ts == null or t.firstGid > ts.firstGid):
			ts = t
	return ts


## [fonte, coords no atlas, alternativo] de um gid (fonte -1 = não existe).
func _cellFor(gid: int) -> Array:
	var id := gid & GID_MASK
	var ts := _tilesetOf(id)
	if ts == null:
		push_warning('TmxMap: gid sem tileset: %d' % id)
		return [-1, Vector2i.ZERO, 0]
	id -= ts.firstGid

	var alternative := 0
	if gid & FLIP_H:
		alternative |= TileSetAtlasSource.TRANSFORM_FLIP_H
	if gid & FLIP_V:
		alternative |= TileSetAtlasSource.TRANSFORM_FLIP_V
	if gid & FLIP_D:
		alternative |= TileSetAtlasSource.TRANSFORM_TRANSPOSE

	if ts.animations.has(id):
		var anim := _animSource(ts, id)
		if anim:
			return [anim[0], anim[1], alternative]

	var coords := ts.coordsOf(id)
	if not ts.source.has_tile(coords):
		if not ts.source.has_room_for_tile(coords, Vector2i.ONE, 1, Vector2i.ZERO, 1):
			push_warning('TmxMap: tile %d fora da imagem do tileset %s' % [id, ts.name])
			return [-1, Vector2i.ZERO, 0]
		ts.source.create_tile(coords)
		_alignTile(ts.source.get_tile_data(coords, 0), ts.tileSize)
	return [ts.sourceId, coords, alternative]


## A Godot centraliza o tile na célula; o Tiled alinha pelo canto de baixo à esquerda.
func _alignTile(data: TileData, size: Vector2i) -> void:
	data.texture_origin = Vector2i(-(size.x - tileSize.x) / 2, (size.y - tileSize.y) / 2)


## Fonte com uma animação só, porque a Godot exige os quadros vizinhos no atlas
## a partir do próprio tile (no TMW, o tile animado é outro, e os quadros podem
## ser usados soltos no mapa). Quadros seguidos na mesma linha usam a textura
## do tileset; senão, eles são copiados lado a lado numa textura nova.
## Devolve [fonte, coords], ou [] se não deu para montar (o tile fica parado).
func _animSource(ts: Tileset, id: int) -> Array:
	if ts.animSources.has(id):
		return ts.animSources[id]
	var frames: Array = ts.animations[id]
	var first: int = frames[0][0]
	var inRow := ts.coordsOf(first).x + frames.size() <= ts.columns
	for i in frames.size():
		inRow = inRow and frames[i][0] == first + i

	var source := TileSetAtlasSource.new()
	source.resource_name = '%s #%d' % [ts.name, id]
	source.texture_region_size = ts.tileSize
	var coords := Vector2i.ZERO
	if inRow:
		source.texture = ts.texture
		source.margins = Vector2i(ts.margin, ts.margin)
		source.separation = Vector2i(ts.spacing, ts.spacing)
		coords = ts.coordsOf(first)
	else:
		var image := ts.texture.get_image()
		if image == null:
			push_warning('TmxMap: sem a imagem do tileset %s para montar a animação do tile %d' % [ts.name, id])
			ts.animations.erase(id)
			return []
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var strip := Image.create_empty(ts.tileSize.x * frames.size(), ts.tileSize.y, false, Image.FORMAT_RGBA8)
		for i in frames.size():
			strip.blit_rect(image, ts.regionOf(frames[i][0]), Vector2i(i * ts.tileSize.x, 0))
		source.texture = ImageTexture.create_from_image(strip)
	source.create_tile(coords)
	source.set_tile_animation_frames_count(coords, frames.size())
	for i in frames.size():
		source.set_tile_animation_frame_duration(coords, i, maxf(frames[i][1], 0.01))
	_alignTile(source.get_tile_data(coords, 0), ts.tileSize)
	ts.animSources[id] = [tileSet.add_source(source), coords]
	return ts.animSources[id]


func _addObjects(group: XmlNode) -> void:
	var groupName := group.attr('name')
	for node in group.children:
		if node.name != 'object':
			continue
		objects.append({
			'group': groupName,
			'name': node.attr('name'),
			'type': node.attr('type', node.attr('class')),
			'rect': Rect2(float(node.attr('x', '0')), float(node.attr('y', '0')),
					float(node.attr('width', '0')), float(node.attr('height', '0'))),
			'properties': node.properties(),
		})


## Lê um XML inteiro numa árvore de XmlNode (devolve o elemento raiz, ou null).
static func readXml(path: String) -> XmlNode:
	var xml := XMLParser.new()
	if xml.open(path) != OK:
		return null
	var root := XmlNode.new()
	var stack: Array[XmlNode] = [root]
	while xml.read() == OK:
		match xml.get_node_type():
			XMLParser.NODE_ELEMENT:
				var node := XmlNode.new()
				node.name = xml.get_node_name()
				for i in xml.get_attribute_count():
					node.attrs[xml.get_attribute_name(i)] = xml.get_attribute_value(i)
				stack.back().children.append(node)
				if not xml.is_empty():
					stack.append(node)
			XMLParser.NODE_ELEMENT_END:
				stack.pop_back()
			XMLParser.NODE_TEXT:
				stack.back().text += xml.get_node_data()
	return root.children[0] if root.children else null
