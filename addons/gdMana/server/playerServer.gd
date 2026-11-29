class_name PlayerServer extends Node2D

## Fim de uma conversa, normal ou cancelada.
signal talkEnded(npc: ScriptRes, cancelled: bool)
## Quest alterada por setQuest/delQuest (null = não existia / apagada).
signal questChanged(questName: String, before: Variant, after: Variant)
## Item alterado por addItem/delItem/delItemAll/changeItems (0 = não tinha / acabou).
signal itemChanged(item: int, before: int, after: int)
## Item equipado ou desequipado (equip, unequip, nude, ou o delItem que tirou o
## último): `pos` são as posições que ele ocupa (ou ocupava), a soma dos bits
## de ItemRes.Loc. É a deixa do cliente para trocar o sprite.
signal equipChanged(item: int, pos: int, equipped: bool)
## O jogador foi levado (warp) ao tile `cell` do mapa `map`, que pode ser o
## mesmo de antes. É a deixa do cliente para trocar o mapa e pôr o jogador lá.
signal warped(map: Map, cell: Vector2i)
## O jogador morreu (takeDamage, ou heal até 0): a deixa do cliente para a
## ação dead e o aviso de morte, que pede o respawn().
signal died
## O jogador morto voltou (respawn), antes do warp para o ponto de retorno.
signal respawned
## O jogador subiu para o nível [param level] (o clif_misceffect do eAthena):
## a deixa do cliente para o efeito.
signal leveledUp(level: int)

## Os valores são os do Sex do Hercules (0 = feminino). Ver ScriptRes.g().
enum Sex { FEMALE, MALE }
## Os atributos do personagem (os params do eAthena: bStr, bAgi...), na ordem
## de lá. Ver readParam().
enum Param { STR, AGI, VIT, INT, DEX, LUK }

@export var playerName: String
@export var sex := Sex.FEMALE
## Idioma do jogador (locale da Godot, ex.: 'pt_BR'), como a variável Lang do
## Evol: é por ele que o l() e o lg() dos NPCs traduzem (ver ScriptLang).
## Vazio = o idioma em que os scripts foram escritos (inglês).
##   var lang := await requestLang()   # no NPC
##   if lang: player.lang = lang
@export var lang := ''
## Vida e mana. O máximo (maxHp, maxSp) sai do calcStatus(), e o que passa
## dele é cortado.
@export var hp: int = 100
@export var sp: int = 100

@export_group('Atributos')
## Nível do personagem (o BaseLevel do eAthena). Sobe com a exp (getExp, pela
## tabela do setupLevels), e o script ou a cena também podem mudar. Mudar
## recalcula o status.
@export_range(1, 255) var baseLevel := 1:
	set(value):
		baseLevel = value
		_statusChanged()
## Os atributos base (o status.str... do eAthena), sem os bônus. Começam em 5:
## lá, o personagem novo reparte 30 pontos, de 1 a 9 em cada. Mudar qualquer
## um recalcula o status. Ver readParam().
@export_range(1, 99) var strength := 5:
	set(value):
		strength = value
		_statusChanged()
@export_range(1, 99) var agility := 5:
	set(value):
		agility = value
		_statusChanged()
@export_range(1, 99) var vitality := 5:
	set(value):
		vitality = value
		_statusChanged()
@export_range(1, 99) var intelligence := 5:
	set(value):
		intelligence = value
		_statusChanged()
@export_range(1, 99) var dexterity := 5:
	set(value):
		dexterity = value
		_statusChanged()
@export_range(1, 99) var luck := 5:
	set(value):
		luck = value
		_statusChanged()
## A exp do nível e a da profissão (o BaseExp e o JobExp do eAthena). Ver getExp().
@export var baseExp := 0
@export var jobExp := 0
## Os pontos para subir os atributos (o StatusPoint do eAthena): cada nível
## novo dá (nível + 14) / 4. Ver statusUp().
@export var statusPoint := 0
@export_group('')

# O status calculado (o pc_calcstatus do eAthena, ver calcStatus()): sai do
# nível, dos atributos e do equipamento. Não mude direto, porque o próximo
# calcStatus() desfaz. Os nomes são os da map_session_data de lá.

## Vida e mana máximas.
var maxHp := 1
var maxSp := 1
## Ataque do equipamento (o watk): a soma do ItemRes.atk das armas e roupas.
var watk := 0
## Ataque dos atributos (o base_atk): força + (força / 10)² + destreza / 5 +
## sorte / 5. Com arco, a força e a destreza trocam de papel.
var baseAtk := 1
## Defesa do equipamento (o def: a soma do ItemRes.def) e a da vitalidade (o def2).
var def := 0
var def2 := 1
## Acerto (o hit: destreza + nível) e esquiva (o flee: agilidade + nível).
var hit := 1
var flee := 1
## Esquiva perfeita (o flee2: sorte + 10), em décimos de %.
var flee2 := 10
## Chance de crítico (o critical: sorte × 3 + 10, mais destreza × 1,5 sem
## arco), em décimos de %. No golpe, o eAthena tira a sorte dela de novo
## (o battle_get_critical).
var critical := 10
## Alcance do ataque, em tiles (o attackrange: o ItemRes.range da arma, e no
## mínimo 1).
var attackRange := 1
## O tipo da arma na mão (o status.weapon: o ItemRes.view dela; 0 = sem arma).
var weaponType := 0
## Velocidade de ataque (o aspd), em ms: o tempo do golpe (amotion) e metade
## do tempo entre dois golpes (adelay, o battle_get_adelay).
var aspd := 0
var amotion := 0
var adelay := 0
## Quanto tempo o golpe recebido segura o jogador (o dmotion), em ms.
var dmotion := 0
## O ataque da flecha equipada (o arrow_atk: o ItemRes.atk dela), que só conta
## com arco. O acerto, o crítico e o alcance da flecha (arrow_hit, arrow_cri,
## arrow_range) vêm do equipScript, que ainda não roda (no TMW-BR, as flechas
## não têm script).
var arrowAtk := 0
## A vida e a mana que voltam sozinhas a cada vez (o nhealhp e o nhealsp; ver
## _naturalHeal()).
var nhealHp := 1
var nhealSp := 1

