class_name PlayerBase extends Node2D
## O começo do jogador do servidor: os sinais, os dados (quests, skills,
## inventário, equipamento, conversa), as quests, as skills, a aparência e os
## efeitos. O PlayerServer é dividido em camadas,
## cada uma em cima da anterior: PlayerBase → PlayerStatus (atributos e status)
## → PlayerItems (inventário e equipamento) → PlayerLife (vida, morte e warp)
## → PlayerCombat (o ataque) → PlayerServer (conversa e andar). Use sempre o
## PlayerServer: as outras só separam o código.

## Fim de uma conversa, normal ou cancelada.
signal talkEnded(npc: ScriptRes, cancelled: bool)
## Quest alterada por setQuest/delQuest (null = não existia / apagada).
signal questChanged(questName: String, before: Variant, after: Variant)
## Nível da skill alterado por setSkill (0 = não tinha / tirada).
signal skillChanged(skill: int, before: int, after: int)
## Item alterado por addItem/delItem/delItemAll/changeItems (0 = não tinha / acabou).
signal itemChanged(item: int, before: int, after: int)
## Os números do item que mudam com o jogador mudaram ({} = não tem mais; ver
## PlayerItems.setupItemFields).
signal itemFieldsChanged(item: int, fields: Dictionary)
## Item equipado ou desequipado (equip, unequip, nude, ou o delItem que tirou o
## último): `pos` são as posições que ele ocupa (ou ocupava), a soma dos bits
## de ItemRes.Loc. É a deixa do cliente para trocar o sprite.
signal equipChanged(item: int, pos: int, equipped: bool)
## O jogador foi levado (warp) ao tile `cell` do mapa `map`, que pode ser o
## mesmo de antes. É a deixa do cliente para trocar o mapa e pôr o jogador lá.
signal warped(map: Map, cell: Vector2i)
## O jogador entrou andando no tile [param cell] (moveTo).
signal moved(cell: Vector2i)
## O jogador começou a andar, mudou de rumo, parou ou se virou (setMotion). Só
## para o desenho: onde ele está, para o jogo, é o cell.
signal motionChanged(point: Vector2, velocity: Vector2, angle: int)
## O jogador morreu (takeDamage, ou heal até 0): a deixa do cliente para a
## ação dead e o aviso de morte, que pede o respawn().
signal died
## O jogador morto voltou (respawn), antes do warp para o ponto de retorno.
signal respawned
## O jogador subiu para o nível [param level] (o clif_misceffect do eAthena):
## a deixa do cliente para o efeito.
signal leveledUp(level: int)
## O jogador ganhou [param amount] de exp do nível (getExp), já sem o que o
## limite da subida cortou. Sai antes do leveledUp.
signal expGained(amount: int)
## O jogador sentou ou levantou (sit, stand).
signal sitChanged(sitting: bool)
## Um valor do status mudou (o clif_updatestatus do eAthena): [param type] diz
## qual, e [param value] é o novo. Sai dos setters, só quando o valor muda de
## verdade, então vale para tudo que mexe nele (heal, takeDamage, a vida que
## volta sozinha, getExp, statusUp, calcStatus...). É a deixa do cliente para
## as barras e a janela de status (e, pela rede, o que se manda a ele).
signal statusChanged(type: Stat, value: int)
## O jogador pegou do chão [param amount] do [param item], que já está no
## inventário (o clif_additem do pc_takeitem): a deixa do cliente para o aviso.
signal pickedUp(item: int, amount: int)
## O jogador tentou pegar o item [param floorId] do chão e não conseguiu (o
## clif_additem com o flag): ainda é a vez de outro dono (DROP_STEAL), ou o item
## não cabe no inventário (TOO_HEAVY, INV_FULL, STACK_FULL). Também sai quando o item dado
## pelo script não cabe e cai no chão (o [param floorId] dele).
signal pickupFailed(floorId: int, reason: PlayerSession.PickupFail)
## Um aviso do servidor ao jogador (o message do eAthena, PlayerServer.message):
## a deixa do cliente para mostrá-lo.
signal messaged(text: String)
## Uma variável do jogador mudou (setVar). O escopo dela (Registry.VarScope)
## diz a que cliente vai; a da aparência é a deixa para o sprite.
signal varChanged(varName: String, value: Variant)
## O efeito começou (ou recomeçou) com o [param value] e dura [param msLeft] ms
## (o clif_status_change ligado).
signal effectStarted(effect: int, value: int, msLeft: int)
## O efeito acabou: pelo tempo, pelo scEnd ou pela morte.
signal effectEnded(effect: int)
## O jogador tomou a forma do monstro [param mobClass] (monTransform), ou
## voltou à dele (0).
signal transformChanged(mobClass: int)
## Os monstros ignoram o jogador por [param msLeft] ms (0 = acabou antes da hora:
## o fim pelo relógio não avisa). Ver PlayerLife.invincibleUntil.
signal invincibleChanged(msLeft: int)
## Uma loja abriu para o jogador (o ScriptRes.shop; o clif_npcbuysell do eAthena).
signal shopOpened(shop: Shop)
## A loja fechou (PlayerServer.closeShop).
signal shopClosed
## A resposta do buyItems ([param selling] false) ou do sellItems (true).
signal shopDone(selling: bool, fail: PlayerSession.ShopFail)

