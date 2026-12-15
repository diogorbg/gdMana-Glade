class_name WorldChannel extends RefCounted

## O que o jogador vê do mapa em que está: NPCs, monstros, itens no chão, os
## outros jogadores e os golpes. É o DialogChannel do mundo: o servidor (Map, PlayerServer) chama os
## show..., e a implementação mostra ou manda pela rede. O cliente local usa o
## WorldView. Este, sem implementação, não mostra nada (o jogador sem cliente,
## como os de teste). Ver docs/gdmana.md, "O que o cliente vê".
##   player.world = WorldView.new()

## O resultado de um golpe (o type e o dmg_lv do eAthena). Fica aqui, e não no
## Battle (servidor), porque o cliente também o lê.
enum Hit {
	NORMAL,
	CRITICAL, ## acerta sempre e ignora a defesa
	MISS,     ## dano 0
	DODGE,    ## a esquiva perfeita do jogador: dano 0
}

# --- para a implementação sobrescrever -----------------------------------
# Os dicionários são os do Map.npcList, Map.mobList, Map.floorItemList e
# Map.playerList.

## O jogador chegou ao tile [param cell] do mapa [param mapId] (ao trocar o
## canal, ou no warp, também no mesmo mapa): os NPCs do mapa e o que há perto dele
## agora. Esquece o mapa anterior. O que ele passa a ver andando vem nos show...
## [param instanceId] é a cópia do mapa ('' = a pública; Map.instanceId): o
## mesmo mapa em outra cópia tem outros seres.
func showMap(_mapId: String, _cell: Vector2i, _npcs: Array[Dictionary], _mobs: Array[Dictionary],
		_floorItems: Array[Dictionary], _players: Array[Dictionary], _instanceId := '') -> void: pass
## O servidor recusou o passo do jogador (PlayerServer.moveTo): ele volta ao tile
## [param cell] deste mapa (o clif_fixpos do eAthena).
func showFixPos(_cell: Vector2i) -> void: pass
## Um NPC foi ligado ou desligado.
func showNpc(_npcId: String, _enabled: bool) -> void: pass
## O NPC falou [param text] sobre a cabeça (o npctalk do eAthena).
func showNpcTalk(_npcId: String, _text: String) -> void: pass
## Um item caiu no chão, ou o jogador chegou perto dele.
func showFloorItem(_info: Dictionary) -> void: pass
## Um item saiu do chão (alguém pegou, ou sumiu), ou ficou longe.
func hideFloorItem(_floorId: int) -> void: pass
## Um monstro nasceu, renasceu ou chegou perto.
func showMob(_info: Dictionary) -> void: pass
## O caminho novo do monstro, a partir do próximo tile (com um só, ele para nele).
func showMobWalk(_mobId: int, _path: Array[Vector2i]) -> void: pass
func showMobDeath(_mobId: int) -> void: pass
## O monstro saiu de perto, vivo. Se voltar, vem outro showMob.
func hideMob(_mobId: int) -> void: pass
# Os outros jogadores vão pelo nome. O próprio só aparece nos golpes: o resto
# dele vem pela PlayerSession.
## Um jogador entrou no mapa, chegou perto ou foi levado (warp) a outro tile dele.
func showPlayer(_info: Dictionary) -> void: pass
## Um jogador saiu de perto, do mapa ou do jogo.
func hidePlayer(_playerName: String) -> void: pass
## O jogador entrou andando no tile [param cell]. Só o de quem não avisa o
## movimento em pixels (showPlayerMotion).
func showPlayerMove(_playerName: String, _cell: Vector2i) -> void: pass
## O jogador está em [param point] (pixels do mapa), anda a [param velocity]
## (pixels por segundo; zero = parado) e está virado para [param angle] (graus;
## 0 = direita, 90 = baixo). Vem quando algo disso muda, e de tempos em tempos
## enquanto ele anda. Só para o desenho.
func showPlayerMotion(_playerName: String, _point: Vector2, _velocity: Vector2, _angle: int) -> void: pass
## Uma variável pública dele mudou (Registry.VarScope; a aparência, entre elas).
func showPlayerVar(_playerName: String, _varName: String, _value: Variant) -> void: pass
## [param pos] são as posições do item (a soma dos bits de ItemRes.Loc).
func showPlayerEquip(_playerName: String, _item: int, _pos: int, _equipped: bool) -> void: pass
func showPlayerSit(_playerName: String, _sitting: bool) -> void: pass
func showPlayerDeath(_playerName: String) -> void: pass
## O morto voltou. O warp para o ponto de retorno, se houver, vem depois.
func showPlayerRespawn(_playerName: String) -> void: pass
## Ele tomou a forma do monstro [param mobClass] (0 = voltou à dele).
func showPlayerForm(_playerName: String, _mobClass: int) -> void: pass
## O jogador [param playerName] golpeou o monstro (dano 0 = não acertou).
## [param delay] é o tempo até o próximo golpe dele, em ms (o sdelay do clif_damage).
func showPlayerHit(_playerName: String, _mobId: int, _damage: int, _hit: Hit, _delay: int) -> void: pass
## O monstro golpeou o jogador [param playerName].
func showMobHit(_mobId: int, _playerName: String, _damage: int, _hit: Hit, _delay: int) -> void: pass
## O servo [param mobId] (o do mobList com master) golpeou o monstro [param targetId].
func showMobHitMob(_mobId: int, _targetId: int, _damage: int, _hit: Hit, _delay: int) -> void: pass
