class_name UiChannel extends DialogChannel

## Mostra a conversa numa DialogBox (cliente local, sem rede). Só repassa:
## a paginação, a máquina de escrever e os botões são da caixa.
##   player.channel = UiChannel.new($ui/dialogBox)
##
## A caixa é um Node, então guardá-la aqui não forma ciclo de referências.
## As conexões dos sinais não seguram este canal: quem o segura é o jogador
## (PlayerServer.channel).

var box: DialogBox

func _init(dialogBox: DialogBox) -> void:
	box = dialogBox
	box.advanced.connect(advance)
	box.chose.connect(choose)

func begin() -> void: box.begin()
func showLines(lines: Array[Dictionary]) -> void: box.addLines(lines)
func showNext() -> void: box.waitNext()
func showClose() -> void: box.waitClose()
func showOptions(options: PackedStringArray) -> void: box.showOptions(options)
func end() -> void: box.finish(isCancelled)
## O idioma da interface deste cliente.
func askLang() -> void: answerLang(TranslationServer.get_locale())
