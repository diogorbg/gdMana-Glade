extends Map

## Teste da caixa de diálogo e das páginas (UiChannel + DialogBox + PageBox). Rode com F6: um botão
## por NPC do mapa, um para usar o Croconut e um para cancelar a conversa.
## Na caixa, clique (ou Enter/Espaço) para completar o texto e passar as falas.

@onready var p1: PlayerServer = $p1
@onready var box: DialogBox = %dialogBox
@onready var pagina: PageBox = %pageBox
@onready var menu: VBoxContainer = %menu

func _ready() -> void:
	TmwClient.setupContent()
	super._ready()
	p1.channel = UiChannel.new(box, pagina)
	# Tudo junto: o jogador entra no idioma deste cliente (os NPCs traduzem
	# pelo player.lang, e não pelo idioma do processo).
	p1.lang = TranslationServer.get_locale()
	pagina.markdown.imageOf = GladeContent.pageImage
	for npcId in npcs:
		if not npcId.begins_with('npc'): continue
		_botao('Falar: %s' % npcs[npcId].name, _falar.bind(npcId))
	_botao('Narrator, quest inválida', _narradorInvalido)
	_botao('Usar Croconut', _usarCroconut)
	_botao('Cancelar conversa', p1.cancelTalk)

func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE # o foco do teclado fica na caixa
	b.pressed.connect(acao)
	menu.add_child(b)

func _livre() -> bool:
	return not p1.currentNpc and not box.visible

func _falar(npcId: String) -> void:
	if not _livre(): return
	if npcId == 'npcNarrator': p1.quests.erase('generalNarrator')
	await p1.talkNpc(npcId)

func _narradorInvalido() -> void:
	if not _livre(): return
	p1.quests['generalNarrator'] = 9
	await p1.talkNpc('npcNarrator')

func _usarCroconut() -> void:
	if not _livre(): return
	if not p1.hasItem(Enums.Item.croconut): p1.addItem(Enums.Item.croconut)
	if not p1.hasItem(Enums.Item.knife): p1.addItem(Enums.Item.knife)
	await p1.useItem(Enums.Item.croconut)
