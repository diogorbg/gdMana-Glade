extends Resource
class_name ItemRes

@export var name: String
@export_multiline var desc: String

func printKeys() -> String:
	return "'%s': '%s'" % [name, desc]

func _to_string() -> String:
	return "{name: '%s': desc: '%s'}" % [tr(name), tr(desc)]