## Os valores são os do Sex do Hercules (0 = feminino). Ver ScriptRes.g().
enum Sex { FEMALE, MALE }
## Os atributos do personagem (os params do eAthena: bStr, bAgi...), na ordem
## de lá. Ver readParam().
enum Param { STR, AGI, VIT, INT, DEX, LUK }
## O que o statusChanged avisa. Fica no PlayerSession, porque o cliente também o lê.
const Stat = PlayerSession.Stat
## As partes da aparência (os LOOK_* do eAthena). Ver setLook().
const Look = PlayerSession.Look

@export var playerName: String
@export var sex := Sex.FEMALE
## O estilo e a cor do cabelo (o hair e o hair_color do eAthena): atalhos das
## variáveis hairStyle e hairColor (ver setVar). Os números são do jogo: no TMW,
## o estilo N é o item -N do items.xml (o hairsprite), e a cor, a do id N no hair.xml.
var hairStyle: int:
	get: return getVar('hairStyle')
	set(value): setVar('hairStyle', value)
var hairColor: int:
	get: return getVar('hairColor')
	set(value): setVar('hairColor', value)
## Idioma do jogador (locale da Godot, ex.: 'pt_BR'), como a variável Lang do
## Evol: é por ele que o l() e o lg() dos NPCs traduzem (ver ScriptLang).
## Vazio = o idioma em que os scripts foram escritos (inglês).
##   var lang := await requestLang()   # no NPC
##   if lang: player.lang = lang
@export var lang := ''
## Vida e mana. O máximo (maxHp, maxSp) sai do calcStatus(), e o que passa
## dele é cortado. Mudar avisa o cliente (statusChanged).
@export var hp: int = 100:
	set(value):
		if value == hp: return
		hp = value
		statusChanged.emit(Stat.HP, value)
@export var sp: int = 100:
	set(value):
		if value == sp: return
		sp = value
		statusChanged.emit(Stat.SP, value)

## Valor de cada quest, pelo nome no enum de quests do jogo (Registry.quests).
var quests: Dictionary[String, int] = {}
## Hora guardada em cada quest (segundos Unix), pelo nome, como o tempo do
## getq/setq do Evol. Fica à parte do valor: mudar um não mexe no outro.
var questTimes: Dictionary[String, int] = {}
## Texto guardado em cada quest, pelo nome (as variáveis VAR$ do eAthena), à
## parte do valor e da hora.
var questTexts: Dictionary[String, String] = {}

