@abstract class_name DialogChannel extends RefCounted

## Ligação entre o NPC (que roda no servidor) e quem mostra a conversa:
## console, simulador, UI ou rede.
##
## O NPC (via ScriptRes) chama requestNext(), requestClose(), requestChoice(),
## requestPage() e requestLang() com await. A implementação mostra o que foi
## pedido e, quando o jogador responder, chama advance(), choose(index),
## answerPage(), answerLang() ou cancel(). Ela pode
## responder na hora (dentro do show...) ou depois (frame seguinte,
## clique, RPC): os dois jeitos funcionam.

signal advanced
signal chose(index: int)
signal cancelled

## Uso interno: é por ele que o NPC espera.
signal _answered

enum Wait { NONE, ADVANCE, CHOICE, LANG, PAGE }

## Como uma fala é apresentada. SPEECH = alguém falando (janela de diálogo);
## NARRATION = narrador, sem falante (no Evol aparecia como legenda).
enum Style { SPEECH, NARRATION }

## Quebra de página no texto de uma fala: o ScriptRes corta a fala ali, e
## cada pedaço vira uma fala do mesmo falante. Para a fala (ou a tradução
## dela) que não cabe na caixa: "Primeira parte.[page]Segunda parte."
## Não use dentro de uma tag aberta ("[i]a[page]b[/i]"): cada pedaço é uma
## fala, e a tag ficaria sem par. ([br] é a quebra de linha do BBCode.)
const PAGE_BREAK := '[page]'

## Começo do alvo de um link para outra página do servidor, no Markdown do
## requestPage(): "[Capítulo 2](page:capitulo2)".
const PAGE_LINK := 'page:'
## Começo do alvo de um link que responde ao script: "[Aceito](op:aceito)".
const OPTION_LINK := 'op:'
## Começo do alvo da imagem de um item, seguido do id: "![](item:501)".
const ITEM_IMAGE := 'item:'
## Começo do alvo do ícone de uma skill, seguido do id: "![](skill:401)".
const SKILL_IMAGE := 'skill:'

var isCancelled := false
var _waiting := Wait.NONE
var _optionCount := 0
var _choice := -1
var _lang := ''
var _page := ''
var _pageLink := ''

## Tags BBCode da Godot tiradas por plainText() (as outras, como "[next]", ficam).
static var _bbcodeTag := RegEx.create_from_string('\\[/?(?:b|i|u|s|code|p|center|left|right|fill|indent|url|hint|font|font_size|outline_size|outline_color|color|bgcolor|fgcolor|wave|tornado|shake|fade|rainbow|pulse|lang|char)(?:[= ][^\\]]*)?\\]')

## Texto sem as tags BBCode, para logs e comparações (o texto das falas é
## BBCode, no lugar do mesc do eAthena): "[color=red]Erro[/color]" → "Erro".
## [lb] e [rb] viram colchetes.
static func plainText(bbcode: String) -> String:
	return _bbcodeTag.sub(bbcode, '', true).replace('[lb]', '[').replace('[rb]', ']')

## Texto puro → BBCode que mostra o texto como está: "[" vira "[lb]" (o "]"
## sozinho não abre tag), então "[b]" ou "[page]" aparecem escritos e não
## viram tag. O plainText() desfaz.
static func escapeBBCode(text: String) -> String:
	return text.replace('[', '[lb]')

static var _markdownMark := RegEx.create_from_string('[!-/:-@\\[-`{-~]')

## Texto puro → Markdown que mostra o texto como está, numa linha só: toda a
## pontuação ganha uma "\" antes.
static func escapeMarkdown(text: String) -> String:
	return _markdownMark.sub(text.replace('\n', ' '), '\\$0', true)

# --- para a implementação sobrescrever -----------------------------------

