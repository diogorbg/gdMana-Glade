extends Node3D
## Espelha em 3D o que o jogo 2D desenha no mapa (os seres da fringe, os
## números de dano...), para o testePraiaPorto3d: a cada quadro, cada
## TmwSprite, Sprite2D, ColorRect, Label e partícula vira um Sprite3D ou Label3D de pé no
## lugar do pé do ser (_peDe), com o mesmo quadro, a mesma tinta e o
## mesmo modulate. A marca de seleção (GladeBeing.selected) vira uma elipse no
## chão. O 2D continua mandando em tudo: aqui só se copia.
##
## Fica com a mesma escala do TmxMap3D (ponha o transform dele aqui): as
## coordenadas locais são as do mapa 3D, 1 = um tile.
##
## De pé, como os tiles da fringe, tudo é esticado no Y por √2. As camadas de
## um ser ficam um fio à frente uma da outra, na ordem da árvore (a ordem de
## desenho do 2D). O texto (nomes e números de dano) fica sempre por cima.
##
## Não espelha o _draw de outros nós (ex.: a flecha do TmwMissile e o círculo
## da mira).

const ESTICA := TmxMap3D.ESTICA
const DYE3D := preload('res://addons/manaGlade/dye3d.gdshader')
## Quanto cada camada de um ser fica à frente da anterior, em tiles.
const ENTRE_CAMADAS := 0.001
## Quanto o ser fica à frente do plano do pé, em tiles: parado, o pé fica na
## borda de baixo do tile, no mesmo plano dos tiles de pé da fileira dele, e o
## ManaVerse o desenha depois deles.
const NA_FRENTE := 0.005
## Altura da marca de seleção acima do chão (acima das camadas do chão).
const ALTURA_MARCA := 0.02

## Pixels da tela por pixel do sprite: o texto é desenhado nesse tamanho, para
## ficar nítido.
var zoom := 2

## Tamanho do tile, em pixels (o do mapa).
var _tile := 32.0
## id do nó 2D → nó 3D que o espelha.
var _nos: Dictionary[int, Node3D] = {}
## id do ser → a marca de seleção dele.
var _marcas: Dictionary[int, MeshInstance3D] = {}
## Os seres que o mouse pode achar: [ser, pé (local), retângulo dos sprites em
## pixels, em volta do pé]. Refeito no atualizar.
var _alvos: Array[Array] = []
## A elipse da marca de seleção (uma só para todas).
var _malhaMarca: ArrayMesh
## Texturas brancas por tamanho, para os ColorRect.
var _brancas: Dictionary[Vector2i, ImageTexture] = {}


## Copia os [param itens] (nós 2D com as coordenadas do [param mapa]; o pé de
## cada um pelo _peDe) e os desenháveis dentro deles.
func atualizar(mapa: TmxMap, itens: Array[Node2D]) -> void:
	_tile = mapa.tileSize.x
	_alvos.clear()
	var vistos: Dictionary[int, bool] = {}
	for item in itens:
		var visivel := item.is_visible_in_tree()
		var desenhaveis: Array[CanvasItem] = []
		_desenhaveis(item, desenhaveis)
		var deslocPe := _peDe(item, desenhaveis)
		var pe := mapa.to_local(item.global_position) + deslocPe
		var base := Vector3(pe.x, 0, pe.y) / _tile
		var rect := Rect2()
		var ordem := 0
		for d in desenhaveis:
			vistos[d.get_instance_id()] = true
			var r := _espelhar(d, item, deslocPe, base, ordem, visivel)
			if r.has_area():
				rect = r if not rect.has_area() else rect.merge(r)
			ordem += 1
		if item is TmwBeing:
			_marcar(item, base, visivel, vistos)
			if visivel and rect.has_area():
				_alvos.append([item, base, rect])
	for id in _nos.keys():
		if not vistos.has(id):
			_nos[id].queue_free()
			_nos.erase(id)
	for id in _marcas.keys():
		if not vistos.has(id):
			_marcas[id].queue_free()
			_marcas.erase(id)


