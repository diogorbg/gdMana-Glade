class_name TmwSkills
extends RefCounted
## As skills do TMW no cliente, lidas do skills.xml (uma vez, na primeira
## consulta), no formato do ManaVerse: <set name="..."> com <skill id name
## icon>. Por enquanto, só o nome e o ícone.

const SKILLS_XML := 'skills.xml'

## Uma skill do skills.xml.
class Info:
	var id := 0
	var name := ''
	## O grupo (o name do <set>).
	var group := ''
	## O caminho do ícone ('' = sem ícone).
	var icon := ''

## id → Info
static var _db: Dictionary[int, Info] = {}
## id → ícone (null = sem ícone)
static var _icons: Dictionary[int, Texture2D] = {}


## A skill [param id] (null se o skills.xml não tem).
static func infoOf(id: int) -> Info:
	if _db.is_empty():
		_loadDb()
	return _db.get(id)


## O nome da skill já traduzido (sem ela no skills.xml, o número).
static func displayNameOf(id: int) -> String:
	var info := infoOf(id)
	return TranslationServer.translate(info.name) if info else '#%d' % id


## O ícone da skill (null sem ícone).
static func iconOf(id: int) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var info := infoOf(id)
	var icon: Texture2D = null
	if info and info.icon:
		icon = TmwData.texture(info.icon)
		if not icon:
			push_warning('TmwSkills: ícone da skill %d não encontrado: %s' % [id, info.icon])
	_icons[id] = icon
	return icon


## A imagem do alvo "skill:<id>" de uma página: o ícone da skill (null com
## outro alvo).
static func pageImage(target: String) -> Texture2D:
	if not target.begins_with(DialogChannel.SKILL_IMAGE): return null
	return iconOf(int(target.trim_prefix(DialogChannel.SKILL_IMAGE)))


static func _loadDb() -> void:
	var root := TmxMap.readXml(TmwData.path(SKILLS_XML))
	if root == null:
		push_error('TmwSkills: skills.xml não encontrado: %s' % TmwData.path(SKILLS_XML))
		return
	for group in root.children:
		if group.name != 'set':
			continue
		for node in group.children:
			if node.name != 'skill':
				continue
			var info := Info.new()
			info.id = node.attrInt('id')
			info.name = node.attr('name')
			info.group = group.attr('name')
			# relativo à raiz dos dados, como o image dos itens
			var icon := node.attr('icon')
			if icon:
				info.icon = TmwData.path(icon)
			_db[info.id] = info
