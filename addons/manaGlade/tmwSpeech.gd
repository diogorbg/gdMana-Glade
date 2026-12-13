class_name TmwSpeech
extends Label
## A fala sobre a cabeça de um ser (o npctalk) ou de um jogador (o chat de
## perto). A comprida quebra em linhas, para cima. Some depois do tempo do
## ManaVerse: 2 s + 30 ms por letra (o texto de 200 letras ou mais, 2 s).
##   speech.place(top)     # o alto dos sprites, em relação à origem do pai
##   speech.say('oi')      # troca a fala anterior

const WIDTH := 240.0
const LINE := 16.0
## Da última linha ao alto dos sprites, em pixels.
const GAP := 4.0

var _timer := Timer.new()


func _init() -> void:
	hide()
	z_index = 100  # por cima do mapa e dos seres, como o TmwSplashText
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_font_size_override('font_size', 11)
	add_theme_constant_override('outline_size', 3)
	add_theme_constant_override('line_spacing', 0)
	add_theme_color_override('font_outline_color', Color.BLACK)
	_timer.one_shot = true
	_timer.timeout.connect(hide)
	add_child(_timer)


func place(top: float) -> void:
	size = Vector2(WIDTH, LINE)
	position = Vector2(-WIDTH / 2, top - GAP - LINE)


func say(newText: String) -> void:
	text = newText
	show()
	var ticks := 200 + 3 * newText.length() if newText.length() < 200 else 200
	_timer.start(ticks / 100.0)