## Tile onde o jogador está no mapa (o x, y do eAthena). Quem anda é o
## cliente: ele avisa cada tile novo com moveTo(). O warp muda direto.
@export var cell := Vector2i.ZERO
## O ponto de retorno (o save_point do eAthena): o mapa (o nome do nó Map) e
## o tile para onde o jogador volta no respawn() e no warp('SavePoint'). Muda
## pelo savePoint(). Vazio = o respawn deixa o jogador onde está.
@export var saveMap := ''
@export var saveCell := Vector2i.ZERO
## Até quando (Time.get_ticks_msec()) os monstros ignoram o jogador: o
## invincible_timer do eAthena, de INVINCIBLE_TIME ao entrar no jogo e ao
## chegar pelo warp (e pelo respawn). Acaba antes se ele anda (moveTo), usa um
## item ou ataca (quem ataca chama o endInvincible()). Ver isInvincible().
var invincibleUntil := 0
## O NPC (npcId) em cuja área de toque o jogador está e que já rodou o
## _onTouch: o areanpc_id do eAthena ('' = nenhum).
var _touchedNpc := ''
## Quando (Time.get_ticks_msec()) o jogador entrou no último tile andando (o
## moveTo): é por ele que o servidor sabe se ele está andando (_isWalking()).
var _movedAt := -WALK_STEP * 2
## A vida que volta sozinha: o tempo parado acumulado (o hp_sub), o da mana (o
## sp_sub) e a hora da última conta (ver _process).
var _hpSub := 0
var _spSub := 0
var _healTick := 0

## Valor de cada quest, pelo nome no enum de quests do jogo (Registry.quests).
var quests: Dictionary[String, int] = {}
## Hora guardada em cada quest (segundos Unix), pelo nome, como o tempo do
## getq/setq do Evol. Fica à parte do valor: mudar um não mexe no outro.
var questTimes: Dictionary[String, int] = {}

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
## NPC (recurso do mapa) com quem está conversando. null = livre.
var currentNpc: ScriptRes
## A cópia de cada NPC deste jogador, pelo recurso original. É o jogador (um
## Node) quem guarda as cópias: quando ele sai da árvore (desconexão, fim da
## tela dividida), as cópias são liberadas junto. Dura entre conversas (as
## variáveis comuns do script, como as .@vars do eAthena).
var copies: Dictionary[ScriptRes, ScriptRes] = {}

func _ready() -> void:
	if not playerName: playerName = name
	calcStatus()
	# como o clif_parse_LoadEndAck: o jogador que acabou de entrar não é atacado
	_setInvincible()
	_healTick = Time.get_ticks_msec()

## O pc_natural_heal do eAthena: a cada NATURAL_HEAL_INTERVAL, a vida e a mana
## que voltam sozinhas, pelo tempo que passou desde a última vez.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _healTick >= NATURAL_HEAL_INTERVAL:
		_naturalHeal(now - _healTick)
		_healTick = now

## Conversa com um NPC do mapa e espera ela terminar. `npcId` é o nome do nó
## ScriptNode (não o `name` do ScriptRes, que é o mostrado).
## Devolve false se a conversa nem começou (já conversando, NPC inexistente).
func talkNpc(npcId: String) -> bool:
	var npc := _mapNpc(npcId)
	if not npc: return false
	return await _talk(npc, 0)

## Usa um item do inventário e espera terminar (o pc_useitem do eAthena).
## Se o jogo deu um script ao item (ItemUse.setup), roda o _onUse dele, e
## gastar o item é papel do script. Senão, roda os comandos do ItemRes.useScript
## e gasta um. Devolve false se não usou: o jogador não tem o item, o item não
## se usa, o jogador está conversando ou morto, ou o useScript tem erro. Usar
## acaba a invencibilidade (como o clif_parse_UseItem).
func useItem(item: int) -> bool:
	if not _canUseItem(item): return false
	endInvincible()
	var npc := ItemUse.scriptOf(item)
	if npc: return await _talk(npc, item)
	return ItemUse.run(self, item)

## Roda uma conversa com um jogador simulado, que responde sozinho a partir
## de `choices` (índices das opções mostradas, em ordem), e espera ela
## terminar. Devolve o canal, com `transcript`, `ok` e `error`.
##   var sim := await p1.simulate('npcNarrator', [0, 2, 1])
func simulate(npcId: String, choices: Array = [], delay := 0.0) -> SimulatedChannel:
	return await _simulate(npcId, 0, choices, delay)

## Como simulate(), mas usando um item (useItem). Num item de useScript, não
## há conversa: o transcript tem só as mudanças de itens e quests.
##   var sim := await p1.simulateItem(Item.croconut, [0, 1])
func simulateItem(item: int, choices: Array = [], delay := 0.0) -> SimulatedChannel:
	return await _simulate('', item, choices, delay)

## Como simulate(), mas pelo toque na área do NPC (touchNpc: roda o _onTouch).
##   var sim := await p1.simulateTouch('regras')
func simulateTouch(npcId: String, choices: Array = [], delay := 0.0) -> SimulatedChannel:
	return await _simulate(npcId, 0, choices, delay, true)

func _simulate(npcId: String, item: int, choices: Array, delay: float, touched := false) -> SimulatedChannel:
	var sim := SimulatedChannel.new(choices)
	sim.delay = delay
	# trocar o canal no meio de uma conversa a quebraria
	if currentNpc:
		sim.finish(false)
		return sim
	var previous := channel
	channel = sim
	questChanged.connect(sim.noteQuest)
	itemChanged.connect(sim.noteItem)
	equipChanged.connect(sim.noteEquip)
	warped.connect(sim.noteWarp)
	sim.failed.connect(cancelTalk)
	var started: bool
	if item: started = await useItem(item)
	elif touched: started = await touchNpc(npcId)
	else: started = await talkNpc(npcId)
	questChanged.disconnect(sim.noteQuest)
	itemChanged.disconnect(sim.noteItem)
	equipChanged.disconnect(sim.noteEquip)
	warped.disconnect(sim.noteWarp)
	channel = previous
	sim.finish(started)
	return sim

## Encerra a conversa atual sem rodar o resto do script do NPC
## (desconexão, saída do mapa, AFK...).
## Descarta a cópia do NPC deste jogador: ao liberar um objeto, a Godot
## cancela os awaits pendentes dele sem retomá-los. As variáveis dessa cópia
## se perdem, e a próxima conversa começa com uma cópia nova (_onStart de novo).
func cancelTalk() -> void:
	if not currentNpc: return
	var _npc := currentNpc
	var copyId := _copyId(_npc)
	copies.erase(_npc) # libera a cópia: a Godot cancela os awaits dela
	channel.cancel() # depois de liberar: o resto do script do NPC não roda
	if is_instance_id_valid(copyId):
		# algo (ex.: um lambda guardado) segura a cópia: o script dela acorda,
		# mas fica preso em _stopIfCancelled() sem rodar mais nada
		push_warning("%s: a cópia de '%s' ainda está referenciada e não foi liberada." % [name, _npc.name])
	endTalk(_npc, true)

