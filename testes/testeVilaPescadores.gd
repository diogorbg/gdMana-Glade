extends Node

## Teste com interface dos NPCs da Vila dos Pescadores (007-4 do TMW-BR). Rode
## com F6: um botão por NPC do mapa e botões para preparar o jogador (dinheiro,
## itens de quest, pular as esperas). À direita, o inventário e as quests do
## jogador, atualizados a cada mudança.
## Na caixa, clique (ou Enter/Espaço) para completar o texto e passar as falas.

const Item = Enums.Item
const Quest = Enums.Quest

@onready var mapa: Map = $mapa
@onready var p1: PlayerServer = $mapa/p1
@onready var box: DialogBox = %dialogBox
@onready var menu: VBoxContainer = %menu
@onready var estado: Label = %estado

func _ready() -> void:
	p1.channel = UiChannel.new(box)
	p1.lang = TranslationServer.get_locale()
	p1.questChanged.connect(_atualizarEstado.unbind(3))
	p1.itemChanged.connect(_atualizarEstado.unbind(3))
	p1.talkEnded.connect(_atualizarEstado.unbind(2)) # a hora das quests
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
	p1.items.clear()
	p1.temp.clear()
	p1.hp = p1.maxHp
	p1.sp = p1.maxSp
	_atualizarEstado()

func _atualizarEstado() -> void:
	var linhas: PackedStringArray = ['%s  (HP %d/%d)' % [p1.playerName, p1.hp, p1.maxHp], '', 'Itens:']
	if p1.items.is_empty(): linhas.append('  (nenhum)')
	for id in p1.items:
		linhas.append('  %s x%d' % [tr(Registry.getItem(id).name), p1.items[id]])
	linhas.append_array(['', 'Quests:'])
	if p1.quests.is_empty(): linhas.append('  (nenhuma)')
	for quest in p1.quests:
		var linha := '  %s = %d' % [quest, p1.quests[quest]]
		var hora: int = p1.questTimes.get(quest, 0)
		if hora > 0: linha += '  (há %d min)' % floori((ScriptRes.now() - hora) / 60.0)
		linhas.append(linha)
	estado.text = '\n'.join(linhas)
