class_name NPC_BardoDoDeserto extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/bardo_do_deserto.conf"
# TMW-BR (eAthena), 007.gat,139,81 (Praia do Porto).
# Descrição:
#    Um bardo que conta quem é, onde o jogador está e canta uma canção.

func _onTalk():
	dialog('Bardo do deserto: Olá aventureiro, o que este menestrel do povo pode fazer por você?')
	match await select(
		'Quem é, ou o que é você?',
		'Onde estou exatamente?',
		'Você pode tocar algo para mim?',
		'Na verdade, nada no momento.',
	):
		0:
			dialog(
				'Bardo do deserto: Oras, sou um servo da música, que sai de tempos em tempos mundo a fora para cantar as maravilhas que vejo.',
				'Bardo do deserto: Que seria deste mundo sem o dançar das sete notas sobre os ventos?',
				'Bardo do deserto: Como se alegraria o coração dos homens em tempos de festa? E como consolar o ânimo nos tempos fúnebres?',
				'Bardo do deserto: Música! Ah! A música! Sempre foi ela que moveu o sangue de nossas veias e nos deixou vivos para nos deleitar em suas doce sete palavras!',
				'Bardo do deserto: Quem eu sou? Tu perguntas... Sou o servo desta musa que reje a vida e o calor do nosso corpo, sou um bardo... o servo da música.',
			)
		1:
			dialog(
				'Bardo do deserto: Em uma vila de pescadores, oras!',
				'Bardo do deserto: Hehehe, não se importe com isso aventureiro, esta brincadeira é apenas para descontrair.',
				'Bardo do deserto: Bem, como um homem viajado, sei que aqui é uma ilha fortaleza onde se encontra os mais bravos guerreiros do mundo Mana, além de outras peculiaridades.',
				'Bardo do deserto: É de bom proveito que você explore a ilha, e consiga descobrir tudo o que é necessário.',
			)
		2:
			dialog('Bardo do deserto: Claro milord! Estou aqui para isso.')
			narrator('Ele tira um violão de sua sacola nas costas e começa a dedilhá-lo cantando a seguinte canção:')
			dialog(
				'Bardo do deserto: Quando a noite cai e as trevas surgem[br]Há homens que caem e há homens que urgem[br]Nas batalhas eternas pelo poder[br]Ví alguns lutar, outros fugir e outros padecer',
				'Bardo do deserto: Quem sobrará neste nosso mundo lindo?[br]Onde nasce o sol no horizonte resplandindo[br]Quem nos livrará do eterno mal[br]E restabelecerá o equilíbrio natural?',
				'Bardo do deserto: Pois todos no fim esperam pelos herois[br]Que sequer conhecem a sí mesmos[br]Podem vir por terra, ar ou chegar aos faróis[br]Esperamos que suas lutas nos tragam paz e suas glórias sejam seus termos',
			)
		3:
			dialog('Bardo do deserto: Então tenha um bom dia milord.')
