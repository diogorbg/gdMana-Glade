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

@warning_ignore("shadowed_variable")
func _init(texto: String, ativa := true, chave: Variant = null, falas: Array = []) -> void:
	self.texto = texto
	self.ativa = ativa
	self.chave = chave
	self.falas = falas