## O NPC `npcId` do mapa do jogador (null se não existe ou está desligado).
func _mapNpc(npcId: String) -> ScriptRes:
	var map := get_parent() as Map
	var _npc := map.getNpc(npcId) if map else null
	if not _npc:
		_error("NPC '%s' não existe no mapa." % npcId)
		return null
	# não é erro: o cliente pode clicar no NPC no instante em que ele some
	if not map.isNpcEnabled(npcId):
		debugVar("'%s' está desligado: conversa de %s ignorada." % [npcId, playerName])
		return null
	return _npc

## Conversa com `_npc` (o recurso original). `item` = o item usado (roda o
## _onUse), ou 0 (roda o _onTalk, ou o _onTouch se `touched`).
func _talk(_npc: ScriptRes, item: int, touched := false) -> bool:
	if currentNpc:
		debugVar("%s já está conversando com '%s': '%s' ignorado." % [playerName, currentNpc.name, _npc.name])
		return false
	currentNpc = _npc
	channel.reset()
	channel.begin()
	_start(_npc, item, touched)
	if currentNpc == _npc:
		await talkEnded
	return true

## Funções separadas e sem await: assim nenhuma corrotina do jogador segura a
## cópia do NPC, e cancelTalk consegue liberá-la.
func _start(npc: ScriptRes, item: int, touched: bool) -> void:
	var copy := copyOf(npc)
	# o script de item não é de um mapa: a cópia fica no mapa do jogador
	if item: copy.map = get_parent() as Map
	@warning_ignore("missing_await") # termina chamando endTalk()
	copy.converse(self, item, touched)

## A cópia deste jogador para o NPC original `npc` (criada na primeira vez).
func copyOf(npc: ScriptRes) -> ScriptRes:
	if npc not in copies: copies[npc] = npc.createCopy()
	return copies[npc]

## Esquece as cópias de todos os NPCs (ex.: ao trocar de mapa). Encerra antes
## a conversa atual, se houver. A próxima conversa roda _onStart de novo.
func forgetCopies() -> void:
	cancelTalk()
	copies.clear()

func _copyId(npc: ScriptRes) -> int:
	return copies[npc].get_instance_id() if npc in copies else 0

## Chamado pela cópia do NPC quando a conversa acaba (ou por cancelTalk).
func endTalk(npc: ScriptRes, cancelled := false) -> void:
	if currentNpc != npc: return
	currentNpc = null
	channel.end()
	talkEnded.emit(npc, cancelled)

func debugVar(s: Variant) -> void: print_rich('[color=#a1ffe0]%s[/color]' % s)

## push_error com o arquivo e a linha do script do NPC que chamou.
func _error(msg: String) -> void:
	var where := ScriptRes.scriptLocation()
	push_error('%s: %s%s' % [name, msg, '\n    em ' + where if where else ''])

## Listagens de depuração (como db.listItems e map.listNpcs).
func listCopies() -> void:
	for _npc in copies:
		print("| %s: '%s'" % [name, _npc.name])

func listQuests() -> void:
	print('=== Quests de %s ===' % playerName)
	if quests.is_empty() and questTimes.is_empty(): print('(nenhuma)')
	var names := quests.keys()
	for qName in questTimes:
		if qName not in quests: names.append(qName)
	for qName: String in names:
		var value: String = str(quests[qName]) if qName in quests else '-'
		var time := ', tempo %s' % _timeText(questTimes[qName]) if qName in questTimes else ''
		print_rich('[color=#a1ffe0]%s[/color]: %s%s' % [qName, value, time])

func listItems() -> void:
	print('=== Itens de %s ===' % playerName)
	if items.is_empty(): print('(nenhum)')
	for id in items:
		var item := Registry.getItem(id)
		print_rich('[color=#a1ffe0][%d.%s][/color] x%d: %s%s' % [id, Registry.itemName(id),
			items[id], tr(item.name) if item else '?', ' (equipado)' if isEquipped(id) else ''])

# --- Vida e mana ----------------------------------------------------------
# Funções do personagem ficam só aqui, sem atalho no ScriptRes: o NPC chama
# player.heal(...). Serão muitas, e o ScriptRes não precisa repetir todas.

## heal do eAthena (o pc_heal): soma `hpAmount` à vida e `spAmount` à mana
## (negativo tira), sem passar do máximo nem de 0. A vida que chega a 0 mata
## (como lá). O morto não é curado: quem o traz de volta é o respawn().
func heal(hpAmount: int, spAmount := 0) -> void:
	if isDead():
		debugVar('%s está morto: heal ignorado.' % playerName)
		return
	var hpBefore := hp
	var spBefore := sp
	hp = clampi(hp + hpAmount, 0, maxHp)
	sp = clampi(sp + spAmount, 0, maxSp)
	debugVar('hp %d -> %d/%d, sp %d -> %d/%d' % [hpBefore, hp, maxHp, spBefore, sp, maxSp])
	if hp == 0: _die()

## percentheal do eAthena: como heal(), em porcentagem do máximo
## (100 = enche, -50 = tira metade).
func percentHeal(hpPercent: int, spPercent := 0) -> void:
	heal(int(maxHp * hpPercent / 100.0), int(maxSp * spPercent / 100.0))

## Sem vida (o ispcdead do Evol).
func isDead() -> bool: return hp <= 0

## Do battle_athena.conf do TMW-BR: o death_penalty_type 1 tira, de quem morre
## do nível 20 em diante, death_penalty_base / 10000 da exp do próximo nível
## (50%). E o player_invincible_time, em ms.
const DEATH_PENALTY_LEVEL := 20
const DEATH_PENALTY_BASE := 5000
const INVINCIBLE_TIME := 5000

## O pc_damage do eAthena: o golpe de um monstro (ou de outro jogador) tira
## `amount` da vida. Sem vida, o jogador morre (sinal died), e quem tem o nível
## DEATH_PENALTY_LEVEL ou mais perde exp. O morto não leva dano.
## Diferente de lá, não para o jogador: quem anda é o cliente.
func takeDamage(amount: int) -> void:
	if isDead() or amount <= 0: return
	hp -= amount
	if hp <= 0: _die()

