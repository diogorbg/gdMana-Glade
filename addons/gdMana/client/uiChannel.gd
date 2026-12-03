class_name UiChannel extends DialogChannel

## Mostra a conversa numa DialogBox, e as páginas numa PageBox (cliente local,
## sem rede). Só repassa: a paginação, a máquina de escrever e os botões são da
## caixa.
##   player.channel = UiChannel.new($ui/dialogBox, $ui/pageBox)
##
## Sem PageBox, as páginas fecham na hora, sem aparecer.
##
## As caixas são Nodes, então guardá-las aqui não forma ciclo de referências.
## As conexões dos sinais não seguram este canal: quem o segura é o jogador
## (PlayerServer.channel).

var box: DialogBox
var pages: PageBox

func _init(dialogBox: DialogBox, pageBox: PageBox = null) -> void:
	box = dialogBox
	box.advanced.connect(advance)
	box.chose.connect(choose)
	pages = pageBox
	if not pages: return
	pages.closed.connect(answerPage)
	pages.pageRequested.connect(answerPage)

func begin() -> void: box.begin()
func showLines(lines: Array[Dictionary]) -> void: box.addLines(lines)
func showNext() -> void: box.waitNext()
func showClose() -> void: box.waitClose()
func showOptions(options: PackedStringArray) -> void: box.showOptions(options)
func showPage(text: String) -> void:
	if pages: box.waitPage(pages.open.bind(text))
	else: super(text)
func end() -> void:
	if pages and isCancelled: pages.dismiss()
	box.finish(isCancelled)
## O idioma da interface deste cliente.
func askLang() -> void: answerLang(TranslationServer.get_locale())