## As variáveis do jogador declaradas no Registry (a aparência e as do jogo),
## pelo nome. A que não está aqui vale o padrão. Mude pelo setVar, que avisa.
var vars: Dictionary[String, Variant] = {}

## Nível de cada skill, pelo id do enum de skills do jogo (Registry.skills; só
## nível > 0). Mude pelo setSkill, que avisa (skillChanged). O personagem novo
## começa com as do Registry.skillStart.
var skills: Dictionary[int, int] = Registry.skillStart.duplicate()

## Os efeitos ativos (o sc_data do eAthena), pelo id do enum de efeitos do jogo
## (Registry.effects): o valor (o val1, que o jogo interpreta) e até quando
## duram (Time.get_ticks_msec()). Mude pelo scStart/scEnd, que avisam.
var effects: Dictionary[int, int] = {}
var effectEnds: Dictionary[int, int] = {}

## Variáveis temporárias do personagem (as @vars do eAthena): valem para todos
## os NPCs e mapas até o logout e não são salvas. As variáveis da cópia do NPC
## são só daquele NPC, e as quests são salvas.
##   player.temp['viuCena'] = true
var temp: Dictionary = {}

## Inventário: quantidade de cada item, pelo id (só itens com quantidade > 0).
## Começa vazio: o inventário inicial é do jogo, não do gdMana.
var items: Dictionary[int, int] = {}

## O que está equipado: o id do item em cada posição, por um bit de
## ItemRes.Loc. A arma de duas mãos aparece nas duas posições dela (WEAPON e
## SHIELD). Como no eAthena, o item equipado continua no inventário (items): o
## countItem conta ele, e o delItem que tira o último o desequipa antes.
## Mude pelo equip/unequip/nude, que avisam o cliente (equipChanged).
var equipment: Dictionary[int, int] = {}

## Por onde passam as conversas deste jogador (console, simulador, UI, rede).
var channel: DialogChannel = ConsoleChannel.new()
## Por onde o jogador vê o mapa (NPCs, monstros, itens no chão, os outros jogadores, golpes): o
## WorldView no cliente local. Trocar manda o mapa atual inteiro (Map.sendMap).
var world := WorldChannel.new():
	set(value):
		world = value
		var map := get_parent() as Map
		if map: map.sendMap(self)
## A área de interesse (só a MapArea muda): quem vê este jogador, e o que ele vê
## do mapa (PlayerServer, Mob e Map.FloorItem).
var viewers: Array[PlayerServer] = []
var seen: Dictionary[Object, bool] = {}
## NPC (recurso do mapa) com quem está conversando. null = livre.
var currentNpc: ScriptRes
## A cópia de cada NPC deste jogador, pelo recurso original. É o jogador (um
## Node) quem guarda as cópias: quando ele sai da árvore (desconexão, fim da
## tela dividida), as cópias são liberadas junto. Dura entre conversas (as
## variáveis comuns do script, como as .@vars do eAthena).
var copies: Dictionary[ScriptRes, ScriptRes] = {}

func debugVar(s: Variant) -> void: print_rich('[color=#a1ffe0]%s[/color]' % s)

## O erro (ManaLog) com o arquivo e a linha do script do NPC que chamou.
func _error(msg: String) -> void:
	var where := ScriptRes.scriptLocation()
	ManaLog.error('%s: %s%s' % [name, msg, '\n    em ' + where if where else ''])

## Sem vida (o ispcdead do Evol).
func isDead() -> bool: return hp <= 0

## Atalhos para conferir o sex (no eAthena, Sex == 0 / Sex == 1).
func isFemale() -> bool: return sex == Sex.FEMALE
func isMale() -> bool: return sex == Sex.MALE

## isequipped do Hercules (com um item só): se `item` está equipado.
func isEquipped(item: int) -> bool:
	return item in equipment.values()

## Os itens equipados, sem repetir (a arma de duas mãos ocupa duas posições).
func _equippedItems() -> Array[int]:
	var out: Array[int] = []
	for bit in equipment:
		if equipment[bit] not in out: out.append(equipment[bit])
	return out