## Apaga tudo (ex.: na troca de mapa).
func limpar() -> void:
	for no in _nos.values():
		no.queue_free()
	for marca in _marcas.values():
		marca.queue_free()
	_nos.clear()
	_marcas.clear()
	_alvos.clear()


## O ponto do mapa 2D (pixels) que fica embaixo do ponto [param posTela] da
## tela, se ele cai em cima de um ser (o retângulo dos sprites dele, de pé):
## é o ponto do sprite 2D que tem o mesmo pixel. Com vários, o da frente.
## Sem ser, Vector2.INF.
func pontoNoSer(camera: Camera3D, posTela: Vector2) -> Vector2:
	var origem := to_local(camera.project_ray_origin(posTela))
	var fim := to_local(camera.project_ray_origin(posTela) + camera.project_ray_normal(posTela))
	var direcao := fim - origem
	if is_zero_approx(direcao.z):
		return Vector2.INF
	var melhor := Vector2.INF
	var frente := -INF
	for alvo in _alvos:
		var base: Vector3 = alvo[1]
		# o raio no plano de pé do ser (z do pé)
		var t := (base.z - origem.z) / direcao.z
		if t <= 0 or base.z <= frente:
			continue
		var ponto := origem + direcao * t
		var desloc := Vector2(ponto.x - base.x, -ponto.y / ESTICA) * _tile
		if (alvo[2] as Rect2).has_point(desloc):
			frente = base.z
			melhor = Vector2(base.x, base.z) * _tile + desloc
	return melhor


## Põe em [param lista] o nó e os descendentes que se espelham, na ordem da árvore.
func _desenhaveis(no: Node, lista: Array[CanvasItem]) -> void:
	if no is CanvasItem and no.material == TmwGhost.MATERIAL:
		return  # o fantasma do item encoberto é só do 2D
	if no is TmwSprite or no is Sprite2D or no is ColorRect or no is Label or no is TmwParticles:
		lista.append(no)
	for filho in no.get_children():
		if filho is CanvasItem:
			_desenhaveis(filho, lista)


## O modulate de [param d] como desenhado: o self_modulate dele vezes os
## modulate dele até o [param item].
static func _modulate(d: CanvasItem, item: Node2D) -> Color:
	var cor := d.self_modulate
	var no: Node = d
	while no is CanvasItem:
		cor *= (no as CanvasItem).modulate
		if no == item:
			break
		no = no.get_parent()
	return cor


## Onde o [param item] toca o chão, em relação à origem dele: o
## [method TmwBeing.foot] dos seres; nos outros com TmwSprite (o jogador, o
## corpo do monstro) ou partículas (os efeitos do mapa), o pé dos sprites; no resto (os números de dano), a origem.
static func _peDe(item: Node2D, desenhaveis: Array[CanvasItem]) -> Vector2:
	if item is TmwBeing:
		return (item as TmwBeing).foot()
	for d in desenhaveis:
		if d is TmwSprite or d is TmwParticles:
			return Vector2(0, TmwSprite.FOOT_Y)
	return Vector2.ZERO