## A parte da morte do pc_damage.
func _die() -> void:
	hp = 0
	if baseLevel >= DEATH_PENALTY_LEVEL:
		var before := baseExp
		# como no C, a conta é em double e corta para inteiro
		baseExp = maxi(int(baseExp - nextBaseExp() * DEATH_PENALTY_BASE / 10000.0), 0)
		debugVar('%s: exp %d -> %d (penalidade da morte)' % [playerName, before, baseExp])
	debugVar('%s morreu.' % playerName)
	died.emit()

## O "reviver" do aviso de morte do cliente (o clif_parse_Restart do eAthena):
## o jogador morto volta com metade da vida (a regra do Novice, com o
## restart_hp_rate 0 do TMW-BR) e a mana que tinha, e vai para o ponto de
## retorno (saveMap, saveCell; sem ele, fica onde está). Devolve false se ele
## não está morto (ou se o mapa do ponto não está carregado: aí ele revive onde está).
func respawn() -> bool:
	if not isDead():
		debugVar('%s não está morto: respawn ignorado.' % playerName)
		return false
	@warning_ignore("integer_division")
	hp = maxi(maxHp / 2, 1)
	debugVar('%s reviveu (hp %d/%d).' % [playerName, hp, maxHp])
	respawned.emit()
	if saveMap and warp(saveMap, saveCell.x, saveCell.y):
		return true
	_setInvincible()
	return not saveMap

## savepoint do eAthena: guarda o ponto de retorno (saveMap, saveCell), o
## tile (x, y) do mapa `mapId` (o nome do nó Map). Como lá, não confere se o
## mapa existe: quem confere é o warp, na hora de voltar.
func savePoint(mapId: String, x: int, y: int) -> void:
	saveMap = mapId
	saveCell = Vector2i(x, y)
	debugVar('%s: ponto de retorno %s (%d, %d)' % [playerName, mapId, x, y])

## Se os monstros ignoram o jogador agora (ver invincibleUntil).
func isInvincible() -> bool:
	return Time.get_ticks_msec() < invincibleUntil

## Acaba a invencibilidade (o pc_delinvincibletimer): o jogador andou, usou
## um item ou atacou.
func endInvincible() -> void:
	invincibleUntil = 0

func _setInvincible() -> void:
	invincibleUntil = Time.get_ticks_msec() + INVINCIBLE_TIME

## A vida e a mana que voltam com o tempo (o natural_heal do eAthena), em ms:
## a conta roda a cada NATURAL_HEAL_INTERVAL (o do map.h), e, do
## battle_athena.conf do TMW-BR, a vida volta a cada NATURAL_HEAL_HP_INTERVAL
## parado, e a mana, a cada NATURAL_HEAL_SP_INTERVAL (andando também).
const NATURAL_HEAL_INTERVAL := 500
const NATURAL_HEAL_HP_INTERVAL := 6000
const NATURAL_HEAL_SP_INTERVAL := 8000
## O passo do jogador, em ms por tile (o DEFAULT_WALK_SPEED do eAthena). Quem
## anda é o cliente, então o servidor só sabe do passo pelo moveTo: o jogador
## está andando se entrou num tile há menos de 2 passos (o da diagonal é 1,4).
const WALK_STEP := 150

## O pc_natural_heal_sub do eAthena, a cada NATURAL_HEAL_INTERVAL (o [param diff]
## é o tempo desde a última vez, em ms): o tempo parado se acumula (o hp_sub),
## e cada NATURAL_HEAL_HP_INTERVAL dele devolve nhealHp de vida. Andar zera a
## conta da vida (o walktimer), mas não a da mana, que devolve nhealSp a cada
## NATURAL_HEAL_SP_INTERVAL. Com a vida (ou a mana) cheia, a conta dela zera.
## Morto, nada volta. Ainda não há o peso (o natural_heal_weight_rate: lá, com
## metade do peso máximo, nada volta), sentar (que dobra) nem os estados.
func _naturalHeal(diff: int) -> void:
	if isDead():
		_hpSub = 0
		_spSub = 0
		return
	if hp >= maxHp or _isWalking():
		_hpSub = 0
	else:
		_hpSub += diff
		while _hpSub >= NATURAL_HEAL_HP_INTERVAL:
			_hpSub -= NATURAL_HEAL_HP_INTERVAL
			if hp + nhealHp <= maxHp:
				hp += nhealHp
			else:
				hp = maxHp
				_hpSub = 0
	if sp >= maxSp:
		_spSub = 0
	else:
		_spSub += diff
		while _spSub >= NATURAL_HEAL_SP_INTERVAL:
			_spSub -= NATURAL_HEAL_SP_INTERVAL
			if sp + nhealSp <= maxSp:
				sp += nhealSp
			else:
				sp = maxSp
				_spSub = 0

## Se o jogador está andando (o walktimer do eAthena), pelo último moveTo.
func _isWalking() -> bool:
	return Time.get_ticks_msec() - _movedAt < WALK_STEP * 2

# --- Atributos e status ---------------------------------------------------

## Os dados da classe do personagem, do job_db1.txt do TMW-BR: a classe 0
## (Novice), a única do TMW. O hp_coefficient (0) entra no _hpSigma().
const JOB_HP_COEFFICIENT := 0
const JOB_HP_COEFFICIENT2 := 500
const JOB_SP_COEFFICIENT := 100
## A velocidade de ataque base (o aspd_base), em ms, por tipo de arma (o
## ItemRes.view: 0 = sem arma, 1 = adaga, 3 = espada de duas mãos, 11 = arco...).
const JOB_ASPD_BASE: Array[int] = [650, 700, 750, 600, 2000, 2000, 800, 2000, 700, 700, 650, 900, 2000, 2000, 2000, 2000, 2000]
## Do battle_athena.conf do TMW-BR: max_hp, max_sp e max_aspd (190 lá, que o
## servidor guarda como 2000 - 190 × 10 = 100 ms, o golpe mais rápido).
const MAX_HP := 32500
const MAX_SP := 32500
const MIN_ASPD := 100

## readparam do eAthena, para os atributos: o valor base, sem os bônus (como lá).
##   if player.readParam(Param.STR) >= 90: ...
func readParam(param: Param) -> int:
	match param:
		Param.STR: return strength
		Param.AGI: return agility
		Param.VIT: return vitality
		Param.INT: return intelligence
		Param.DEX: return dexterity
		Param.LUK: return luck
	_error('readParam: %s não é um PlayerServer.Param.' % param)
	return 0

## O maior valor de um atributo base (o max_parameter do battle_athena.conf).
const MAX_PARAMETER := 99

