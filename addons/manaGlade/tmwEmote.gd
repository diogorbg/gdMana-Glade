class_name TmwEmote
extends TmwSprite
## Um emote sobre a cabeça de um ser, pelos ids do emotes.xml. Some depois do
## tempo do XML (o padrão do ManaVerse: 5 s).
##   emote.place(top)                  # o alto dos sprites, em relação à origem do pai
##   emote.showEmote(TmwEmote.ANGRY)   # troca o anterior

const EMOTES_XML := 'emotes.xml'
## O "Raiva" do TMW-BR.
const ANGRY := 10
## Do emote ao alto dos sprites, em pixels.
const GAP := 2.0

## id → {sprite (o caminho do XML), variant, time (segundos)}
static var _db: Dictionary[int, Dictionary] = {}

var _timer := Timer.new()


func _init() -> void:
	hide()
	z_index = 100  # por cima do mapa e dos seres, como o TmwSpeech
	_timer.one_shot = true
	_timer.timeout.connect(hide)
	add_child(_timer)


func place(top: float) -> void:
	position.y = top - GAP - FOOT_Y


## Com um id que o emotes.xml não tem, não mostra nada.
func showEmote(id: int) -> void:
	if _db.is_empty():
		_loadDb()
	var info: Dictionary = _db.get(id, {})
	if info.is_empty():
		push_warning('TmwEmote: o emote %d não está no emotes.xml' % id)
		return
	variant = info.variant
	xmlPath = info.sprite
	show()
	_timer.start(info.time)


static func _loadDb() -> void:
	var root := TmxMap.readXml(TmwData.path(EMOTES_XML))
	if root == null:
		push_error('TmwEmote: emotes.xml não encontrado: %s' % TmwData.path(EMOTES_XML))
		return
	for node in root.children:
		var sprite := node.child('sprite')
		if node.name == 'emote' and sprite:
			_db[node.attrInt('id')] = {
				'sprite': TmwData.path('graphics/sprites').path_join(sprite.text.strip_edges()),
				'variant': sprite.attrInt('variant'),
				# no XML, em ticks de 10 ms
				'time': node.attrInt('time', 500) / 100.0,
			}