## Copia um desenhável. Devolve o retângulo dele em pixels, em volta do pé do
## [param item] (que fica [param deslocPe] abaixo da origem dele; vazio se não
## aparece ou é texto).
func _espelhar(d: CanvasItem, item: Node2D, deslocPe: Vector2, base: Vector3, ordem: int, visivel: bool) -> Rect2:
	var desloc := d.get_global_transform().origin - item.global_position - deslocPe
	if d is Label:
		_texto(d, item, base, desloc, visivel and d.is_visible_in_tree())
		return Rect2()
	if d is TmwParticles:
		_particulas(d, item, base + Vector3(0, 0, NA_FRENTE + ordem * ENTRE_CAMADAS), desloc, visivel and d.is_visible_in_tree())
		return Rect2()
	var sprite := _nos.get(d.get_instance_id()) as Sprite3D
	if sprite == null:
		sprite = _novoSprite()
		_nos[d.get_instance_id()] = sprite
	var textura: Texture2D = null
	var regiao := Rect2()
	var rect := Rect2()  # em pixels, em volta do pé (y para baixo)
	sprite.flip_h = false
	sprite.flip_v = false
	if d is TmwSprite:
		textura = d.frameTexture()
		regiao = d.frameRegion()
		rect = d.frameRect()
	elif d is Sprite2D:
		textura = d.texture
		rect = d.get_rect()
		if d.region_enabled:
			regiao = d.region_rect
		elif textura:
			var tam := textura.get_size() / Vector2(d.hframes, d.vframes)
			regiao = Rect2(Vector2(d.frame_coords) * tam, tam)
		sprite.flip_h = d.flip_h
		sprite.flip_v = d.flip_v
	elif d is ColorRect:
		var tam := Vector2i(d.size.round())
		if tam.x > 0 and tam.y > 0:
			textura = _branca(tam)
			regiao = Rect2(Vector2.ZERO, tam)
			rect = Rect2(Vector2.ZERO, d.size)
	sprite.visible = visivel and textura != null and d.is_visible_in_tree()
	if not sprite.visible:
		return Rect2()
	rect.position += desloc
	if sprite.texture != textura:
		sprite.texture = textura
	if sprite.region_rect != regiao:
		sprite.region_rect = regiao
	# o Sprite3D sem centered tem o canto de baixo à esquerda no offset, com y para cima
	var offset := Vector2(rect.position.x, -rect.end.y)
	if sprite.offset != offset:
		sprite.offset = offset
	sprite.position = base + Vector3(0, 0, NA_FRENTE + ordem * ENTRE_CAMADAS)
	sprite.modulate = _modulate(d, item) * (d.color if d is ColorRect else Color.WHITE)
	_tingir(sprite, d.material as ShaderMaterial if d is TmwSprite else null, textura)
	return rect


## Cada partícula do efeito vira um Sprite3D do grupo dele (os que sobram se
## escondem), um fio à frente da anterior.
func _particulas(d: TmwParticles, item: Node2D, base: Vector3, desloc: Vector2, visivel: bool) -> void:
	var grupo: Node3D = _nos.get(d.get_instance_id())
	if grupo == null:
		grupo = Node3D.new()
		add_child(grupo)
		_nos[d.get_instance_id()] = grupo
	grupo.visible = visivel
	if not visivel:
		return
	var cor := _modulate(d, item)
	var usados: Array[int] = [0] # numa lista, para a lambda mudar
	d.eachVisible(func(textura: Texture2D, rect: Rect2, regiao: Rect2, alfa: float) -> void:
		var i := usados[0]
		usados[0] += 1
		var sprite := grupo.get_child(i) as Sprite3D if i < grupo.get_child_count() else _novoSprite(grupo)
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sprite.visible = true
		sprite.texture = textura
		sprite.region_rect = regiao
		sprite.offset = Vector2(rect.position.x + desloc.x, -rect.end.y - desloc.y)
		sprite.position = base + Vector3(0, 0, i * ENTRE_CAMADAS / TmwParticles.MAX_PARTICLES)
		sprite.render_priority = 1
		sprite.modulate = Color(cor, cor.a * alfa))
	for i in range(usados[0], grupo.get_child_count()):
		(grupo.get_child(i) as Sprite3D).visible = false


func _novoSprite(pai: Node3D = self) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.centered = false
	sprite.region_enabled = true
	sprite.pixel_size = 1.0 / _tile
	sprite.scale.y = ESTICA
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(sprite)
	return sprite


