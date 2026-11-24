## Opção de response(), criada por ScriptRes.op() e ScriptRes.opif().
class_name Option extends RefCounted

## Texto mostrado ao jogador (passa por dialogVars).
var text: String
## Falsa: a opção fica escondida, mas conta no índice (como o rif do eAthena).
var active: bool
## Retorno de response(): null (índice), um valor qualquer ou um Callable.
var key: Variant
## Falas mostradas ao escolher, antes da chave (não pausam: o canal pagina).
var lines: Array

@warning_ignore("shadowed_variable")
func _init(text: String, active := true, key: Variant = null, lines: Array = []) -> void:
	self.text = text
	self.active = active
	self.key = key
	self.lines = lines
