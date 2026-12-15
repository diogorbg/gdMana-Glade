extends RefCounted
class_name MapInstance
## Uma instância (o instance_create do Hercules): cópias de mapas só dela, cada
## uma com os próprios NPCs e monstros. Cada cópia é um Map irmão do público,
## chamado '<mapId>#<id>', que a guarda em Map.instance. Quem cria é o
## Map.createInstance. Ela é liberada quando a última cópia sai.

## O próximo id a tentar (ver _freeId).
static var _nextId := 1

## O Map.instanceId das cópias.
var id: String
## O nome dado pelo script. O dono não tem duas com o mesmo nome (Map.findInstance).
var name: String
## O playerName do dono ('' = sem dono, o IOT_NONE do Hercules).
var ownerName: String
var isDestroyed := false
## O pai dos mapas: o do público e das cópias.
var _maps: Node
## Um timer de uma volta antiga não destrói (ver setTimeout).
var _aliveTurn := 0
var _idleTurn := 0
var _idleSec := 0.0
var _idleRunning := false

@warning_ignore("shadowed_variable")
func _init(name: String, ownerName: String, maps: Node) -> void:
	self.name = name
	self.ownerName = ownerName
	_maps = maps
	id = _freeId(maps)

## Um id que nenhum mapa de [param maps] usa.
static func _freeId(maps: Node) -> String:
	var used := {}
	for node in maps.get_children():
		if node is Map and (node as Map).instanceId: used[(node as Map).instanceId] = true
	while str(_nextId) in used: _nextId += 1
	_nextId += 1
	return str(_nextId - 1)

## O id da cópia de [param mapId] (o instance_mapname do Hercules), para o warp
## de quem está fora: player.warp(inst.mapName('007-4'), x, y).
func mapName(mapId: String) -> String:
	return mapId + Map.INSTANCE_MARK + id

## As cópias que ainda estão carregadas.
func maps() -> Array[Map]:
	var out: Array[Map] = []
	if not is_instance_valid(_maps): return out
	for node in _maps.get_children():
		var m := node as Map
		if m and m.instance == self and not m.is_queued_for_deletion(): out.append(m)
	return out

## Os jogadores dentro dela, em todas as cópias.
func players() -> Array[PlayerServer]:
	var out: Array[PlayerServer] = []
	for m in maps(): out.append_array(m.players())
	return out

## instance_warpall do Hercules: leva todos de dentro ao tile (x, y) de
## [param mapId] (PlayerServer.warp: a cópia dela, se houver).
func warpAll(mapId: String, x: int, y: int) -> void:
	for p in players(): p.warp(mapId, x, y)

## instance_set_timeout do Hercules: ela acaba [param aliveSec] segundos depois
## (contados de agora), e também quando fica [param idleSec] segundos sem
## ninguém dentro. 0 = sem esse limite (o padrão). Chamar de novo troca os dois.
func setTimeout(aliveSec: float, idleSec: float) -> void:
	if isDestroyed: return
	_aliveTurn += 1
	if aliveSec > 0: _timer(aliveSec).timeout.connect(_onAliveTimeout.bind(_aliveTurn))
	_idleSec = idleSec
	_idleTurn += 1
	_idleRunning = false
	_checkIdle()

## Liga ou desliga o timer de vazia (o Map chama quando um jogador entra ou sai).
func _checkIdle() -> void:
	if isDestroyed or _idleSec <= 0: return
	var idle := players().is_empty()
	if idle == _idleRunning: return
	_idleRunning = idle
	_idleTurn += 1
	if idle: _timer(_idleSec).timeout.connect(_onIdleTimeout.bind(_idleTurn))

func _timer(sec: float) -> SceneTreeTimer:
	return _maps.get_tree().create_timer(sec)

func _onAliveTimeout(turn: int) -> void:
	if turn == _aliveTurn: destroy()

func _onIdleTimeout(turn: int) -> void:
	if turn == _idleTurn: destroy()

## instance_destroy do Hercules: quem está dentro vai ao ponto de retorno (sem
## ele, ao mapa público, no mesmo tile), a conversa com um NPC dela acaba e as
## cópias saem no fim do frame.
func destroy() -> void:
	if isDestroyed: return
	isDestroyed = true
	var copies := maps()
	for p in players():
		var from := p.get_parent() as Map
		# o script que chamou o destroy roda até a próxima pausa
		if p.currentNpc and p.currentNpc.map in copies: p.cancelTalk.call_deferred()
		if not (p.saveMap and p.warp('SavePoint', 0, 0)):
			p.warp(from.mapId + Map.INSTANCE_MARK, p.cell.x, p.cell.y)
	for m in copies: m.queue_free()
