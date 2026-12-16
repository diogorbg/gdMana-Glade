class_name TmwItems
extends GladeItems
## Os itens do TMW no cliente, lidos do items.xml (uma vez, na primeira
## consulta): o nome que o jogador vê, a descrição, o efeito, o ícone e os
## sprites de equipamento. É a parte do item que não vem do servidor (o
## items.tsv, que é o item_db). O [Info] traz os textos como estão no XML.

const ITEMS_XML := 'items.xml'
## Os atributos do items.xml que viram texto na dica (o itemfields.xml do
## ManaVerse). Sem ele, só o effect aparece.
const FIELDS_XML := 'itemfields.xml'

## Um item do items.xml.
class Info:
	var id := 0
	## O nome que o jogador vê (às vezes outro que o name do servidor).
	var name := ''
	var description := ''
	## Os números do item (o ataque, a vida que cura...), na ordem do
	## itemfields.xml: [[descrição com o %s, valor], ...]. Prontos para mostrar:
	## [method effectLines].
	var stats: Array[PackedStringArray] = []
	## O efeito que não é um número do itemfields.xml ('' = nenhum).
	var effect := ''
	## O type do XML: generic, usable, coin, quest, equip-1hand, equip-head, hairsprite...
	## Ver [method categoryOf].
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
## Os campos do itemfields.xml, na ordem: [[nome, descrição, signed], ...].
static var _fields: Array[Array] = []


## O item [param id] (null se o items.xml não tem).
static func infoOf(id: int) -> Info:
	if _db.is_empty():
		_loadDb()
	return _db.get(id)


## O nome do item ('' se o items.xml não tem), sem traduzir.
static func nameOf(id: int) -> String:
	var info := infoOf(id)
	return info.name if info else ''


## O do items.xml ou, sem ele, o do servidor.
func displayNameOf(id: int) -> String:
	var text := nameOf(id)
	return TranslationServer.translate(text) if text else super(id)


func descriptionOf(id: int) -> String:
	var info := infoOf(id)
	return TranslationServer.translate(info.description) if info and info.description else ''


## Os números do itemfields.xml ('Ataque: +15') e o effect.
func effectLines(id: int) -> PackedStringArray:
	var lines := PackedStringArray()
	var info := infoOf(id)
	if info:
		for stat in info.stats:
			lines.append(_fieldText(stat[0], stat[1]))
		if info.effect:
			lines.append(TranslationServer.translate(info.effect))
	return lines


## Os números que o servidor manda, na ordem e com os textos do itemfields.xml.
## O {nome} na descrição é outro número do item, que não tem linha própria.
## O que ele não descreve sai como no [GladeItems].
func fieldLines(fields: Dictionary) -> PackedStringArray:
	if _db.is_empty():
		_loadDb()
	var lines := PackedStringArray()
	var rest := fields.duplicate()
	for field in _fields:
		if rest.has(field[0]):
			var text := _fieldText(field[1], _signedText(GladeNumber.text(rest[field[0]]), field[2]))
			for other: String in fields:
				var tag := '{%s}' % other
				if tag in text:
					text = text.replace(tag, GladeNumber.text(fields[other]))
					rest.erase(other)
			lines.append(text)
			rest.erase(field[0])
	lines.append_array(super(rest))
	return lines


## A descrição do itemfields.xml com o valor no %s.
static func _fieldText(description: String, value: String) -> String:
	return TranslationServer.translate(description).replace('%s', value).replace('%%', '%')


static func _signedText(value: String, signed: bool) -> String:
	return '+' + value if signed and not value.begins_with('-') else value


## Pelo type do items.xml (GENERIC, se ele não tem o item).
func categoryOf(id: int) -> Category:
	var info := infoOf(id)
	if not info:
		return Category.GENERIC
	if info.type.begins_with('equip-'):
		return Category.EQUIPMENT
	match info.type:
		'usable': return Category.USABLE
		'coin': return Category.COIN
		'quest': return Category.QUEST
	return Category.GENERIC


## O nome do type do items.xml.
func kindOf(id: int) -> String:
	var info := infoOf(id)
	match info.type if info else '':
		'usable': return tr('Usable')
		'coin': return tr('Coin')
		'equip-1hand': return tr('One-handed weapon')
		'equip-2hand': return tr('Two-handed weapon')
		'equip-ammo': return tr('Ammunition')
		'equip-shield': return tr('Shield')
		'equip-head': return tr('Head')
		'equip-torso': return tr('Torso')
		'equip-arms': return tr('Hands')
		'equip-legs': return tr('Legs')
		'equip-feet': return tr('Feet')
		'equip-ring': return tr('Ring')
		'equip-necklace': return tr('Necklace')
		'equip-charm': return tr('Charm')
	return ''


## Em gramas, como no items.xml.
func weightOf(id: int) -> int:
	var info := infoOf(id)
	return info.weight if info else 0


## Como no units.xml do TMW: '150 g', '1.2 kg'.
func weightText(weight: int) -> String:
	return '%d g' % weight if weight < 1000 else '%s kg' % String.num(weight / 1000.0, 2)


## Já com a tinta (null também se a imagem não está no projeto). Fica guardado
## depois da primeira vez.
func iconOf(id: int) -> Texture2D:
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


static func _loadDb() -> void:
	var root := TmxMap.readXml(TmwData.path(ITEMS_XML))
	if root == null:
		push_error('TmwItems: items.xml não encontrado: %s' % TmwData.path(ITEMS_XML))
		return
	var graphics := TmwData.path('graphics')
	_fields = _loadFields()
	for node in root.children:
		if node.name != 'item':
			continue
		var info := Info.new()
		info.id = node.attrInt('id')
		info.name = node.attr('name')
		info.description = node.attr('description')
		info.stats = _statsOf(node, _fields)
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


static func _loadFields() -> Array[Array]:
	var fields: Array[Array] = []
	var path := TmwData.path(FIELDS_XML)
	var root := TmxMap.readXml(path) if FileAccess.file_exists(path) else null
	if root:
		for group in root.children:
			for node in group.children:
				fields.append([node.attr('name'), node.attr('description'), node.attr('signed', 'true') == 'true'])
	return fields


## O readItemStatsString do ManaVerse: os campos que o item tem, nele mesmo ou
## no <requireStats>/<addStats>.
static func _statsOf(item: TmxMap.XmlNode, fields: Array[Array]) -> Array[PackedStringArray]:
	var nodes: Array = [item]
	nodes.append_array(item.children.filter(func(n: TmxMap.XmlNode) -> bool: return n.name in ['requireStats', 'addStats']))
	var stats: Array[PackedStringArray] = []
	for field in fields:
		for node: TmxMap.XmlNode in nodes:
			var value := node.attr(field[0])
			if value:
				stats.append(PackedStringArray([field[1], _signedText(value, field[2])]))
	return stats
