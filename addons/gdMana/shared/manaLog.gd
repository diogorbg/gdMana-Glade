class_name ManaLog extends RefCounted
## Os erros e avisos do gdMana: saem pelo push_error/push_warning ou, com um
## handler, só para ele (docs/gdmana.md, "Erros").

## Recebe (msg, isWarning) no lugar do push_*. Callable() = o push_*.
##   ManaLog.handler = func(msg, _isWarning): erros.append(msg)
static var handler := Callable()

static func error(msg: String) -> void:
	if handler.is_valid(): handler.call(msg, false)
	else: push_error(msg)

static func warning(msg: String) -> void:
	if handler.is_valid(): handler.call(msg, true)
	else: push_warning(msg)
