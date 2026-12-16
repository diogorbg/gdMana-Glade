@abstract
class_name GladeBeing
extends RefCounted
## Um ser do mapa como a lógica do cliente o vê (o [GladeNpc], o [GladeMob], o
## [GladeFloorItem] e o [GladeOtherPlayer]): quem ele é para o servidor, o nome e
## a seleção. Quem o desenha é outro nó, que segue o [signal lookChanged] (no
## formato TMW, o TmwBeing). Ver docs/cliente-tmwBr.md, "Genérico e TMW".

## Mudou o nome, o destaque, a seleção ou o mouse em cima.
signal lookChanged

const MARK_COLOR := Color(1, 1, 1, 0.8)

## Nome mostrado (o que vem depois de # no nome do eAthena é escondido).
var displayName := '':
	set(value):
		displayName = value.get_slice('#', 0)
		lookChanged.emit()
## Destaque igual ao do mouse em cima, ligado pelo controle: ex.: o NPC com quem
## a ação interact vai falar.
var highlighted := false:
	set(value):
		highlighted = value
		lookChanged.emit()
## Selecionado pelo jogador: aparece com o nome e a marca, na cor
## [member markColor].
var selected := false:
	set(value):
		selected = value
		lookChanged.emit()
var markColor := MARK_COLOR:
	set(value):
		markColor = value
		lookChanged.emit()
## O mouse está em cima (quem desenha diz).
var hovered := false:
	set(value):
		hovered = value
		lookChanged.emit()