## A exp que cada nível pede para o próximo (o exp.txt do eAthena, a coluna
## do Novice): o índice é o nível - 1, e 0 = o último nível. Vazia (o jogo não
## chamou o setupLevels), ninguém sobe de nível.
static var expTable := PackedInt64Array()
## Os pontos de atributo de cada nível (o statpoint.txt; índice = nível - 1),
## que o resetStatus() devolve.
static var statPointTable := PackedInt32Array()

## O pc_readdb e o pc_statpointdb do eAthena: lê as tabelas de nível do jogo,
## nos formatos de lá. [param expTxt] tem 14 números por linha (a 1ª coluna é
## a do Novice), e [param statPointTxt], um por linha. O jogo chama uma vez, ao
## iniciar (como o Registry.setup).
##   PlayerServer.setupLevels('res://db/exp.txt', 'res://db/statpoint.txt')
static func setupLevels(expTxt: String, statPointTxt: String) -> void:
	expTable.clear()
	for line in _readLines(expTxt):
		var fields := line.split(',')
		if line.begins_with('//') or fields.size() != 14: continue
		expTable.append(int(fields[0]))
	statPointTable.clear()
	for line in _readLines(statPointTxt):
		statPointTable.append(int(line))

static func _readLines(path: String) -> PackedStringArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error('PlayerServer.setupLevels: arquivo não encontrado: %s' % path)
		return PackedStringArray()
	return file.get_as_text().replace('\r', '').split('\n', false)

## A exp que falta acumular no nível atual para subir (o pc_nextbaseexp, o
## readparam(NextBaseExp)). 0 = o último nível (ou sem tabela).
func nextBaseExp() -> int:
	if baseLevel < 1 or baseLevel > expTable.size(): return 0
	return expTable[baseLevel - 1]

## A do nível seguinte (o pc_nextbaseafter).
func _nextBaseAfter() -> int:
	if baseLevel < 1 or baseLevel >= expTable.size(): return 0
	return expTable[baseLevel]

## getexp do eAthena (o pc_gainexp): soma [param base] à exp do nível e
## [param job] à da profissão (o monstro morto dá as duas), e sobe quantos
## níveis a exp alcançar (o pc_checkbaselevelup). Como o multi_level_up do
## TMW-BR é "no", a exp que chegaria à do nível seguinte perde 10% até não
## chegar mais (a conta de lá, que compara a exp acumulada com a do nível
## seguinte). O jogador morto não ganha nada.
## A profissão não tem nível: o TMW-BR o usa para os pontos de habilidade, que
## não existem aqui.
func getExp(base: int, job := 0) -> void:
	if isDead():
		return
	var antes := baseExp
	var after := _nextBaseAfter()
	while base > 0 and after > 0 and baseExp + base >= after and baseExp <= nextBaseExp():
		base = int(base * 0.9)
	baseExp = maxi(baseExp + base, 0)
	jobExp = maxi(jobExp + job, 0)
	debugVar('%s: exp %d -> %d, exp de profissão +%d' % [playerName, antes, baseExp, job])
	while _checkBaseLevelUp(): pass

## O pc_checkbaselevelup: com a exp do nível, sobe um: a exp dele sai, o
## jogador ganha os pontos de atributo, a vida e a mana enchem e o cliente
## recebe o leveledUp. Devolve se subiu.
func _checkBaseLevelUp() -> bool:
	var next := nextBaseExp()
	if next <= 0 or baseExp < next: return false
	baseExp -= next
	baseLevel += 1 # o setter recalcula o status
	@warning_ignore("integer_division")
	statusPoint += (baseLevel + 14) / 4
	hp = maxHp
	sp = maxSp
	debugVar('%s subiu para o nível %d (%d pontos de atributo)' % [playerName, baseLevel, statusPoint])
	leveledUp.emit(baseLevel)
	return true

## Quantos pontos (statusPoint) o próximo +1 em `param` custa (o
## pc_need_status_point): (valor + 9) / 10 + 1, ou seja, 2 do 1 ao 10, 3 do 11 ao 20...
func statusUpCost(param: Param) -> int:
	@warning_ignore("integer_division")
	return (readParam(param) + 9) / 10 + 1

## statusup do eAthena (o pc_statusup): sobe 1 no atributo `param`, pagando o
## statusUpCost() com os statusPoint. Devolve false se faltam pontos ou se o
## atributo já está em MAX_PARAMETER. Recalcula o status.
##   player.statusUp(Param.VIT)
func statusUp(param: Param) -> bool:
	var value := readParam(param)
	var cost := statusUpCost(param)
	if cost > statusPoint or value >= MAX_PARAMETER:
		debugVar('%s: statusUp de %s ignorado (custa %d, tem %d pontos; valor %d)' % [
			playerName, Param.find_key(param), cost, statusPoint, value])
		return false
	statusPoint -= cost
	_setParam(param, value + 1)
	debugVar('%s: %s %d -> %d (%d pontos restantes)' % [playerName, Param.find_key(param), value, value + 1, statusPoint])
	return true

## resetstatus do eAthena (o pc_resetstate): os atributos voltam a 1, e os
## pontos passam a ser os do nível no statpoint.txt (statPointTable; sem ele,
## ficam como estão).
func resetStatus() -> void:
	if baseLevel <= statPointTable.size():
		statusPoint = statPointTable[baseLevel - 1]
	for param: Param in Param.values():
		_setParam(param, 1)
	debugVar('%s: atributos zerados (%d pontos)' % [playerName, statusPoint])

func _setParam(param: Param, value: int) -> void:
	match param:
		Param.STR: strength = value
		Param.AGI: agility = value
		Param.VIT: vitality = value
		Param.INT: intelligence = value
		Param.DEX: dexterity = value
		Param.LUK: luck = value

## Algum atributo mudou: recalcula, se o jogador já está pronto (na carga da
## cena, quem calcula é o _ready, depois de todos os valores).
func _statusChanged() -> void:
	if is_node_ready(): calcStatus()

