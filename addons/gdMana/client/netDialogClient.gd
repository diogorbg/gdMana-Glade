class_name NetDialogClient

## Liga a DialogBox e a PageBox do cliente ao NetDialog: os pedidos do servidor
## vão para elas, e as respostas do jogador voltam ao servidor. É o UiChannel da
## rede (quem roda o DialogChannel é o servidor).
##   NetDialogClient.link($net, $ui/dialogBox, $ui/pageBox)

static func link(net: NetDialog, box: DialogBox, pages: PageBox = null) -> void:
	net.began.connect(box.begin)
	net.linesReceived.connect(box.addLines)
	net.nextRequested.connect(box.waitNext)
	net.closeRequested.connect(box.waitClose)
	net.optionsReceived.connect(box.showOptions)
	net.ended.connect(box.finish)
	# o idioma da interface deste cliente
	net.langRequested.connect(func() -> void: net.answerLang(TranslationServer.get_locale()))
	box.advanced.connect(net.advance)
	box.chose.connect(net.choose)
	if not pages:
		net.pageReceived.connect(net.answerPage.unbind(1)) # fecha sem mostrar
		return
	net.pageReceived.connect(func(text: String) -> void: box.waitPage(pages.open.bind(text)))
	net.ended.connect(func(cancelled: bool) -> void: if cancelled: pages.dismiss())
	pages.closed.connect(net.answerPage)
	pages.pageRequested.connect(net.answerPage)