func _validItem(item: Variant, caller: String) -> bool:
	if Registry.itemName(item): return true
	_error('%s: item %s não existe em Registry.items.%s' % [caller, item, Registry.setupHint()])
	return false

func _itemKey(item: int) -> String:
	return '[%d.%s]' % [item, Registry.itemName(item)]

# --- Quests ---------------------------------------------------------------

func hasQuest(quest: int) -> bool:
	var qName := _questName(quest, 'hasQuest')
	if not qName: return false
	var bSet := qName in quests
	if bSet: debugVar('%s is set' % qName)
	else: debugVar('%s ... ?' % qName)
	return bSet

func getQuest(quest: int, def := 0) -> int:
	var qName := _questName(quest, 'getQuest')
	if not qName: return def
	if qName in quests:
		debugVar('%s -> %s' % [qName, quests[qName]])
		return quests[qName]
	debugVar('%s -> def %s' % [qName, def])
	return def

func setQuest(quest: int, value: int) -> int:
	var qName := _questName(quest, 'setQuest')
	if not qName: return value
	var before: Variant = quests.get(qName)
	quests[qName] = value
	debugVar('set %s: %s' % [qName, value])
	questChanged.emit(qName, before, value)
	return value

## O `bit` (0 a 63) do valor da quest está ligado? Quest inexistente = 0.
## Serve para guardar vários sim/não numa quest só (as flags):
##   if not getQuestBit(Quest.x, 3): ...
func getQuestBit(quest: int, bit: int) -> bool:
	var qName := _questName(quest, 'getQuestBit')
	if not qName or not _validBit(bit, 'getQuestBit'): return false
	var isOn := ((int(quests.get(qName, 0)) >> bit) & 1) == 1
	debugVar('%s bit %d -> %s' % [qName, bit, isOn])
	return isOn

## Liga (ou desliga) o `bit` (0 a 63) do valor da quest, sem mexer nos outros.
## Cria a quest se não existe. Devolve o valor novo da quest.
func setQuestBit(quest: int, bit: int, on := true) -> int:
	var qName := _questName(quest, 'setQuestBit')
	if not qName or not _validBit(bit, 'setQuestBit'): return 0
	var before: int = quests.get(qName, 0)
	var after := before | (1 << bit) if on else before & ~(1 << bit)
	if after == before and qName in quests:
		debugVar('%s bit %d: %s (já estava)' % [qName, bit, on])
		return before
	return setQuest(quest, after)

## compareandsetq do ML: muda a quest para `value` só se ela vale `expected`
## (quest inexistente vale 0). Evita pular etapa, como duas recompensas pela
## mesma entrega. Devolve se mudou.
func compareAndSetQuest(quest: int, expected: int, value: int) -> bool:
	var qName := _questName(quest, 'compareAndSetQuest')
	if not qName: return false
	var current: int = quests.get(qName, 0)
	if current != expected:
		debugVar('%s: %d, esperado %d ... não mudou' % [qName, current, expected])
		return false
	setQuest(quest, value)
	return true

## getqtime: a hora guardada na quest, em segundos Unix (0 = nunca guardou).
## Ver ScriptRes.hasElapsed(), timeLeft() e isToday().
func getQuestTime(quest: int) -> int:
	var qName := _questName(quest, 'getQuestTime')
	if not qName: return 0
	var time: int = questTimes.get(qName, 0)
	debugVar('%s time -> %s' % [qName, _timeText(time)])
	return time

## setqtime: guarda `time` (segundos Unix; padrão: agora) na quest, sem mexer
## no valor dela. 0 apaga o tempo. Devolve o tempo guardado.
func setQuestTime(quest: int, time := ScriptRes.now()) -> int:
	var qName := _questName(quest, 'setQuestTime')
	if not qName: return 0
	if time < 0:
		_error('setQuestTime: tempo negativo (%s: %d).' % [qName, time])
		return 0
	if time == 0: questTimes.erase(qName)
	else: questTimes[qName] = time
	debugVar('set %s time: %s' % [qName, _timeText(time)])
	return time

