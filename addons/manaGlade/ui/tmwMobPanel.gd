class_name TmwMobPanel
extends PanelContainer
## O monstro selecionado, no alto, ao centro: o nome, a vida, o que se sabe dele
## (o [TmwMobMemory]; com "~", estimado) e o botão de ignorar a classe dele.

@onready var _name: Label = %name
@onready var _ignore: Button = %ignore
@onready var _hp: ProgressBar = %hp
@onready var _hpText: Label = %hpText
@onready var _details: Label = %details

var _control: TmwControl
var _memory: TmwMobMemory


func _ready() -> void:
	hide()
	_ignore.pressed.connect(_toggleIgnored)


## Uma vez, antes do [method PlayerSession.enter].
func setup(control: TmwControl, memory: TmwMobMemory) -> void:
	_control = control
	_memory = memory
	control.selectionChanged.connect(_refresh)
	memory.changed.connect(_refreshClass)
	memory.ignoredChanged.connect(_refreshClass)


## O monstro selecionado, ou null.
func _mob() -> TmwMob:
	return _control.selected as TmwMob if is_instance_valid(_control.selected) else null


func _toggleIgnored() -> void:
	var mob := _mob()
	if mob:
		_memory.setIgnored(mob.monster, not _memory.isIgnored(mob.monster))


func _refreshClass(mobClass: int) -> void:
	var mob := _mob()
	if mob and mob.monster == mobClass:
		_refresh()


func _refresh() -> void:
	var mob := _mob()
	var info := _memory.infoOf(mob.mobId) if mob else null
	visible = info != null
	if not info:
		return
	_name.text = mob.displayName
	# o servo, ninguém ataca
	_ignore.visible = info.master == ''
	_ignore.text = tr('Stop ignoring') if _memory.isIgnored(mob.monster) else tr('Ignore')
	_hp.max_value = maxi(info.maxHp, 1)
	_hp.value = info.hp
	_hpText.text = _textOfHp(info)
	_details.text = _textOfDetails(info)


func _textOfHp(info: TmwMobMemory.Info) -> String:
	if info.maxHp:
		return (tr('HP %s/%s') if info.hpSent else tr('HP ~%s/~%s')) % [GladeNumber.text(info.hp), GladeNumber.text(info.maxHp)]
	return tr('HP ? (damage taken: %s)') % GladeNumber.text(info.damageTaken) if info.damageTaken else tr('HP ?')


func _textOfDetails(info: TmwMobMemory.Info) -> String:
	var temper := '?'
	if info.master:
		temper = tr('Servant of %s') % info.master
	elif info.temper != TmwMobMemory.Temper.UNKNOWN:
		temper = tr('Aggressive') if info.temper == TmwMobMemory.Temper.AGGRESSIVE else tr('Passive')
		if not info.temperSent:
			temper = '~' + temper
	var speed := tr('%.1f tiles/s') % (1000.0 / info.speed) if info.speed else '?'
	var damage := '?'
	if info.maxDamage:
		damage = '~%d' % info.maxDamage if info.minDamage == info.maxDamage else '~%d–%d' % [info.minDamage, info.maxDamage]
	var reach := '?'
	if info.attackRange:
		reach = ('%d' if info.rangeSent else '~%d') % info.attackRange
	return '%s · %s\n%s · %s' % [temper, tr('Speed: %s') % speed, tr('Damage to you: %s') % damage, tr('Range: %s') % reach]
