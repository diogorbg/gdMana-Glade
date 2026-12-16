class_name GladeControl
extends Node
## O que o jogador manda fazer, na parte que não depende do mapa nem do
## desenho: por enquanto, o ser selecionado e o automático. O resto (o clique,
## a mira, ir até o alvo) ainda é do TmwControl, que estende esta. Ver
## docs/cliente-tmwBr.md, "O controle".

## Mudou o [member selected] ou o [member auto].
signal selectionChanged

## O automático (o comando "preso" pelo Shift): sem alvo, vai sozinho ao próximo
## e, quando não há nenhum, espera aparecer. O ATTACK também pega os itens do
## chão; o TAKE, só eles.
enum Auto { NONE, ATTACK, TAKE }

const SELECT_COLOR := GladeBeing.MARK_COLOR
const ATTACK_COLOR := Color(1, 0.3, 0.2, 0.9)

## O ser selecionado (Shift + clique, ou o alvo do ataque).
var selected: GladeBeing
var auto := Auto.NONE
## O centro da zona do automático, nas coordenadas do mapa: fixo, para o
## jogador não ir vagando.
var autoCenter := Vector2.ZERO


## Marca o [param being] na [param color] (null = tira a seleção).
func select(being: GladeBeing, color := SELECT_COLOR) -> void:
	if selected:
		selected.selected = false
	selected = being
	if being:
		being.markColor = color
		being.selected = true
	selectionChanged.emit()


## Liga o automático [param mode] em volta do [param center] (coordenadas do mapa).
func startAuto(mode: Auto, center: Vector2) -> void:
	auto = mode
	autoCenter = center
	selectionChanged.emit()


func stopAuto() -> void:
	if auto != Auto.NONE:
		auto = Auto.NONE
		selectionChanged.emit()
