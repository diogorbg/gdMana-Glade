class_name GladeCategoryTabs
extends TabBar
## As abas que filtram uma lista de itens pela categoria ([method
## GladeContent.items.categoryOf]): a primeira, com a palavra, é a de todos; as outras têm
## um ícone, com o nome na dica. Quem mostra a lista usa o [method shows] e a
## refaz no tab_changed.

## A categoria de cada aba, depois da primeira.
const CATEGORIES: Array[GladeItems.Category] = [GladeItems.Category.USABLE, GladeItems.Category.EQUIPMENT,
		GladeItems.Category.GENERIC, GladeItems.Category.QUEST, GladeItems.Category.COIN]
## A largura dos ícones no tamanho 1.
const ICON_WIDTH := 24


func _ready() -> void:
	# na cena, o nome fica no título, que é o que entra no .pot
	for i in tab_count:
		if get_tab_icon(i):
			set_tab_tooltip(i, get_tab_title(i))
			set_tab_title(i, '')
	setContentScale(1.0)


## O tamanho dos ícones (o das letras é do ContentScale da janela).
func setContentScale(factor: float) -> void:
	add_theme_constant_override('icon_max_width', roundi(ICON_WIDTH * factor))


## Se a aba escolhida mostra o item [param id].
func shows(id: int) -> bool:
	return current_tab <= 0 or GladeContent.items.categoryOf(id) == CATEGORIES[current_tab - 1]


## Desliga as abas das categorias que nenhum dos [param ids] tem. Se a escolhida
## for uma delas, volta para a de todos. A dos itens de quest some: as lojas não
## os compram.
func disableEmpty(ids: Array[int]) -> void:
	var present := ids.map(GladeContent.items.categoryOf)
	for i in CATEGORIES.size():
		var empty := CATEGORIES[i] not in present
		if empty and current_tab == i + 1:
			current_tab = 0
		set_tab_disabled(i + 1, empty)
		if CATEGORIES[i] == GladeItems.Category.QUEST:
			set_tab_hidden(i + 1, empty)
