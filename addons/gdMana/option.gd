## Opção de menu() e select(), criada por ScriptRes.op() e ScriptRes.opif().
class_name Option extends RefCounted

## Texto mostrado ao jogador (passa por dialogVars).
var text: String
## Falsa: a opção fica escondida, mas conta no índice (como o rif do eAthena).
var active: bool
## Falas mostradas ao escolher (não pausam: o canal pagina).
var lines: Array
## Função chamada (com await) ao escolher; o retorno é ignorado.
var action: Callable

@warning_ignore("shadowed_variable")
func _init(text: String, active := true, lines: Array = [], action := Callable()) -> void:
	self.text = text
	self.active = active
	self.lines = lines
	self.action = action

## Só texto: serve no select() (sem falas nem função).
func isPlain() -> bool:
	return lines.is_empty() and not action.is_valid()
