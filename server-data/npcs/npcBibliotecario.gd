## NPC de testes das páginas (page): um livro com links, uma tabela e um tutorial
## (que também está em inglês). Os textos estão em server-data/pages.
class_name NPC_Bibliotecario extends NpcBase

func _onTalk():
	dialog('Bibliotecário: Olá, {player}! O que você quer ler?')
	await menuLoop([
		op('O livro de Lilit.', page.bind('livroLilit')),
		op('A tabela das poções.', page.bind('itens')),
		op('O manual do aventureiro.', _manual),
		op('Nada.').exit(),
	])
	dialog('Bibliotecário: Volte sempre!')

func _manual():
	dialog('Bibliotecário: Este é para quem está começando.')
	await page('tutorial')
	dialog('Bibliotecário: Espero que ajude!')
