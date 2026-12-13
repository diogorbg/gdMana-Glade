class_name ContentScale extends RefCounted

## Aumenta ou diminui o conteúdo de uma parte da interface: as letras, os
## ícones das listas e as medidas mínimas. As bordas e os espaços, que são do
## tema, ficam como estão. Os valores da cena são os do tamanho 1.
##   ContentScale.apply(window, 1.5)
##
## O nó criado depois por código já nasce no tamanho certo se usa a letra padrão;
## com letra ou medida própria, passe-o pelo [method applyNode].

## O meta com os valores do nó no tamanho 1.
const BASE := &'contentScaleBase'
const FONT_SIZES: Array[StringName] = [&'font_size', &'normal_font_size', &'bold_font_size',
	&'italics_font_size', &'bold_italics_font_size', &'mono_font_size']

## Põe a [param root] e tudo dentro dela no tamanho [param factor], sempre em
## relação ao da cena (repetir não acumula).
static func apply(root: Control, factor: float) -> void:
	var base := _baseOf(root)
	if not base.has('default'): base.default = root.get_theme_default_font_size()
	# um tema novo, e não o mesmo mudado: ele chega aos nós na hora
	var theme: Theme = root.theme.duplicate() if root.theme else Theme.new()
	theme.default_font_size = fontSize(base.default, factor)
	root.theme = theme
	applyNode(root, factor)

## Só as medidas próprias do [param node] e dos de dentro, sem a letra padrão.
static func applyNode(node: Control, factor: float) -> void:
	var base := _baseOf(node)
	for key: StringName in base.fonts:
		node.add_theme_font_size_override(key, fontSize(base.fonts[key], factor))
	node.custom_minimum_size = (base.minimum * factor).round()
	if node is ItemList: node.fixed_icon_size = Vector2i((base.icon * factor).round())
	if node is Label and not node.text:
		# na Godot 4.7.2, o Label vazio guarda a altura da letra anterior
		node.text = ' '
		node.get_minimum_size()
		node.text = ''
	for child in node.get_children():
		if child is Control: applyNode(child, factor)

static func fontSize(base: int, factor: float) -> int:
	return maxi(1, roundi(base * factor))

static func _baseOf(node: Control) -> Dictionary:
	if node.has_meta(BASE): return node.get_meta(BASE)
	var fonts := {}
	for key in FONT_SIZES:
		if node.has_theme_font_size_override(key): fonts[key] = node.get_theme_font_size(key)
	var base := {fonts = fonts, minimum = node.custom_minimum_size}
	if node is ItemList: base.icon = Vector2(node.fixed_icon_size)
	node.set_meta(BASE, base)
	return base