## A tinta do TmwSprite (o material do dye.gdshader) no dye3d.gdshader, com
## as mesmas paletas. Sem tinta, o material do próprio Sprite3D.
func _tingir(sprite: Sprite3D, tinta: ShaderMaterial, textura: Texture2D) -> void:
	if tinta == null:
		sprite.material_override = null
		return
	var material := sprite.material_override as ShaderMaterial
	if material == null or material.get_meta('tinta') != tinta:
		material = ShaderMaterial.new()
		material.shader = DYE3D
		material.set_meta('tinta', tinta)
		material.set_shader_parameter('palettes', tinta.get_shader_parameter('palettes'))
		material.set_shader_parameter('channels', tinta.get_shader_parameter('channels'))
		sprite.material_override = material
	if material.get_shader_parameter('textura') != textura:
		material.set_shader_parameter('textura', textura)


## Um Label vira um Label3D de pé, sempre por cima, no centro do retângulo dele.
## A fonte vai no tamanho da tela (vezes o zoom), para ficar nítida.
func _texto(label: Label, item: Node2D, base: Vector3, desloc: Vector2, visivel: bool) -> void:
	var texto := _nos.get(label.get_instance_id()) as Label3D
	if texto == null:
		texto = Label3D.new()
		texto.scale.y = ESTICA
		texto.no_depth_test = true
		texto.render_priority = 100
		texto.outline_render_priority = 99
		texto.double_sided = true
		texto.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		add_child(texto)
		_nos[label.get_instance_id()] = texto
	texto.visible = visivel and label.text != ''
	if not texto.visible:
		return
	if texto.text != label.text:
		texto.text = label.text
	var tamanho := label.get_theme_font_size('font_size') * zoom
	if texto.font_size != tamanho:
		texto.font_size = tamanho
		texto.outline_size = label.get_theme_constant('outline_size') * zoom
		texto.pixel_size = 1.0 / (_tile * zoom)
	var centro := desloc + label.size / 2.0
	texto.position = base + Vector3(centro.x / _tile, -centro.y / _tile * ESTICA, 0)
	var cor := _modulate(label, item)
	texto.modulate = label.get_theme_color('font_color') * cor
	texto.outline_modulate = label.get_theme_color('font_outline_color') * cor


## A marca de seleção do [param ser]: uma elipse no chão, na cor dele.
func _marcar(ser: TmwBeing, base: Vector3, visivel: bool, vistos: Dictionary[int, bool]) -> void:
	var id := ser.get_instance_id()
	var marca: MeshInstance3D = _marcas.get(id)
	if not ser.model.selected or not visivel:
		if marca:
			marca.visible = false
		return
	if marca == null:
		marca = MeshInstance3D.new()
		marca.mesh = _elipse()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		marca.material_override = material
		marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(marca)
		_marcas[id] = marca
	vistos[id] = true
	marca.visible = true
	marca.position = base + Vector3(0, ALTURA_MARCA, 0)
	(marca.material_override as StandardMaterial3D).albedo_color = ser.model.markColor


## A elipse da marca, como o TmwBeing._draw: um arco de raio MARK_SIZE.x e 2
## pixels de largura, achatado no y (no chão, o z) por MARK_SIZE.y / MARK_SIZE.x.
func _elipse() -> ArrayMesh:
	if _malhaMarca:
		return _malhaMarca
	var raio := TmwBeing.MARK_SIZE.x
	var achatar := TmwBeing.MARK_SIZE.y / TmwBeing.MARK_SIZE.x
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 33:
		var angulo := TAU * i / 32.0
		var dir := Vector3(cos(angulo), 0, sin(angulo) * achatar) / _tile
		st.add_vertex(dir * (raio - 1.0))
		st.add_vertex(dir * (raio + 1.0))
	_malhaMarca = st.commit()
	return _malhaMarca


func _branca(tam: Vector2i) -> ImageTexture:
	if not _brancas.has(tam):
		var imagem := Image.create_empty(tam.x, tam.y, false, Image.FORMAT_RGBA8)
		imagem.fill(Color.WHITE)
		_brancas[tam] = ImageTexture.create_from_image(imagem)
	return _brancas[tam]
