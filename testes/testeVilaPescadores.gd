extends Node

## Teste com interface dos NPCs da Vila dos Pescadores (007-4 do TMW-BR). Rode
## com F6: um botão por NPC do mapa e botões para preparar o jogador (dinheiro,
## itens de quest, pular as esperas). À direita, o inventário e as quests do
## jogador, atualizados a cada mudança. Os itens aparecem como o cliente os
## mostra (o ícone e o nome do items.xml, com a descrição na dica).
## Na caixa, clique (ou Enter/Espaço) para completar o texto e passar as falas.

const Item = Enums.Item
const Quest = Enums.Quest

@onready var mapa: Map = $mapa
@onready var p1: PlayerServer = $mapa/p1
@onready var box: DialogBox = %dialogBox
@onready var menu: VBoxContainer = %menu
@onready var estado: RichTextLabel = %estado

func _ready() -> void:
	TmwClient.setupContent()
	p1.channel = UiChannel.new(box)
	p1.lang = TranslationServer.get_locale()
	p1.questChanged.connect(_atualizarEstado.unbind(3))
	p1.itemChanged.connect(_atualizarEstado.unbind(3))
	p1.talkEnded.connect(_atualizarEstado.unbind(2)) # a hora das quests
	p1.statusChanged.connect(_atualizarEstado.unbind(2)) # a vida
	for npcId in mapa.npcs:
		# os gatilhos invisíveis (#punicaoMorte) não conversam
		if mapa.npcs[npcId].name.begins_with('#'): continue
		_botao('Falar: %s' % mapa.npcs[npcId].name, _falar.bind(npcId))
	menu.add_child(HSeparator.new())
	_botao('+500 GP', _dar.bind(Item.gold, 500))
	_botao('+Cesta de Maçãs (Cornélia)', _dar.bind(Item.cestaMacas, 1))
	_botao('+10 monstros mortos (Cornélia)', _contarMonstros)
	_botao('+Faca Afiada (Camélia)', _dar.bind(Item.facaAfiada, 1))
	_botao('Boné GM: põe/tira (Arauto)', _alternarBoneGm)
	_botao('Pular as esperas', _pularEsperas)
	_botao('Zerar jogador', _zerar)
	_botao('Cancelar conversa', p1.cancelTalk)
	_atualizarEstado()

func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE # o foco do teclado fica na caixa
	b.pressed.connect(acao)
	menu.add_child(b)

func _livre() -> bool:
	return not p1.currentNpc and not box.visible

func _falar(npcId: String) -> void:
	if not _livre(): return
	# não há mapa para andar: o p1 vai direto ao tile do NPC, senão o servidor
	# recusa a conversa por estar longe (Map.isNpcNear)
	p1.cell = (mapa.get_node(npcId) as ScriptNode).cell()
	await p1.talkNpc(npcId)

func _dar(item: Item, qtd: int) -> void:
	p1.addItem(item, qtd)

func _contarMonstros() -> void:
	p1.setQuest(Quest.contaMobs, p1.getQuest(Quest.contaMobs) + 10)

func _alternarBoneGm() -> void:
	if p1.hasItem(Item.boneGm): p1.delItemAll(Item.boneGm)
	else: p1.addItem(Item.boneGm)

## Leva as horas guardadas nas quests para o passado: as esperas (Camélia,
## Cornélia) já passaram.
func _pularEsperas() -> void:
	for quest in p1.questTimes:
		if p1.questTimes[quest] > 0: p1.questTimes[quest] = ScriptRes.now() - ScriptRes.WEEK
	_atualizarEstado()

func _zerar() -> void:
	p1.forgetCopies()
	p1.quests.clear()
	p1.questTimes.clear()
	p1.nude()
	p1.items.clear()
	p1.temp.clear()
	p1.hp = p1.maxHp
	p1.sp = p1.maxSp
	_atualizarEstado()

func _atualizarEstado() -> void:
	estado.clear()
	estado.add_text('%s  (HP %d/%d)\n\nItens:\n' % [p1.playerName, p1.hp, p1.maxHp])
	if p1.items.is_empty(): estado.add_text('  (nenhum)\n')
	for id in p1.items:
		_linhaItem(id, p1.items[id])
	var linhas: PackedStringArray = ['', 'Quests:']
	if p1.quests.is_empty(): linhas.append('  (nenhuma)')
	for quest in p1.quests:
		var linha := '  %s = %d' % [quest, p1.quests[quest]]
		var hora: int = p1.questTimes.get(quest, 0)
		if hora > 0: linha += '  (há %d min)' % floori((ScriptRes.now() - hora) / 60.0)
		linhas.append(linha)
	estado.add_text('\n'.join(linhas))

## Um item como o cliente mostra: o ícone e o nome do items.xml (sem ele, o
## name do servidor), com a descrição na dica.
func _linhaItem(id: int, qtd: int) -> void:
	var nome := GladeContent.items.displayNameOf(id)
	estado.add_text('  ')
	# sem ícone, um vazio do mesmo tamanho (os nomes ficam alinhados)
	var icone := GladeContent.items.iconOf(id)
	if not icone: icone = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	estado.add_image(icone, 32, 32)
	var descricao := GladeContent.items.descriptionOf(id)
	if descricao: estado.push_hint(descricao)
	estado.add_text(' %s x%d' % [nome, qtd])
	if descricao: estado.pop()
	estado.add_text('\n')
