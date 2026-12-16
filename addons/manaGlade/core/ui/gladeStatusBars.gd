class_name GladeStatusBars
extends PanelContainer
## As barras do jogador: o nível e os pontos de atributo, e a vida, a mana e a
## exp, com os números por cima (como a janela de status do ManaVerse). Segue a
## sessão dada no [method setup].

const Stat = PlayerSession.Stat

@onready var _level: Label = %level
@onready var _hp: ProgressBar = %hp
@onready var _sp: ProgressBar = %sp
@onready var _exp: ProgressBar = %exp

var _session: PlayerSession
## O "invencível" à mostra (ver _process).
var _invincible := false


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_refresh)
	session.statusChanged.connect(_refresh.unbind(2))


## A invencibilidade acaba pelo relógio, sem sinal.
func _process(_delta: float) -> void:
	if _session and _session.isInvincible() != _invincible:
		_refresh()


func _refresh() -> void:
	_invincible = _session.isInvincible()
	_level.text = tr('Level %d · %d status points (F2)') % [_session.getStat(Stat.BASE_LEVEL), _session.getStat(Stat.STATUS_POINT)]
	var hp := [_session.getStat(Stat.HP), _session.getStat(Stat.MAX_HP)]
	var hpText := tr('HP %s/%s') % hp.map(GladeNumber.text)
	if _invincible:
		hpText += ' · ' + tr('invincible')
	_show(_hp, hp[0], hp[1], hpText)
	var sp := [_session.getStat(Stat.SP), _session.getStat(Stat.MAX_SP)]
	_show(_sp, sp[0], sp[1], tr('MP %s/%s') % sp.map(GladeNumber.text))
	var baseExp := _session.getStat(Stat.BASE_EXP)
	var next := _session.getStat(Stat.NEXT_BASE_EXP)
	if next > 0:
		_show(_exp, baseExp, next, tr('Exp %s/%s (%.1f%%)') % [GladeNumber.text(baseExp), GladeNumber.text(next), 100.0 * baseExp / next])
	else:
		_show(_exp, 1, 1, tr('Exp %s (maximum level)') % GladeNumber.text(baseExp))


func _show(bar: ProgressBar, value: int, maximum: int, text: String) -> void:
	bar.max_value = maxi(maximum, 1)
	bar.value = value
	(bar.get_node('text') as Label).text = text