func _timeText(time: int) -> String:
	if time <= 0: return 'nunca'
	return '%d (%s UTC)' % [time, Time.get_datetime_string_from_unix_time(time, true)]

## O texto guardado na quest (a variável VAR$ do eAthena; '' = nenhum).
func getQuestText(quest: int) -> String:
	var qName := _questName(quest, 'getQuestText')
	if not qName: return ''
	var text: String = questTexts.get(qName, '')
	debugVar('%s text -> "%s"' % [qName, text.c_escape()])
	return text

## Guarda o `text` na quest, sem mexer no valor nem na hora. '' apaga.
## Devolve o texto guardado.
func setQuestText(quest: int, text: String) -> String:
	var qName := _questName(quest, 'setQuestText')
	if not qName: return ''
	if text: questTexts[qName] = text
	else: questTexts.erase(qName)
	debugVar('set %s text: "%s"' % [qName, text.c_escape()])
	return text

## Apaga o valor, o tempo e o texto da quest.
func delQuest(quest: int) -> void:
	var qName := _questName(quest, 'delQuest')
	if not qName: return
	questTimes.erase(qName)
	questTexts.erase(qName)
	var before: Variant = quests.get(qName)
	if quests.erase(qName):
		debugVar('%s deleted' % qName)
		questChanged.emit(qName, before, null)
	else:
		debugVar('del %s ... ?' % qName)

## Nome da quest no enum do jogo ('' e erro se não existe).
func _questName(quest: Variant, caller: String) -> String:
	var qName := Registry.questName(quest)
	if not qName:
		_error('%s: quest %s não existe em Registry.quests.%s' % [caller, quest, Registry.setupHint()])
	return qName

func _validBit(bit: int, caller: String) -> bool:
	if bit >= 0 and bit <= 63: return true
	_error('%s: bit %d fora de 0 a 63.' % [caller, bit])
	return false

# --- Skills -----------------------------------------------------------------

## getskilllv: o nível da skill (0 = não tem).
func getSkillLv(skill: int) -> int:
	var sName := _skillName(skill, 'getSkillLv')
	if not sName: return 0
	var level: int = skills.get(skill, 0)
	debugVar('%s lv -> %d' % [sName, level])
	return level

## setskill: muda o nível da skill (0 tira). Devolve o nível que ficou.
func setSkill(skill: int, level: int) -> int:
	var sName := _skillName(skill, 'setSkill')
	if not sName: return 0
	var before: int = skills.get(skill, 0)
	if level < 0:
		_error('setSkill: nível negativo (%s: %d).' % [sName, level])
		return before
	var maxLevel := Registry.skillMaxLevel(skill)
	if maxLevel and level > maxLevel:
		_error('setSkill: nível %d acima do máximo de %s (%d).' % [level, sName, maxLevel])
		return before
	if level == before: return level
	if level: skills[skill] = level
	else: skills.erase(skill)
	debugVar('set %s lv: %d' % [sName, level])
	skillChanged.emit(skill, before, level)
	return level

## Nome da skill no enum do jogo ('' e erro se não existe).
func _skillName(skill: Variant, caller: String) -> String:
	var sName := Registry.skillName(skill)
	if not sName:
		var hint := ' (Registry.skills vazio: o jogo precisa chamar Registry.setupSkills())' if Registry.skills.is_empty() else ''
		_error('%s: skill %s não existe em Registry.skills.%s' % [caller, skill, hint])
	return sName

# --- Variáveis e aparência ----------------------------------------------------

## O valor da variável (o padrão, se nunca mudou). Fora do Registry é erro (null).
func getVar(varName: String) -> Variant:
	var def := _varDef(varName, 'getVar')
	if not def: return null
	return vars.get(varName, def.defaultValue)

