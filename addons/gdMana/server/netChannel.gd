class_name NetChannel extends DialogChannel

## Mostra a conversa num cliente pela rede: manda os pedidos pelo NetDialog
## ao peer do jogador, e as respostas dele chegam pelo NetDialog.
##   player.channel = NetChannel.new(net, peerId)
##
## O NetDialog é um Node, então guardá-lo aqui não forma ciclo de referências.
## Quem segura este canal é o jogador (PlayerServer.channel) e o NetDialog
## (até o unregister, na saída do jogador).

var net: NetDialog
var peer: int

@warning_ignore("shadowed_variable")
func _init(net: NetDialog, peer: int) -> void:
	self.net = net
	self.peer = peer
	net.register(peer, self)

func begin() -> void: net.sendBegin(peer)
func showLines(lines: Array[Dictionary]) -> void: net.sendLines(peer, lines)
func showNext() -> void: net.sendNext(peer)
func showClose() -> void: net.sendClose(peer)
func showOptions(options: PackedStringArray) -> void: net.sendOptions(peer, options)
func showPage(text: String) -> void: net.sendPage(peer, text)
func end() -> void: net.sendEnd(peer, isCancelled)
func askLang() -> void: net.sendAskLang(peer)
