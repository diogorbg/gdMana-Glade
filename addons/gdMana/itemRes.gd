@tool
extends Resource
class_name ItemRes

# Os itens vêm de uma tabela (.tsv) importada como ItemTableRes: cada coluna é
# uma propriedade exportada daqui, pelo nome. Campo novo aqui = coluna nova lá.

enum Type { ETC, USABLE, HEALING, WEAPON, ARMOR, AMMO, CURRENCY }

## Id do item (o valor no enum do jogo).
@export var id: int
## Nome no enum do jogo (Item.croconut).
@export var key: String
@export var name: String
@export_multiline var desc: String
@export var type: Type
@export var weight: int
@export var price: int
## Onde se equipa ('' = não se equipa).
@export var slot: String
@export var atk: int
@export var def: int
## Nome do ScriptNode cujo script roda ao usar o item (o _onUse dele), como o
## doevent "Croconut::OnUse" do item_db. '' = o item não se usa.
@export var useScript: String
## Dados do cliente, só o caminho: o servidor não carrega imagem nem sprite.
@export var icon: String
@export var visual: String

func printKeys() -> String:
	return "'%s': '%s'" % [name, desc]

func _to_string() -> String:
	return "{name: '%s': desc: '%s'}" % [tr(name), tr(desc)]

# só no editor: mostra no Inspector as traduções de name/desc (somente leitura, não são salvas)
func _get_property_list() -> Array[Dictionary]:
	if not Engine.is_editor_hint():
		return []
	var _list: Array[Dictionary] = [{name = "Traduções", type = TYPE_NIL, usage = PROPERTY_USAGE_GROUP, hint_string = "tr_"}]
	for _t in _translations():
		var _u := PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY
		_list.append({name = "tr_%s_name" % _t.locale, type = TYPE_STRING, usage = _u})
		_list.append({name = "tr_%s_desc" % _t.locale, type = TYPE_STRING, hint = PROPERTY_HINT_MULTILINE_TEXT, usage = _u})
	return _list

func _get(prop: StringName) -> Variant:
	if not Engine.is_editor_hint() or not prop.begins_with("tr_"):
		return null
	for _t in _translations():
		var _orig: String
		if prop == "tr_%s_name" % _t.locale: _orig = name
		elif prop == "tr_%s_desc" % _t.locale: _orig = desc
		else: continue
		var _msg := String(_t.get_message(_orig))
		return _msg if not _msg.is_empty() else "(sem tradução)"
	return null

# lê direto os .po do projeto (funciona mesmo com a prévia de tradução desligada)
func _translations() -> Array[Translation]:
	var _list: Array[Translation] = []
	for _p in ProjectSettings.get_setting("internationalization/locale/translations", []):
		var _t := load(_p) as Translation
		if _t: _list.append(_t)
	return _list
