class_name ConsoleChannel extends DialogChannel

## Mostra a conversa no console (print_rich) e responde sozinho no próximo
## ciclo (call_deferred), como um jogador que sempre clica em "próximo" e
## escolhe a opção `defaultChoice`. Responder adiado (e não na hora) faz o
## NPC pausar de verdade, então um await esquecido aparece na saída.

var defaultChoice := 0
## Idioma que este "cliente" informa no requestLang() ('' = o do processo,
## TranslationServer.get_locale()).
var clientLang := ''
var _lastSpeaker := ''

func debugCmd(s: Variant) -> void: print_rich('[color=#66e5ff]%s[/color]' % s)
func debugText(s: Variant) -> void: print_rich('[color=#ffeda1]%s[/color]' % s)

func begin() -> void:
	_lastSpeaker = ''

func showLines(lines: Array[Dictionary]) -> void:
	for l in lines:
		if l.get('style', Style.SPEECH) == Style.NARRATION:
			_lastSpeaker = ''
			print_rich('[i][color=#b8b8b8]%s[/color][/i]' % l.text)
			continue
		if l.name and l.name != _lastSpeaker:
			_lastSpeaker = l.name
			debugText('### %s ###' % l.name)
		debugText(l.text)

func showNext() -> void:
	debugCmd('[next]\n')
	_lastSpeaker = ''
	advance.call_deferred()

func showClose() -> void:
	debugCmd('[close]\n')
	_lastSpeaker = ''
	advance.call_deferred()

func showOptions(options: PackedStringArray) -> void:
	var choice := clampi(defaultChoice, 0, options.size() - 1)
	for i in options.size():
		prints('>' if i == choice else '-', options[i])
	_lastSpeaker = ''
	choose.call_deferred(choice)

func showPage(text: String) -> void:
	debugCmd('[page]')
	print(text) # Markdown, e não BBCode
	_lastSpeaker = ''
	answerPage.call_deferred()

func askLang() -> void:
	var lang := clientLang if clientLang else TranslationServer.get_locale()
	debugCmd('[lang] %s' % lang)
	answerLang.call_deferred(lang)

func end() -> void:
	if isCancelled: debugCmd('[cancelado]\n')