## Começo de uma conversa.
func begin() -> void: pass
## Falas no formato [{'name': String, 'text': String, 'style': Style}].
## 'name' vazio = sem falante. 'style' é opcional (padrão SPEECH): use
## l.get('style', Style.SPEECH).
func showLines(_lines: Array[Dictionary]) -> void: pass
## Botão "próximo". Responda com advance().
func showNext() -> void: pass
## Botão "fechar". Responda com advance().
func showClose() -> void: pass
## Opções ativas. Responda com choose(index), índice nesta lista.
func showOptions(_options: PackedStringArray) -> void: pass
## Uma página em Markdown (ver PageBox), depois da última fala. Responda com
## answerPage(). Com uma página já na tela, é a resposta ao link que o jogador
## seguiu: troque o texto. Depois de um link OPTION_LINK pode não vir outra: a
## página sai com a próxima fala, pedido ou fim. O padrão responde na hora, para um canal sem páginas não travar.
func showPage(_text: String) -> void: answerPage()
## Fim da conversa (normal ou cancelada).
func end() -> void: pass
## O script do NPC parou por um erro (ex.: menu sem opção ativa). Logo depois
## a conversa é cancelada (end() com isCancelled). A mensagem é para log e
## testes, não para o jogador.
func scriptError(_message: String) -> void: pass
## Pedido do idioma do cliente (o requestlang do Evol). Responda com
## answerLang(locale), ex.: answerLang(TranslationServer.get_locale()).
## O padrão responde '' (não sabe), para um canal sem cliente não travar.
func askLang() -> void: answerLang('')

# --- respostas do jogador (a implementação chama) ------------------------

func advance() -> void:
	if _waiting != Wait.ADVANCE: return # fora de hora: ignora
	_waiting = Wait.NONE
	advanced.emit()
	_answered.emit()

func choose(index: int) -> void:
	if _waiting != Wait.CHOICE: return
	if index < 0 or index >= _optionCount:
		ManaLog.warning('DialogChannel: escolha %d fora das %d opções.' % [index, _optionCount])
		return
	_waiting = Wait.NONE
	_choice = index
	chose.emit(index)
	_answered.emit()

## Idioma do cliente (locale da Godot, ex.: 'pt_BR'; '' = não sabe).
func answerLang(locale: String) -> void:
	if _waiting != Wait.LANG: return
	_waiting = Wait.NONE
	_lang = locale
	_answered.emit()

## O jogador fechou a página ('') ou seguiu o link `target` ("page:..." ou
## "op:..."), que precisa estar na página mostrada.
func answerPage(target := '') -> void:
	if _waiting != Wait.PAGE: return
	if target and not hasPageLink(target):
		ManaLog.warning("DialogChannel: o link '%s' não está na página." % target)
		return
	_waiting = Wait.NONE
	_pageLink = target
	_answered.emit()

## A página mostrada tem um link para `target` ("page:..." ou "op:...").
func hasPageLink(target: String) -> bool:
	return isPageLink(target) and _page.contains('](%s)' % target)

static var _pageLinkPattern := RegEx.create_from_string('^(%s|%s)[^()\\s]+$' % [PAGE_LINK, OPTION_LINK])

## `target` é um link que o servidor responde ("page:..." ou "op:...").
static func isPageLink(target: String) -> bool: return _pageLinkPattern.search(target) != null

## Marca a conversa como cancelada e solta os pedidos pendentes deste canal.
## Quem impede o resto do script do NPC de rodar é o PlayerServer, que
## descarta a cópia do NPC antes de chamar isto (ver cancelTalk).
func cancel() -> void:
	if isCancelled: return
	isCancelled = true
	_waiting = Wait.NONE
	cancelled.emit()
	_answered.emit()

# --- para o ScriptRes -----------------------------------------------------

func reset() -> void:
	isCancelled = false
	_waiting = Wait.NONE

func requestNext() -> void:
	if isCancelled: return
	_waiting = Wait.ADVANCE
	showNext()
	await _awaitAnswer()

func requestClose() -> void:
	if isCancelled: return
	_waiting = Wait.ADVANCE
	showClose()
	await _awaitAnswer()

## Devolve o índice escolhido entre as opções recebidas (-1 se cancelou).
func requestChoice(options: PackedStringArray) -> int:
	if isCancelled: return -1
	_optionCount = options.size()
	_choice = -1
	_waiting = Wait.CHOICE
	showOptions(options)
	await _awaitAnswer()
	return _choice

## Devolve o link que o jogador seguiu ("page:..." ou "op:...") ou '' se fechou (ou cancelou).
func requestPage(text: String) -> String:
	if isCancelled: return ''
	_page = text
	_pageLink = ''
	_waiting = Wait.PAGE
	showPage(text)
	await _awaitAnswer()
	_page = ''
	return _pageLink

## Devolve o idioma que o cliente informou ('' se não sabe ou cancelou).
func requestLang() -> String:
	if isCancelled: return ''
	_lang = ''
	_waiting = Wait.LANG
	askLang()
	await _awaitAnswer()
	return _lang

func _awaitAnswer() -> void:
	if _waiting != Wait.NONE: # se a implementação já respondeu, não espera
		await _answered