@warning_ignore_start("integer_division")
## pc_calcstatus do eAthena do TMW-BR: recalcula o status (maxHp, watk, hit,
## aspd...) pelo nível, pelos atributos e pelo equipamento. Roda sozinho no
## _ready, ao mudar um atributo ou o nível e ao equipar ou tirar um item.
## As contas são as de lá, só do caminho que o TMW-BR percorre: sem
## habilidades, sem estados (veneno, bênção...), sem refino e sem cartas.
## Ainda faltam os bônus do equipScript (os atributos são só os base, e a
## flecha só tem o ataque) e a magia (matk, mdef).
func calcStatus() -> void:
	# o equipamento: cada item conta uma vez (a arma de duas mãos ocupa duas
	# posições), e a flecha fica de fora (ela soma ao arrowAtk)
	watk = 0
	def = 0
	attackRange = 0
	arrowAtk = 0
	for item in _equippedItems():
		var res := Registry.getItem(item)
		if not res: continue
		if res.loc & ItemRes.Loc.ARROW:
			arrowAtk += res.atk
			continue
		def += res.def
		if res.type == ItemRes.Type.WEAPON:
			watk += res.atk
			attackRange += res.range
		elif res.type == ItemRes.Type.ARMOR:
			watk += res.atk
	def = maxi(def, 0)
	attackRange = maxi(attackRange, 1)
	var weapon := Registry.getItem(equipment.get(ItemRes.Loc.WEAPON, 0))
	weaponType = weapon.view if weapon else 0

	# com arco (11), instrumento (13) e chicote (14), a força e a destreza trocam
	var str_ := strength
	var dex_ := dexterity
	critical = 0
	if weaponType in [11, 13, 14]:
		str_ = dexterity
		dex_ = strength
	else:
		critical += (dex_ * 3) >> 1
	var dstr := str_ / 10
	baseAtk = maxi(str_ + dstr * dstr + dex_ / 5 + luck / 5, 1)
	hit = maxi(dexterity + baseLevel, 1)
	flee = maxi(agility + baseLevel, 1)
	def2 = maxi(vitality, 1)
	flee2 = maxi(luck + 10, 10)
	critical = maxi(critical + luck * 3 + 10, 10)

	# o tipo de arma acima de 16 é de duas armas, uma em cada mão: o TMW-BR não tem
	var aspdBase: int = JOB_ASPD_BASE[weaponType] if weaponType < JOB_ASPD_BASE.size() else JOB_ASPD_BASE[0]
	aspd = maxi(aspdBase - (agility * 4 + dexterity) * aspdBase / 1000, MIN_ASPD)
	amotion = aspd
	adelay = aspd * 2
	dmotion = maxi(800 - agility * 4, 400)

	maxHp = clampi((3500 + baseLevel * JOB_HP_COEFFICIENT2 + _hpSigma(baseLevel)) / 100 * (100 + vitality) / 100, 1, MAX_HP)
	maxSp = (JOB_SP_COEFFICIENT * baseLevel + 1000) / 100 * (100 + intelligence) / 100
	# assim mesmo no original: a mana negativa também vira o máximo
	if maxSp < 0 or maxSp > MAX_SP: maxSp = MAX_SP
	hp = mini(hp, maxHp)
	sp = mini(sp, maxSp)
	# o que volta sozinho a cada vez (o _naturalHeal)
	nhealHp = 1 + vitality / 5 + maxHp / 200
	nhealSp = 1 + intelligence / 6 + maxSp / 100
	if intelligence >= 120: nhealSp += ((intelligence - 120) >> 1) + 4

## O hp_sigma_val do eAthena (o pc_calc_sigma) no nível `level`: a vida que a
## classe ganha por nível, arredondada para baixo em centenas a cada nível.
static func _hpSigma(level: int) -> int:
	var k := 0
	for j in range(2, level + 1):
		k += JOB_HP_COEFFICIENT * j + 50
		k -= k % 100
	return k
@warning_ignore_restore("integer_division")

## O status calculado, para depuração.
func listStatus() -> void:
	print_rich('[color=#a1ffe0]%s: nível %d (exp %d/%d, profissão %d) · for %d agi %d vit %d int %d des %d sor %d (%d pontos)[/color]' % [
		playerName, baseLevel, baseExp, nextBaseExp(), jobExp, strength, agility, vitality, intelligence, dexterity, luck, statusPoint])
	print_rich('[color=#a1ffe0]  hp %d/%d (+%d) · sp %d/%d (+%d) · atk %d + %d (flecha %d) · def %d + %d · hit %d · flee %d (%d) · crítico %d · alcance %d · arma %d · aspd %d · dmotion %d[/color]' % [
		hp, maxHp, nhealHp, sp, maxSp, nhealSp, baseAtk, watk, arrowAtk, def, def2, hit, flee, flee2, critical, attackRange, weaponType, aspd, dmotion])

## Atalhos para conferir o sex (no eAthena, Sex == 0 / Sex == 1).
func isFemale() -> bool: return sex == Sex.FEMALE
func isMale() -> bool: return sex == Sex.MALE

# --- Posição e warp -------------------------------------------------------

## O jogador entrou andando no tile `to` (no eAthena, cada passo do pc_walk),
## e o servidor vê o que ele toca ali (Map.touchAt), como o npc_touch_areanpc:
## - um warp (WarpNode): vai para o destino dele, a cada entrada no tile;
## - um NPC com área de toque (ScriptNode.touchSize): roda o _onTouch() dele,
##   uma vez por entrada na área (andar dentro dela não repete; sair dela, ou
##   entrar na de outro NPC, rearma).
## Conversando, não toca em nada. Chegar num tile pelo warp não conta: quem
## cai em cima de um warp ou de uma área só a toca depois de andar.
## Andar acaba a invencibilidade (como o clif_parse_WalkToXY).
func moveTo(to: Vector2i) -> void:
	if to == cell: return
	cell = to
	_movedAt = Time.get_ticks_msec()
	endInvincible()
	var map := get_parent() as Map
	var node := map.touchAt(to) if map else null
	if not node:
		_touchedNpc = ''
		return
	if currentNpc: return
	if node is WarpNode:
		var warpNode := node as WarpNode
		# não é erro do script: o mapa de destino só não está neste servidor
		if not map.getMap(warpNode.destMap):
			debugVar("warp '%s': o mapa '%s' não está carregado." % [warpNode.name, warpNode.destMap])
			return
		warp(warpNode.destMap, warpNode.destCell.x, warpNode.destCell.y)
	elif node.name != _touchedNpc:
		_touchedNpc = node.name
		@warning_ignore("missing_await") # quem anda não espera o script
		touchNpc(node.name)

## Roda o _onTouch() do NPC `npcId` do mapa e espera terminar, como se o
## jogador tivesse entrado na área dele (o moveTo chama sozinho; útil em teste).
## Devolve false se não rodou (já conversando, NPC inexistente ou desligado).
func touchNpc(npcId: String) -> bool:
	var npc := _mapNpc(npcId)
	if not npc: return false
	return await _talk(npc, 0, true)

