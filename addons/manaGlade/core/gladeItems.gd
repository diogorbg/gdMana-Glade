class_name GladeItems
extends RefCounted
## Os itens como o jogador os vê, na parte que não vem do servidor. Esta base só
## conhece o nome do [Registry]: o jogo a estende e a põe no
## [member GladeContent.items] (ex.: o TmwItems, do items.xml). Os textos saem
## traduzidos.

## As categorias em que o jogador vê os itens (as abas do inventário). Não é o
## type do [ItemRes], que é a função do item no servidor.
enum Category { GENERIC, USABLE, EQUIPMENT, COIN, QUEST }


## O nome do item ('' se ninguém o conhece).
func displayNameOf(id: int) -> String:
	var res := Registry.getItem(id)
	return TranslationServer.translate(res.name) if res else ''


func descriptionOf(_id: int) -> String:
	return ''


## O que o item pede e dá, uma linha por efeito ('Ataque: +15').
func effectLines(_id: int) -> PackedStringArray:
	return PackedStringArray()


## Os números do item que mudam com o jogador ([method PlayerSession.getItemFields]),
## uma linha por número. Aqui, sem os textos do jogo, 'nome: valor'.
func fieldLines(fields: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	for field: String in fields:
		lines.append('%s: %s' % [field, GladeNumber.text(fields[field])])
	return lines


func categoryOf(_id: int) -> Category:
	return Category.GENERIC


## O tipo do item dentro da categoria ('Escudo', 'Anel'; '' = nada a dizer).
func kindOf(_id: int) -> String:
	return ''


## O peso de um, na unidade do [method weightText] (0 = não diz).
func weightOf(_id: int) -> int:
	return 0


func weightText(weight: int) -> String:
	return str(weight)


## O ícone do item (null = sem ícone).
func iconOf(_id: int) -> Texture2D:
	return null


func isEquipment(id: int) -> bool:
	return categoryOf(id) == Category.EQUIPMENT


## A descrição e os efeitos num texto só (o tooltip_text de quem mostra a dica).
func summaryOf(id: int) -> String:
	var lines := effectLines(id)
	var description := descriptionOf(id)
	if description:
		lines.insert(0, description)
	return '\n'.join(lines)


## Os itens (id → quantidade) num texto: 'Adaga, Flecha x12'.
func listText(items: Dictionary[int, int]) -> String:
	var names := PackedStringArray()
	for id in items:
		names.append(displayNameOf(id) + (' x' + GladeNumber.text(items[id]) if items[id] > 1 else ''))
	return ', '.join(names)
