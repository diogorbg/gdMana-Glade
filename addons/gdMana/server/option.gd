## Opção de menu() e select(), criada por ScriptRes.op() e ScriptRes.opIf().
class_name Option extends RefCounted

## Texto mostrado ao jogador (passa por dialogVars).
var text: String
## Falsa: a opção fica escondida, mas conta no índice (como o rif do eAthena).
var active: bool
## Falas mostradas ao escolher (não pausam: o canal pagina).
var lines: Array
## Função chamada (com await) ao escolher. O retorno só conta numa opção
## exit() do menuLoop(): false faz o menu voltar.
var action: Callable
## Consumível (ScriptRes.opOnce()): some depois de escolhida e conta no `limit`
## do menu()/menuLoop(). Para valer, reuse a mesma Option a cada volta do menu.
var once := false
## Já foi escolhida (só muda nas opções `once`). Fica escondida, como inativa.
var read := false
## Sai do menuLoop() depois das falas e da função, a não ser que a função
## devolva false (marcada com exit()).
var exits := false

@warning_ignore("shadowed_variable")
func _init(text: String, active := true, lines: Array = [], action := Callable()) -> void:
	self.text = text
	self.active = active
	self.lines = lines
	self.action = action

## Marca a opção como saída do menuLoop() e devolve ela mesma, para escrever
## junto da criação: op('Tchau.', falas).exit(), opIf(...).exit(). Se a função
## da opção devolver false, o menuLoop() não sai. Fora do menuLoop(), não muda nada.
func exit() -> Option:
	exits = true
	return self

## Aparece no menu: ativa e, se consumível, ainda não escolhida.
func isVisible() -> bool:
	return active and not read

## Só texto: serve no select() (sem falas nem função).
func isPlain() -> bool:
	return lines.is_empty() and not action.is_valid()
