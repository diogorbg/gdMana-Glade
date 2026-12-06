@abstract class_name TmwHairColors
extends RefCounted
## As cores do cabelo do TMW, lidas do hair.xml (uma vez, na primeira
## consulta): a tinta e o nome de cada id. É o ColorDB do ManaVerse. O id é o
## PlayerSession.Look.HAIR_COLOR que o servidor manda.

const HAIR_XML := 'hair.xml'

## id → [tinta, nome]
static var _colors: Dictionary[int, Array] = {}
static var _loaded := false


## A tinta da cor [param id], no formato do [member TmwSprite.dye] ('' se o
## hair.xml não tem).
static func dyeOf(id: int) -> String:
	_load()
	return _colors[id][0] if id in _colors else ''


## O nome da cor [param id] ('' se o hair.xml não tem).
static func nameOf(id: int) -> String:
	_load()
	return _colors[id][1] if id in _colors else ''


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var root := TmxMap.readXml(TmwData.path(HAIR_XML))
	if root == null:
		push_error('TmwHairColors: hair.xml não encontrado: %s' % TmwData.path(HAIR_XML))
		return
	for node in root.children:
		if node.name == 'color':
			_colors[node.attrInt('id')] = [node.attr('value'), node.attr('name')]