## warp do eAthena: leva o jogador ao tile (x, y) do mapa `mapId` (o nome do
## nó Map, ex.: '007-4'), que pode ser o atual. Os mapas carregados são os
## irmãos do mapa do jogador (Map.getMap). Devolve false se o mapa não está
## carregado (o jogador fica onde está).
##
## Como no eAthena, o script continua depois do warp, e a conversa também:
## a próxima fala aparece no mapa novo. Trocando de mapa, as cópias dos outros
## NPCs são esquecidas (a próxima conversa com eles roda _onStart de novo).
## O mapa "SavePoint" (ou "Save") leva ao ponto de retorno (saveMap, saveCell;
## o x e o y são ignorados). O "Random" do eAthena ainda não existe.
## Quem chega fica invencível por INVINCIBLE_TIME (ver invincibleUntil).
func warp(mapId: String, x: int, y: int) -> bool:
	if mapId in ['SavePoint', 'Save']:
		if not saveMap:
			_error('warp: %s não tem ponto de retorno (saveMap).' % playerName)
			return false
		return warp(saveMap, saveCell.x, saveCell.y)
	var from := get_parent() as Map
	var to := from.getMap(mapId) if from else null
	if not to:
		_error("warp: o mapa '%s' não está carregado." % mapId)
		return false
	if to != from:
		_forgetOtherCopies()
		_touchedNpc = ''
		reparent(to, false)
	cell = Vector2i(x, y)
	# o clif_parse_LoadEndAck, quando o cliente termina de carregar o mapa
	_setInvincible()
	# a próxima pausa do script não é repetida: o jogador viu o warp
	if currentNpc and currentNpc in copies: copies[currentNpc]._markShown()
	warped.emit(to, cell)
	return true

## Esquece as cópias dos NPCs, menos a da conversa atual (ver warp).
func _forgetOtherCopies() -> void:
	for npc in copies.keys():
		if npc != currentNpc: copies.erase(npc)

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

## Apaga o valor e o tempo da quest.
func delQuest(quest: int) -> void:
	var qName := _questName(quest, 'delQuest')
	if not qName: return
	questTimes.erase(qName)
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

# --- Inventário (trazido de npc.txt) --------------------------------------

## Quantos `item` o jogador tem (countitem do eAthena).
func countItem(item: int) -> int:
	if not _validItem(item, 'countItem'): return 0
	var amount: int = items.get(item, 0)
	debugVar('%s -> %d' % [_itemKey(item), amount])
	return amount

## Se o jogador tem pelo menos `amount` (> 0) de `item`. Atalho nosso para
## countitem(x) >= amount.
func hasItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'hasItem'): return false
	if amount <= 0:
		_error('hasItem: a quantidade deve ser positiva (%s >= %d).' % [_itemKey(item), amount])
		return false
	var has: int = items.get(item, 0)
	debugVar('%s >= %d ... %s' % [_itemKey(item), amount, 'sim' if has >= amount else 'não (tem %d)' % has])
	return has >= amount

## Dá `amount` (> 0) de `item` ao jogador (getitem do eAthena).
func addItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'addItem'): return false
	if amount <= 0:
		_error('addItem: a quantidade deve ser positiva (%s += %d).' % [_itemKey(item), amount])
		return false
	_changeItem(item, amount)
	return true

## Tira `amount` (> 0) de `item` do jogador (delitem do eAthena). Se ele não tem
## o bastante, não tira nada e devolve false: confira antes com countItem.
func delItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'delItem'): return false
	if amount <= 0:
		_error('delItem: a quantidade deve ser positiva (%s -= %d).' % [_itemKey(item), amount])
		return false
	var has: int = items.get(item, 0)
	if has < amount:
		_error('delItem: itens insuficientes (%s: tem %d, -= %d).' % [_itemKey(item), has, amount])
		return false
	_changeItem(item, -amount)
	return true

## Tira todos os `item` do jogador. Devolve quantos foram tirados. Atalho
## nosso: no eAthena são dois comandos, delitem(x, countitem(x)).
func delItemAll(item: int) -> int:
	if not _validItem(item, 'delItemAll'): return 0
	var has: int = items.get(item, 0)
	if has > 0: _changeItem(item, -has)
	else: debugVar('%s -> 0' % _itemKey(item))
	return has

## Confere se a troca de changeItems(take, give) pode ser feita: se o jogador
## tem os itens de `take`. Não muda nada. Recebe os mesmos argumentos de
## changeItems (`give` ainda não é conferido: não há limite de itens).
## Formato inválido (item inexistente, quantidade não inteira ou <= 0) é erro.
func checkItems(take: Dictionary, give := {}) -> bool:
	return _checkItems(take, give, 'checkItems')

func _checkItems(take: Dictionary, give: Dictionary, caller: String) -> bool:
	if not _validAmounts(take, caller, 'take') or not _validAmounts(give, caller, 'give'):
		return false
	var ok := true
	for item in take:
		var amount: int = take[item]
		var has: int = items.get(item, 0)
		debugVar('%s -= %d ... %s' % [_itemKey(item), amount, 'ok' if has >= amount else 'falha (tem %d)' % has])
		if has < amount: ok = false
	return ok

## Troca atômica: tira os itens de `take` e dá os de `give` ({Item.x: quantidade},
## sempre positiva), ou não faz nada se o jogador não tem os de `take`.
## Como em addItem/delItem, o sentido vem do parâmetro e não do sinal: uma
## quantidade negativa numa variável não inverte a troca, é erro.
##   changeItems({Item.gold: 50}, {Item.croconut: 1})
func changeItems(take: Dictionary, give := {}) -> bool:
	if not _checkItems(take, give, 'changeItems'): return false
	# a conferência garante que as remoções cabem (limite de itens: não conferido)
	for item in take: _changeItem(item, -take[item])
	for item in give: _changeItem(item, give[item])
	return true

## Itens existem e quantidades são inteiras e positivas.
func _validAmounts(amounts: Dictionary, caller: String, param: String) -> bool:
	for item in amounts:
		if not _validItem(item, caller): return false
		var amount: Variant = amounts[item]
		if amount is not int or amount <= 0:
			_error('%s: quantidade de %s em %s deve ser um inteiro positivo (veio %s).' % [caller, _itemKey(item), param, amount])
			return false
	return true

