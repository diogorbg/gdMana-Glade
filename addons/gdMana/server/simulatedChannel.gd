class_name SimulatedChannel extends DialogChannel

## Jogador simulado: responde sozinho a partir de uma lista de escolhas e
## registra o caminho da conversa (falas, next/close, opções mostradas, opção
## escolhida, quests alteradas). Use via PlayerServer.simulate().
##
## Cada escolha é o índice entre as opções **mostradas** (o que o jogador
## clicaria). Se as escolhas acabarem ou o índice não existir, a simulação
## falha e a conversa é cancelada. Sobrar escolha no fim também é falha:
## o caminho do NPC mudou.
##
## Numa página (page()), um texto na vez dele é o link que o jogador segue
## ('page:capitulo2'). Sem texto, ele fecha a página.

## Pedido para cancelar a conversa (PlayerServer.simulate liga ao cancelTalk).
signal failed

## Segundos antes de cada resposta. 0 = no frame seguinte.
var delay := 0.0
## Imprime o caminho enquanto roda.
var verbose := true
## Idioma que o jogador simulado informa no requestLang() ('' = o do
## processo, TranslationServer.get_locale()).
var clientLang := ''

## Caminho percorrido, em texto puro (bom para comparar com a saída esperada).
var transcript := PackedStringArray()
## Motivo da falha ('' = deu certo).
var error := ''
var ok: bool:
	get: return error == ''

var _choices: Array
var _next := 0

func _init(choices: Array = []) -> void:
	_choices = choices.duplicate()

## Linha de log fora da conversa (título, quests). `color` só vale no console.
func note(text: String, color := 'a3a3f5') -> void:
	transcript.append(text)
	if verbose: print_rich('[color=#%s]%s[/color]' % [color, text])

## Ligado ao PlayerServer.questChanged.
func noteQuest(questName: String, before: Variant, after: Variant) -> void:
	note('[quest] %s: %s → %s' % [questName, '—' if before == null else str(before), '—' if after == null else str(after)], 'a1ffe0')

## Ligado ao PlayerServer.itemChanged.
func noteItem(item: int, before: int, after: int) -> void:
	note('[item] %s: %d → %d' % [Registry.itemName(item), before, after], 'a1ffe0')

## Ligado ao PlayerServer.skillChanged.
func noteSkill(skill: int, before: int, after: int) -> void:
	note('[skill] %s: %d → %d' % [Registry.skillName(skill), before, after], 'a1ffe0')

## Ligado ao PlayerServer.equipChanged.
func noteEquip(item: int, pos: int, equipped: bool) -> void:
	var locs := PackedStringArray()
	for bit: int in ItemRes.Loc.values():
		if pos & bit: locs.append(ItemRes.Loc.find_key(bit))
	note('[%s] %s: %s' % ['equip' if equipped else 'unequip', Registry.itemName(item), ', '.join(locs)], 'a1ffe0')

## Ligado ao PlayerServer.warped.
func noteWarp(map: Map, cell: Vector2i) -> void:
	note('[warp] %s (%d, %d)' % [map.name, cell.x, cell.y], 'a1ffe0')

## Chamado por PlayerServer.simulate() ao fim da conversa.
func finish(started: bool) -> void:
	if not started: _recordError('a conversa não começou')
	elif ok and _next < _choices.size():
		_recordError('sobraram %d escolha(s): %s' % [_choices.size() - _next, _choices.slice(_next)])

# --- DialogChannel --------------------------------------------------------

func showLines(lines: Array[Dictionary]) -> void:
	for l in lines:
		var text := plainText(l.text)
		if l.get('style', Style.SPEECH) == Style.NARRATION:
			note('[narração] ' + text, 'b8b8b8')
		else:
			note('%s: %s' % [l.name, text] if l.name else text, 'ffeda1')

func showNext() -> void:
	note('[next]', '66e5ff')
	_respond(advance)

func showClose() -> void:
	note('[close]', '66e5ff')
	_respond(advance)

func showOptions(options: PackedStringArray) -> void:
	for i in options.size():
		note('  %d) %s' % [i, plainText(options[i])], 'cccccc')
	if _next >= _choices.size():
		_fail('as escolhas acabaram (%d usada(s))' % _next)
		return
	var choice = _choices[_next]
	_next += 1
	if choice is not int or choice < 0 or choice >= options.size():
		_fail('escolha %s inválida entre %d opção(ões)' % [choice, options.size()])
		return
	note('→ %d) %s' % [choice, plainText(options[choice])], 'ffffff')
	_respond(choose.bind(choice))

## O texto vai em Markdown, como o NPC mandou, numa linha só do transcript.
func showPage(text: String) -> void:
	note('[page] ' + text, 'ffeda1')
	var link := ''
	if _next < _choices.size() and _choices[_next] is String:
		link = _choices[_next]
		_next += 1
		if not hasPageLink(link):
			_fail("a página não tem o link '%s'" % link)
			return
	note('→ ' + (link if link else '[fechar]'), 'ffffff')
	_respond(answerPage.bind(link))

func askLang() -> void:
	var lang := clientLang if clientLang else TranslationServer.get_locale()
	note('[lang] %s' % lang, '66e5ff')
	_respond(answerLang.bind(lang))

func end() -> void:
	note('[cancelado]' if isCancelled else '[fim]', '66e5ff')

func scriptError(message: String) -> void:
	_recordError('erro no script: ' + message)

# --- interno --------------------------------------------------------------

func _respond(answer: Callable) -> void:
	if delay > 0:
		(Engine.get_main_loop() as SceneTree).create_timer(delay).timeout.connect(answer)
	else:
		answer.call_deferred()

func _recordError(reason: String) -> void:
	if error: return
	error = reason
	note('[erro] ' + reason, 'ff6b6b')

## Adiado: o cancelamento só funciona com o NPC já parado no await.
func _fail(reason: String) -> void:
	_recordError(reason)
	failed.emit.call_deferred()