## Muda a variável. O tipo errado ou o int fora dos limites da declaração é
## erro e não muda. Devolve o valor que ficou.
##   player.setVar('casado', 1)
func setVar(varName: String, value: Variant) -> Variant:
	var def := _varDef(varName, 'setVar')
	if not def: return null
	var before: Variant = vars.get(varName, def.defaultValue)
	if typeof(value) != typeof(def.defaultValue):
		_error('setVar: %s é %s, e não %s (%s).' % [varName, type_string(typeof(def.defaultValue)),
			type_string(typeof(value)), value])
		return before
	if value is int and def.minValue != null and value < def.minValue:
		_error('setVar: %s = %d abaixo do mínimo (%d).' % [varName, value, def.minValue])
		return before
	if value is int and def.maxValue != null and value > def.maxValue:
		_error('setVar: %s = %d acima do máximo (%d).' % [varName, value, def.maxValue])
		return before
	if varName in vars and value == before: return before
	vars[varName] = value
	if value == before: return value
	debugVar('%s: %s = %s' % [playerName, varName, value])
	varChanged.emit(varName, value)
	return value

## As variáveis que vão ao cliente do dono (as que não são só do servidor),
## todas, com o padrão.
func clientVars() -> Dictionary[String, Variant]:
	return _varsOf([Registry.VarScope.OWNER, Registry.VarScope.PUBLIC])

## As que os outros jogadores também veem.
func publicVars() -> Dictionary[String, Variant]:
	return _varsOf([Registry.VarScope.PUBLIC])

func _varsOf(scopes: Array[Registry.VarScope]) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	for varName in Registry.playerVars:
		var def := Registry.playerVars[varName]
		if def.scope in scopes: out[varName] = vars.get(varName, def.defaultValue)
	return out

func _varDef(varName: String, caller: String) -> Registry.VarDef:
	var def := Registry.varDef(varName)
	if not def: _error('%s: a variável %s não foi declarada (Registry.declareVar).' % [caller, varName])
	return def

## setlook do eAthena: muda uma parte da aparência (Look.HAIR, Look.HAIR_COLOR),
## pela variável dela (PlayerSession.LOOK_VARS). Negativo é erro e não muda.
## Quem vê o valor (a cor que não existe, por exemplo) é o cliente.
func setLook(type: Look, value: int) -> void:
	if type not in PlayerSession.LOOK_VARS:
		_error('setLook: a parte %s não existe.' % type)
		return
	setVar(PlayerSession.LOOK_VARS[type], value)

## getlook do eAthena: o valor de uma parte da aparência.
func getLook(type: Look) -> int:
	if type not in PlayerSession.LOOK_VARS:
		_error('getLook: a parte %s não existe.' % type)
		return 0
	return getVar(PlayerSession.LOOK_VARS[type])

# --- Efeitos ------------------------------------------------------------------
# O gdMana só guarda o efeito, o valor e o tempo. O que cada um faz (o bônus,
# o veneno) ainda não existe: ver docs/planejamento.md.

## sc_start do eAthena: o efeito por `ms` milissegundos, com o `value` (o val1).
## Se ele já está ativo com um valor maior, não muda (como lá); senão, recomeça
## com o tempo e o valor novos. O morto não recebe efeito (como no Hercules).
## Devolve se começou.
##   player.scStart(Effect.atkPot, 90000, 60)
func scStart(effect: int, ms: int, value := 0) -> bool:
	var eName := _effectName(effect, 'scStart')
	if not eName: return false
	if ms <= 0:
		_error('scStart: duração de %d ms (%s).' % [ms, eName])
		return false
	if isDead():
		debugVar('%s está morto: %s ignorado.' % [playerName, eName])
		return false
	if effect in effects and effects[effect] > value:
		debugVar('%s: %s %d já está ativo, %d ignorado.' % [playerName, eName, effects[effect], value])
		return false
	effects[effect] = value
	effectEnds[effect] = Time.get_ticks_msec() + ms
	debugVar('%s: %s %d por %d ms' % [playerName, eName, value, ms])
	effectStarted.emit(effect, value, ms)
	return true