func _changeItem(item: int, delta: int) -> void:
	var before: int = items.get(item, 0)
	var after := before + delta
	if after > 0: items[item] = after
	else:
		items.erase(item)
		# como o pc_delitem: o último item sai do corpo antes de sair do inventário
		if isEquipped(item): _unequip(item)
	debugVar('%s %s= %d -> %d' % [_itemKey(item), '+' if delta > 0 else '-', absi(delta), after])
	itemChanged.emit(item, before, after)

## O jogador pode usar `item` agora? Não ter o item ou estar conversando não
## é erro do script (o cliente pode pedir qualquer coisa a qualquer hora).
func _canUseItem(item: int) -> bool:
	if not _validItem(item, 'useItem'): return false
	if not ItemUse.canUse(item):
		_error('useItem: %s não se usa (não tem script no ItemUse.setup nem ItemRes.useScript).' % _itemKey(item))
		return false
	if items.get(item, 0) <= 0:
		debugVar('%s não tem %s: uso ignorado.' % [playerName, _itemKey(item)])
		return false
	if isDead():
		debugVar('%s está morto: uso de %s ignorado.' % [playerName, _itemKey(item)])
		return false
	if currentNpc:
		debugVar("%s está conversando com '%s': uso de %s ignorado." % [playerName, currentNpc.name, _itemKey(item)])
		return false
	return true

# --- Equipamento ----------------------------------------------------------
# Como no eAthena, o pedido do cliente (equipar, tirar) é ignorado durante a
# conversa e com o jogador morto (o clif_parse_EquipItem). O NPC tira o
# equipamento pelo nude(), que não confere nada.

## pc_equipitem do eAthena: equipa `item`, que o jogador precisa ter, nas
## posições do ItemRes.loc dele. O que estava nelas sai antes (a arma de duas
## mãos tira o escudo, e o escudo tira a arma de duas mãos). Devolve se o item
## ficou equipado (já estar equipado conta). Não equipa, sem erro: sem o item,
## com o gênero do item diferente do jogador, abaixo do nível mínimo dele
## (ItemRes.lvl, como o pc_isequip), conversando ou morto. O item que não se
## equipa (loc 0) é erro. Depois, recalcula o status (calcStatus).
## Ainda não roda o equipScript.
func equip(item: int) -> bool:
	if not _validItem(item, 'equip'): return false
	var res := Registry.getItem(item)
	if not res.loc:
		_error('equip: %s não se equipa (loc 0).' % _itemKey(item))
		return false
	if not _canChangeEquip(item, 'equip'): return false
	if items.get(item, 0) <= 0:
		debugVar('%s não tem %s: equip ignorado.' % [playerName, _itemKey(item)])
		return false
	# 2 = os dois (os outros são os valores de Sex)
	if res.gender != 2 and res.gender != sex:
		debugVar('%s não é para %s (gênero %d): equip ignorado.' % [_itemKey(item), playerName, res.gender])
		return false
	if res.lvl > 0 and baseLevel < res.lvl:
		debugVar('%s pede o nível %d (%s tem %d): equip ignorado.' % [_itemKey(item), res.lvl, playerName, baseLevel])
		return false
	if isEquipped(item):
		debugVar('%s já está equipado.' % _itemKey(item))
		return true
	for bit in _locBits(res.loc):
		if bit in equipment: _unequip(equipment[bit])
	for bit in _locBits(res.loc):
		equipment[bit] = item
	debugVar('%s equipou %s (loc %d)' % [playerName, _itemKey(item), res.loc])
	calcStatus()
	equipChanged.emit(item, res.loc, true)
	return true

## pc_unequipitem do eAthena (pelo item, e não pela posição no inventário):
## tira `item` do corpo, que continua no inventário. Devolve false se não
## tirou: não estava equipado, ou o jogador está conversando ou morto.
func unequip(item: int) -> bool:
	if not _validItem(item, 'unequip'): return false
	if not isEquipped(item):
		debugVar('%s não está equipado: unequip ignorado.' % _itemKey(item))
		return false
	if not _canChangeEquip(item, 'unequip'): return false
	_unequip(item)
	return true

## nude do eAthena: tira todo o equipamento. Para o NPC: não confere a
## conversa nem a vida.
func nude() -> void:
	for item in _equippedItems():
		_unequip(item)

## getequipid do eAthena: o item equipado na posição `loc` (um valor de
## ItemRes.Loc), ou 0 se ela está vazia (o eAthena devolve -1). O equip_hand1
## de lá é Loc.WEAPON, e o equip_hand2, Loc.SHIELD.
##   if player.getEquipId(Loc.WEAPON) == Item.setzer: ...
func getEquipId(loc: int) -> int:
	if loc not in ItemRes.Loc.values():
		_error('getEquipId: %d não é uma posição de ItemRes.Loc.' % loc)
		return 0
	var item: int = equipment.get(loc, 0)
	debugVar('equip %s -> %s' % [ItemRes.Loc.find_key(loc), _itemKey(item) if item else 'nada'])
	return item

## isequipped do Hercules (com um item só): se `item` está equipado.
func isEquipped(item: int) -> bool:
	return item in equipment.values()

## Os itens equipados, sem repetir (a arma de duas mãos ocupa duas posições).
func _equippedItems() -> Array[int]:
	var out: Array[int] = []
	for bit in equipment:
		if equipment[bit] not in out: out.append(equipment[bit])
	return out

func _unequip(item: int) -> void:
	var pos := 0
	for bit in equipment.keys():
		if equipment[bit] == item:
			pos |= bit
			equipment.erase(bit)
	debugVar('%s tirou %s (loc %d)' % [playerName, _itemKey(item), pos])
	calcStatus()
	equipChanged.emit(item, pos, false)

## O pedido de equipar ou tirar pode ser atendido agora? Não é erro do script.
func _canChangeEquip(item: int, caller: String) -> bool:
	if currentNpc:
		debugVar("%s está conversando com '%s': %s de %s ignorado." % [playerName, currentNpc.name, caller, _itemKey(item)])
		return false
	if isDead():
		debugVar('%s está morto: %s de %s ignorado.' % [playerName, caller, _itemKey(item)])
		return false
	return true

## Os bits de ItemRes.Loc ligados em `loc`.
static func _locBits(loc: int) -> Array[int]:
	var out: Array[int] = []
	for bit: int in ItemRes.Loc.values():
		if loc & bit: out.append(bit)
	return out

func _validItem(item: Variant, caller: String) -> bool:
	if Registry.itemName(item): return true
	_error('%s: item %s não existe em Registry.items.%s' % [caller, item, Registry.setupHint()])
	return false

func _itemKey(item: int) -> String:
	return '[%d.%s]' % [item, Registry.itemName(item)]
