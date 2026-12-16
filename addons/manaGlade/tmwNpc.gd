class_name TmwNpc
extends TmwBeing
## NPC do TMW no cliente: desenha os sprites que o npcs.xml dá para a
## aparência [member sprite] (com os efeitos de partículas), com o nome, o destaque e a área do mouse do
## [TmwBeing]. Não sabe nada do servidor: quem liga o clique à conversa é a
## cena. Para a ordem por Y, ponha o NPC no mapa com [method TmxMap.addBeing].

## Aparência: o id do npcs.xml (a classe do eAthena).
@export var sprite := -1
## O id do NPC no servidor.
var npcId: String:
	get:
		return (model as GladeNpc).npcId
	set(value):
		(model as GladeNpc).npcId = value

var _sprites: Array[TmwSprite] = []

const NPCS_XML := 'npcs.xml'

## id da aparência → [[xml do sprite, variante], ...] (lido do npcs.xml uma vez)
static var _db: Dictionary[int, Array] = {}
## id da aparência → os XML dos efeitos dela
static var _effectsDb: Dictionary[int, Array] = {}


func _init() -> void:
	model = GladeNpc.new()


## Sprites de uma aparência: [[xml, variante], ...] (vazio = sem sprite, como
## os gatilhos e os warps).
static func spritesOf(id: int) -> Array:
	if _db.is_empty():
		_loadDb()
	return _db.get(id, [])


static func _loadDb() -> void:
	var root := TmxMap.readXml(TmwData.path(NPCS_XML))
	if root == null:
		push_error('TmwNpc: npcs.xml não encontrado: %s' % TmwData.path(NPCS_XML))
		return
	var spritesDir := TmwData.path('graphics/sprites')
	for npc in root.children:
		if npc.name != 'npc':
			continue
		var sprites := []
		for s in npc.children:
			if s.name == 'sprite':
				sprites.append([spritesDir.path_join(s.text.strip_edges()), s.attrInt('variant')])
		_db[npc.attrInt('id')] = sprites
		_effectsDb[npc.attrInt('id')] = _readEffects(npc)


## Se a aparência tem sprite (só esses NPCs aparecem e são clicáveis).
func hasSprite() -> bool:
	return not spritesOf(sprite).is_empty()


## Aparece com a animação do começo, como o NPC que acabou de entrar na tela
## (ex.: a fumaça da cartola, que passa uma vez só).
func appear() -> void:
	visible = true
	for s in _sprites:
		s.play(s.action, s.direction, true)
	for effect in _effects:
		effect.restart()


func _ready() -> void:
	var rect := Rect2()
	for entry in spritesOf(sprite):
		var s := TmwSprite.new()
		s.variant = entry[1]
		s.xmlPath = entry[0]
		add_child(s)
		_sprites.append(s)
		rect = rect.merge(s.frameRect()) if rect.has_area() else s.frameRect()
	_addEffects(_effectsDb.get(sprite, []))
	_setupBeing(rect)