## sc_end do eAthena: acaba com o efeito. Devolve se ele estava ativo.
func scEnd(effect: int) -> bool:
	if not _effectName(effect, 'scEnd') or effect not in effects: return false
	_endEffect(effect)
	return true

## Acaba com todos os efeitos (o status_change_clear do eAthena, que a morte chama).
func endAllEffects() -> void:
	for effect: int in effects.keys(): _endEffect(effect)

## sc_check do eAthena: se o efeito está ativo.
func scCheck(effect: int) -> bool:
	return _effectName(effect, 'scCheck') != '' and effect in effects

## O valor do efeito (0 = não está ativo; o getstatus(x, 1) do Hercules).
func effectValue(effect: int) -> int:
	if not _effectName(effect, 'effectValue'): return 0
	return effects.get(effect, 0)

## Os ms que faltam do efeito (0 = não está ativo; o getstatus(x, 5) do Hercules).
func effectTimeLeft(effect: int) -> int:
	if not _effectName(effect, 'effectTimeLeft') or effect not in effectEnds: return 0
	return maxi(effectEnds[effect] - Time.get_ticks_msec(), 0)

func _endEffect(effect: int) -> void:
	effects.erase(effect)
	effectEnds.erase(effect)
	debugVar('%s: %s acabou' % [playerName, Registry.effectName(effect)])
	effectEnded.emit(effect)

## Acaba com os efeitos cujo tempo passou (no _process do PlayerServer).
func _effectTick(now: int) -> void:
	if effectEnds.is_empty(): return
	for effect: int in effectEnds.keys():
		if now >= effectEnds[effect]: _endEffect(effect)

## Nome do efeito no enum do jogo ('' e erro se não existe).
func _effectName(effect: Variant, caller: String) -> String:
	var eName := Registry.effectName(effect)
	if not eName:
		var hint := ' (Registry.effects vazio: o jogo precisa chamar Registry.setupEffects())' if Registry.effects.is_empty() else ''
		_error('%s: efeito %s não existe em Registry.effects.%s' % [caller, effect, hint])
	return eName

# --- Salvar e carregar ------------------------------------------------------
# Cada camada acrescenta os valores dela (super). O que não está aqui (vida
# máxima, status calculado, temp, cópias dos NPCs) não se salva.

## O que se salva do jogador (ver PlayerStore): as quests e as variáveis pelo nome, as skills,
## os itens e o equipamento pelo id, e os efeitos pelo id, com o tempo que falta
## ([ms, valor], como o sc_data do Hercules: fora do jogo, o tempo não corre).
func toData() -> Dictionary:
	var now := Time.get_ticks_msec()
	var effectData := {}
	for effect in effects:
		effectData[effect] = [maxi(effectEnds[effect] - now, 0), effects[effect]]
	return {version = PlayerStore.VERSION, name = playerName, sex = sex, lang = lang,
		hp = hp, sp = sp, vars = vars.duplicate(),
		quests = quests.duplicate(), questTimes = questTimes.duplicate(), questTexts = questTexts.duplicate(),
		skills = skills.duplicate(), items = items.duplicate(), equipment = equipment.duplicate(),
		effects = effectData}

