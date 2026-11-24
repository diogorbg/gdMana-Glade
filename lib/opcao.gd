## Opção de response(), criada por ScriptRes.op() e ScriptRes.opif().
class_name Opcao extends RefCounted

## Texto mostrado ao jogador (passa por dialogVars).
var texto: String
## Falsa: a opção fica escondida, mas conta no índice (como o rif do eAthena).
var ativa: bool
## Retorno de response(): null (índice), um valor qualquer ou um Callable.
var chave: Variant
## Falas mostradas ao escolher, antes da chave (não pausam: o canal pagina).
var falas: Array

func _init(_texto: String, _ativa := true, _chave: Variant = null, _falas: Array = []) -> void:
	texto = _texto
	ativa = _ativa
	chave = _chave
	falas = _falas
