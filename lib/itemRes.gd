@tool
extends Resource
class_name ItemRes

@export var name: String
@export_multiline var desc: String
## Nome do ScriptNode cujo script roda ao usar o item (o _onUse dele), como o
## doevent "Croconut::OnUse" do item_db. '' = o item não se usa.
@export var scriptUso: String

func printKeys() -> String:
	return "'%s': '%s'" % [name, desc]

func _to_string() -> String:
	return "{name: '%s': desc: '%s'}" % [tr(name), tr(desc)]

# só no editor: mostra no Inspector as traduções de name/desc (somente leitura, não são salvas)
func _get_property_list() -> Array[Dictionary]:
	if not Engine.is_editor_hint():
		return []
	var _lista: Array[Dictionary] = [{name = "Traduções", type = TYPE_NIL, usage = PROPERTY_USAGE_GROUP, hint_string = "tr_"}]
	for _t in _traducoes():
		var _u := PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY
		_lista.append({name = "tr_%s_name" % _t.locale, type = TYPE_STRING, usage = _u})
		_lista.append({name = "tr_%s_desc" % _t.locale, type = TYPE_STRING, hint = PROPERTY_HINT_MULTILINE_TEXT, usage = _u})
	return _lista

func _get(_prop: StringName) -> Variant:
	if not Engine.is_editor_hint() or not _prop.begins_with("tr_"):
		return null
	for _t in _traducoes():
		var _orig: String
		if _prop == "tr_%s_name" % _t.locale: _orig = name
		elif _prop == "tr_%s_desc" % _t.locale: _orig = desc
		else: continue
		var _msg := String(_t.get_message(_orig))
		return _msg if not _msg.is_empty() else "(sem tradução)"
	return null

# lê direto os .po do projeto (funciona mesmo com a prévia de tradução desligada)
func _traducoes() -> Array[Translation]:
	var _lista: Array[Translation] = []
	for _p in ProjectSettings.get_setting("internationalization/locale/translations", []):
		var _t := load(_p) as Translation
		if _t: _lista.append(_t)
	return _lista
