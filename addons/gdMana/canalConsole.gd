class_name CanalConsole extends CanalDialogo

## Mostra a conversa no console (print_rich) e responde sozinho no próximo
## ciclo (call_deferred), como um jogador que sempre clica em "próximo" e
## escolhe a opção `escolhaPadrao`. Responder adiado (e não na hora) faz o
## NPC pausar de verdade, então um await esquecido aparece na saída.

var escolhaPadrao := 0
var _ultimoNome := ''

func debugCmd(s: Variant) -> void: print_rich('[color=#66e5ff]%s[/color]' % s)
func debugText(s: Variant) -> void: print_rich('[color=#ffeda1]%s[/color]' % s)

func abrir() -> void:
	_ultimoNome = ''

func mostrarFalas(falas: Array[Dictionary]) -> void:
	for f in falas:
		if f.get('estilo', Estilo.FALA) == Estilo.NARRACAO:
			_ultimoNome = ''
			print_rich('[i][color=#b8b8b8]%s[/color][/i]' % f.texto)
			continue
		if f.nome and f.nome != _ultimoNome:
			_ultimoNome = f.nome
			debugText('### %s ###' % f.nome)
		debugText(f.texto)

func mostrarNext() -> void:
	debugCmd('[next]\n')
	_ultimoNome = ''
	avancar.call_deferred()

func mostrarClose() -> void:
	debugCmd('[close]\n')
	_ultimoNome = ''
	avancar.call_deferred()

func mostrarOpcoes(opcoes: PackedStringArray) -> void:
	var escolha := clampi(escolhaPadrao, 0, opcoes.size() - 1)
	for i in opcoes.size():
		prints('>' if i == escolha else '-', opcoes[i])
	_ultimoNome = ''
	escolher.call_deferred(escolha)

func fechar() -> void:
	if cancelou: debugCmd('[cancelado]\n')