## Põe no jogador os dados do toData(), antes de ele entrar no mapa (o _ready
## recalcula o status). O que falta nos dados fica como está. Devolve false se
## os dados não servem (o jogador fica como estava).
func fromData(data: Dictionary) -> bool:
	if is_inside_tree():
		_error('fromData: %s já está no mapa: carregue antes do add_child.' % name)
		return false
	if int(data.get('version', 0)) > PlayerStore.VERSION:
		_error('fromData: os dados de %s são da versão %s, e este servidor lê até a %d.' % [
			data.get('name'), data.get('version'), PlayerStore.VERSION])
		return false
	playerName = data.get('name', playerName)
	sex = int(data.get('sex', sex)) as Sex
	lang = data.get('lang', lang)
	hp = data.get('hp', hp)
	sp = data.get('sp', sp)
	vars.clear()
	for varName: String in data.get('vars', {}):
		var value: Variant = data.vars[varName]
		var def := Registry.varDef(varName)
		# como a quest, a variável que saiu do jogo fica guardada, sem uso
		if not def: ManaLog.warning('fromData: %s tem a variável %s, que não foi declarada.' % [playerName, varName])
		elif typeof(value) != typeof(def.defaultValue):
			ManaLog.warning('fromData: %s tinha %s = %s, que não é %s: ficou de fora.' % [
				playerName, varName, value, type_string(typeof(def.defaultValue))])
			continue
		vars[varName] = value
	quests.clear()
	for qName: String in data.get('quests', {}):
		quests[qName] = int(data.quests[qName])
	questTimes.clear()
	for qName: String in data.get('questTimes', {}):
		questTimes[qName] = int(data.questTimes[qName])
	questTexts.clear()
	for qName: String in data.get('questTexts', {}):
		questTexts[qName] = str(data.questTexts[qName])
	effects.clear()
	effectEnds.clear()
	var now := Time.get_ticks_msec()
	for effect: int in data.get('effects', {}):
		var saved: Array = data.effects[effect]
		# o efeito que saiu do jogo acaba (diferente do item, ele não dura)
		if not Registry.effectName(effect):
			ManaLog.warning('fromData: %s tinha o efeito %d, que não existe: ficou de fora.' % [playerName, effect])
		elif int(saved[0]) > 0:
			effects[effect] = int(saved[1])
			effectEnds[effect] = now + int(saved[0])
	skills.clear()
	for skill: int in data.get('skills', {}):
		var level := int(data.skills[skill])
		if level <= 0: continue
		# como o item, a skill que saiu do jogo fica guardada, sem uso
		if not Registry.skillName(skill): ManaLog.warning('fromData: %s tem a skill %d, que não existe.' % [playerName, skill])
		# o máximo que baixou na tabela não tira o nível de quem já tinha
		elif Registry.skillMaxLevel(skill) and level > Registry.skillMaxLevel(skill):
			ManaLog.warning('fromData: %s tem %s %d, acima do máximo (%d).' % [playerName, Registry.skillName(skill), level, Registry.skillMaxLevel(skill)])
		skills[skill] = level
	items.clear()
	for item: int in data.get('items', {}):
		# o item que saiu do jogo fica guardado, sem uso
		if not Registry.itemName(item): ManaLog.warning('fromData: %s tem o item %d, que não existe.' % [playerName, item])
		items[item] = int(data.items[item])
	equipment.clear()
	for bit: int in data.get('equipment', {}):
		var item := int(data.equipment[bit])
		if item in items: equipment[bit] = item
		else: ManaLog.warning('fromData: %s tinha o item %d equipado sem tê-lo: ficou de fora.' % [playerName, item])
	return true

## Listagem de depuração (como db.listItems e map.listNpcs).
func listQuests() -> void:
	print('=== Quests de %s ===' % playerName)
	if quests.is_empty() and questTimes.is_empty() and questTexts.is_empty(): print('(nenhuma)')
	var names := quests.keys()
	for qName in questTimes.keys() + questTexts.keys():
		if qName not in names: names.append(qName)
	for qName: String in names:
		var value: String = str(quests[qName]) if qName in quests else '-'
		var time := ', tempo %s' % _timeText(questTimes[qName]) if qName in questTimes else ''
		var text := ', texto "%s"' % questTexts[qName].c_escape() if qName in questTexts else ''
		print_rich('[color=#a1ffe0]%s[/color]: %s%s%s' % [qName, value, time, text])
