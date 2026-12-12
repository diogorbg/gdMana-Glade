class_name TmwItems
extends RefCounted
## Os itens do TMW no cliente, lidos do items.xml (uma vez, na primeira
## consulta): o nome que o jogador vê, a descrição, o efeito, o ícone e os
## sprites de equipamento. É a parte do item que não vem do servidor (o
## items.tsv, que é o item_db). Os textos vêm como estão no XML:
## quem mostra passa pelo tr().

const ITEMS_XML := 'items.xml'

## Um item do items.xml.
class Info:
	var id := 0
	## O nome que o jogador vê (às vezes outro que o name do servidor).
	var name := ''
	var description := ''
	## O texto do efeito (ex.: "lvl 1, +15 Dano, 1 Alcance"; '' = nenhum).
	var effect := ''
	## O type do XML: generic, usable, equip-1hand, equip-head, hairsprite...
	var type := ''
	var weight := 0
	## O weapon-type das armas (knife, sword, bow...; '' = não é arma).
	var weaponType := ''
	## A ação dos sprites no golpe com esta arma equipada (o attack-action;
	## ex.: attack_bow nos arcos, que só têm o sprite nela). Sem ele, attack,
	## como o ItemInfo::setAttackAction do ManaVerse.
	var attackAction := 'attack'
	## O efeito do projétil do golpe (o missile-particle, já com o caminho do
	## projeto; '' = nenhum) e os missile-* dele, com os padrões do ManaVerse
	## (o MissileInfo). Quem atira é o TmwMissile.fire.
	var missile := ''
	var missileZ := 32.0
	var missileSpeed := 7.0
	var missileDieDistance := 8.0
	var missileLifetime := 500
	## O caminho do ícone ('' = sem ícone).
	var image := ''
	## A tinta do ícone: o que vem depois do | no image (ex.: "G:#22ff22").
	var imageDye := ''
	## Os sprites de equipamento: [[xml, tinta, gênero], ...], com o gênero
	## "male", "female" ou '' (os dois). A tinta vai no [member TmwSprite.dye].
	var sprites: Array = []

## id → Info
static var _db: Dictionary[int, Info] = {}
## id → ícone já com a tinta (null = sem ícone)
static var _icons: Dictionary[int, Texture2D] = {}


## O item [param id] (null se o items.xml não tem).
static func infoOf(id: int) -> Info:
	if _db.is_empty():
		_loadDb()
	return _db.get(id)


## Se o items.xml tem o item.
static func has(id: int) -> bool:
	return infoOf(id) != null


## O nome do item ('' se o items.xml não tem).
static func nameOf(id: int) -> String:
	var info := infoOf(id)
	return info.name if info else ''


## O nome do item já traduzido (o tr()): o do items.xml ou, sem ele, o do
## servidor (o [Registry]; '' se nenhum dos dois o conhece).
static func displayNameOf(id: int) -> String:
	var text := nameOf(id)
	if not text:
		var res := Registry.getItem(id)
		text = res.name if res else ''
	return TranslationServer.translate(text)


## Os itens (id → quantidade) num texto: 'Adaga, Flecha x12'.
static func listText(items: Dictionary[int, int]) -> String:
	var names := PackedStringArray()
	for id in items:
		names.append(displayNameOf(id) + (' x%d' % items[id] if items[id] > 1 else ''))
	return ', '.join(names)


## A descrição do item ('' se o items.xml não tem).
static func descriptionOf(id: int) -> String:
	var info := infoOf(id)
	return info.description if info else ''


## Se o item se equipa (o type equip-* do items.xml).
static func isEquipment(id: int) -> bool:
	var info := infoOf(id)
	return info != null and info.type.begins_with('equip-')


## O ícone do item, já com a tinta (null se ele não tem ícone ou a imagem não
## está no projeto). Fica guardado depois da primeira vez.
static func iconOf(id: int) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var info := infoOf(id)
	var icon: Texture2D = null
	if info and info.image:
		icon = TmwData.texture(info.image)
		if icon and info.imageDye:
			icon = ImageTexture.create_from_image(TmwSprite.dyeImage(icon.get_image(), info.imageDye))
		elif not icon:
			push_warning('TmwItems: ícone do item %d não encontrado: %s' % [id, info.image])
	_icons[id] = icon
	return icon


## A imagem do alvo "item:<id>" de uma página: o ícone do item. É o imageOf do
## [Markdown] (null com outro alvo).
static func pageImage(target: String) -> Texture2D:
	if not target.begins_with(DialogChannel.ITEM_IMAGE): return null
	return iconOf(int(target.trim_prefix(DialogChannel.ITEM_IMAGE)))


static func _loadDb() -> void:
	var root := TmxMap.readXml(TmwData.path(ITEMS_XML))
	if root == null:
		push_error('TmwItems: items.xml não encontrado: %s' % TmwData.path(ITEMS_XML))
		return
	var graphics := TmwData.path('graphics')
	for node in root.children:
		if node.name != 'item':
			continue
		var info := Info.new()
		info.id = node.attrInt('id')
		info.name = node.attr('name')
		info.description = node.attr('description')
		info.effect = node.attr('effect').strip_edges()
		info.type = node.attr('type')
		info.weight = node.attrInt('weight')
		info.weaponType = node.attr('weapon-type')
		info.attackAction = node.attr('attack-action', 'attack')
		# relativo à raiz dos dados, como o image e os sprites (sem a tinta)
		var missile := node.attr('missile-particle').get_slice('|', 0)
		if missile:
			info.missile = TmwData.path(missile)
			info.missileZ = float(node.attr('missile-z', '32'))
			info.missileSpeed = float(node.attr('missile-speed', '7'))
			info.missileDieDistance = float(node.attr('missile-diedistance', '8'))
			info.missileLifetime = node.attrInt('missile-lifetime', 500)
		var image := node.attr('image')
		if image:
			info.image = graphics.path_join('items').path_join(image.get_slice('|', 0))
			info.imageDye = image.get_slice('|', 1) if image.contains('|') else ''
		for s in node.children:
			if s.name == 'sprite':
				var text := s.text.strip_edges()
				info.sprites.append([graphics.path_join('sprites').path_join(text.get_slice('|', 0)),
						text.get_slice('|', 1) if text.contains('|') else '', s.attr('gender')])
		if _db.has(info.id):
			push_warning('TmwItems: item %d repetido no items.xml (vale o primeiro)' % info.id)
			continue
		_db[info.id] = info
