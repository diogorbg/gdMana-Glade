class_name NetDialogClient

## Liga a DialogBox do cliente ao NetDialog: os pedidos do servidor vão para
## a caixa, e o avanço e as escolhas do jogador voltam ao servidor. É o
## UiChannel da rede (quem roda o DialogChannel é o servidor).
##   NetDialogClient.link($net, $ui/dialogBox)

static func link(net: NetDialog, box: DialogBox) -> void:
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
