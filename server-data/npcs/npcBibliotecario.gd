## NPC de testes das páginas: as de arquivo (page), um livro com links, uma tabela
## e um tutorial (que também está em inglês), e as montadas pelo script: um
## ranking, uma encomenda e as pendências. Os textos estão em server-data/pages.
class_name NPC_Bibliotecario extends NpcBase

const ENCOMENDA: Dictionary[Item, int] = {Item.pocaoCactus: 2, Item.pataInseto: 5}

func _onTalk():
	dialog('Bibliotecário: Olá, {player}! O que você quer ler?')
	await menuLoop([
		op('O livro de Lilit.', page.bind('livroLilit')),
		op('A tabela das poções.', page.bind('itens')),
		op('O manual do aventureiro.', _manual),
		op('O ranking de quem está aqui.', _ranking),
		op('A sua encomenda.', _encomenda),
		op('O que eu tenho para fazer?', _pendencias),
		op('Nada.').exit(),
	])
	dialog('Bibliotecário: Volte sempre!')

func _manual():
	dialog('Bibliotecário: Este é para quem está começando.')
	await page('tutorial')
	dialog('Bibliotecário: Espero que ajude!')

## Os links "op:" do arquivo voltam para cá, e a página muda sem fechar.
func _ranking():
	var ordem := 'nivel'
	while ordem:
		var jogadores := map.players()
		jogadores.sort_custom(func(a: PlayerServer, b: PlayerServer) -> bool:
			if ordem == 'nivel' and a.baseLevel != b.baseLevel: return a.baseLevel > b.baseLevel
			return a.playerName.naturalnocasecmp_to(b.playerName) < 0)
		var linhas := []
		for p in jogadores: linhas.append([linhas.size() + 1, p.playerName, p.baseLevel])
		ordem = await page('ranking', {'tabela': mdTable(['Nº', 'Jogador', 'Nível'], linhas)})

## O link "op:" como botão: só aparece para quem tem tudo.
func _encomenda():
	var resposta := await pageText('# Encomenda\n\nPreciso destes itens:\n\n{itens}\n\n{entrega}', {
		'itens': mdItems(ENCOMENDA, true),
		'entrega': mdLink('Entregar tudo', 'op:entregar') if checkItems(ENCOMENDA) else md('*Ainda falta alguma coisa.*'),
	})
	if resposta == 'entregar' and changeItems(ENCOMENDA):
		dialog('Bibliotecário: Era isso mesmo. Obrigado!')

func _pendencias():
	var pendencias := []
	if getQuest(Quest.mpQuest) == 0: pendencias.append('Registrar-se com Igor, na Praia do Porto.')
	if not checkItems(ENCOMENDA): pendencias.append(md('Juntar a **encomenda** do Bibliotecário.'))
	if not pendencias: pendencias.append('Nada, por enquanto!')
	await pageText('# Pendências\n\n{lista}', {'lista': mdList(pendencias)})
