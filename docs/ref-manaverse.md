# Referência: o que usamos do ManaVerse

Tabela de consulta rápida: para cada regra do cliente que copiamos, onde ela está no ManaVerse. Assim dá para ir direto à função, sem procurar de novo.

**Onde está:** `~/.local/src/manaverse/src/` (só leitura), commit `b2d5a13` (06/11/2026). Os caminhos abaixo são relativos a essa pasta, e as linhas são as do começo da função (ou do trecho citado). Os dados do cliente (sprites, `items.xml`, `monsters.xml`, mapas) vêm do `themanaworld-br/tmwdata/`, e não do ManaVerse.

## Mapas (`addons/manaGlade/tmxMap.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| camada `collision*` vira física | `resources/mapreader.cpp:883` `MapReader::readLayer` (o prefixo em `:897`) | o nome que começa com "collision" |
| tipos de colisão (tile 1 = parede) | `resources/mapreader.cpp:559` `setTile` (os tipos em `:593`) | o id do tile no tileset de colisão: vazio, parede, ar... |
| camada `fringe*` com Y-sort | `resources/mapreader.cpp:896` (`isFringeLayer`) | o nome que começa com "fringe" |
| `y_sort_origin` da fringe (-meio tile) | `resources/map/maplayer.cpp:481` (`MapLayer::drawFringe`: antes da fileira y, os atores com `getSortPixelY() <= y * 32`); `being/being.cpp:2493` `Being::getOffset` (o `mY` já é o tile de destino no começo do passo) | parado no centro do tile, a mesma ordem: na frente da fileira dele, atrás da de baixo. Lá a troca é pelo pé (no começo do passo); aqui, pela origem (no meio), por causa do movimento livre (`docs/cliente-tmwBr.md`, "Ordem na fringe") |
| animação de tile | `resources/mapreader.cpp:1222` (`animation-frameN`/`animation-delayN`), `resources/map/map.cpp:1653` `Map::addAnimation` | o atraso em ticks de 10 ms |

## Sprites e tinta (`addons/manaGlade/tmwSprite.gd`, `dye.gdshader`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| leitura do XML do sprite | `resources/sprite/spritedef.cpp:328` `SpriteDef::loadAnimation` | ações, direções, quadros e `delay` |
| onde a animação para (`TmwSprite._process`, `_parse`) | `resources/sprite/animatedsprite.cpp` `AnimatedSprite::updateCurrentAnimation` (o quadro com `delay` 0 não passa) e `resources/sprite/spritedef.cpp:137` `SpriteDef::fixDeadAction` | o quadro sem tempo, e o último da `dead`. Falta o `<end>` voltar à `stand`: aqui, para no último quadro |
| `TmwSprite.frameRect` e o `FOOT_Y` | `resources/sprite/spritedef.cpp:372` (o deslocamento do quadro: `offsetX/Y` do quadro e do imageset, `- largura / 2 + 16` e `- altura + 32`), `being/being.cpp:3727` `Being::drawPlayer` (desenha em `mPixelX - 16`, `mPixelY - 32`) e `:1977` (`mPixelY` = `(mY + 1) * 32`, a borda de baixo do tile) | o quadro centrado em x, com a base na borda de baixo do tile (aqui, `FOOT_Y` abaixo da origem, que é o centro) |
| `<include>` | `resources/sprite/spritedef.cpp:488` `SpriteDef::includeSprite` | o caminho relativo à `graphics/sprites/`; o primeiro imageset e a primeira ação com um nome valem |
| tinta do `src` do imageset (`png|R`) | `resources/sprite/spritedef.cpp:252` e `resources/dye/dye.cpp:97` `Dye::instantiate` | as paletas vão, na ordem, para os canais pedidos |
| canais R, G, Y, B, M, C, W | `resources/dye/dye.cpp:43` `Dye::Dye` | as letras e a ordem (o S, o A e as paletas com nome, sem `#`, ficam de fora) |
| pintura do pixel (shader e `dyeImage`) | `resources/dye/dye.cpp:158` `Dye::normalDye` | o canal pelas componentes que estão no máximo, a intensidade pelo máximo |
| `paletteColor` | `resources/dye/dyepalette.cpp:152` `DyePalette::getColor`; leitura das cores em `:68` e `:125` | começa no preto; a cor k de N em 255 × k / N |
| o tempo do golpe (`TmwMob.attack`, `TmwAvatar.attack`) | `resources/sprite/animatedsprite.cpp:217` `AnimatedSprite::updateCurrentAnimation` (o `delay` de cada quadro, sem fator) e o `<end>` que volta à `stand` (`:208`); `being/being.cpp:1932` (ação `ATTACK` no `Being::logic`) | lá, o golpe anda no tempo do XML; o `mAttackSpeed` (o `ASPD`, `net/tmwa/playerhandler.cpp:476`) só decide quando o jogador local volta a andar pelo caminho. Aqui, também no tempo do XML, mas apertado quando não cabe no `adelay`; o jogador acerta o impacto com o servidor (`docs/cliente-tmwBr.md`), o que o ManaVerse não faz |
| a ação do golpe em `TmwAvatar.attack` (`TmwItems.Info.attackAction`) | `being/being.cpp:1607` (`BeingAction::ATTACK` no `Being::setAction`), `:1475` `Being::getWeaponAttackAction`; `resources/db/itemdb.cpp:330` e `resources/iteminfo.cpp:121` `ItemInfo::setAttackAction` | o `attack-action` da arma equipada (o `attack_bow` dos arcos), ou `attack` sem ele. Falta o `skyattack-`/`waterattack-`/`rideattack-action` (não há no TMW-BR) |

## Seres (`tmwBeing.gd`, `tmwMob.gd`, `tmwNpc.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `displayName` esconde o que vem depois de `#` | `being/being.cpp:1159` `Being::setName` | `name.substr(0, name.find('#'))` |
| na diagonal, olha para cima ou para baixo (`TmwMob._directionOf`) | `being/being.cpp:1713` `Being::setDirection` | — |
| `corpseTime` | `being/being.cpp:1996` (no `Being::logic`; o `removeDeadBeings` do tmwa) | `speed` × max(quadros da ação `dead`, 10) ms |
| o corpo é do cliente | idem | o servidor tira o monstro na hora; o cliente o mostra até o tempo acabar |
| o `TmwMob` morto sai da cena (`TmwWorld._showDeath`) | `actormanager.cpp:957` `ActorManager::logic` (o `delete actor` do `mDeleteActors`, `:1008`) | o ser morto é apagado; ao renascer, o servidor o manda de novo e o cliente cria outro |
| `TmwSpeech` (o `npcTalk` e o chat de perto) | `being/being.cpp:575` `Being::setSpeech`, as constantes em `:155` | 2 s + 30 ms por letra (o texto de 200 letras ou mais, 2 s), o texto sobre a cabeça (`TEXT_OVERHEAD`, `:2465`) | o balão (`NAME_IN_BUBBLE`), o corte em `mConfLineLim` e os links `[@@...]` |
| `TmwEmote` | `resources/db/emotedb.cpp:78` `EmoteDB::loadXmlFile`; `being/being.cpp:4892` `Being::setEmote`, `:2401` `drawEmotion` | o `emotes.xml` (`id`, `sprite`, `variant`, `time` em ticks de 10 ms, 500 sem ele) | o `effect` e o `particlefx`; lá, a altura é fixa (aqui, o alto dos sprites) |

## Item no chão (`addons/manaGlade/tmwFloorItem.gd`, `tmwControl.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `TmwFloorItem.place` | `being/flooritem.cpp:83` `FloorItem::postInit` (o `- 8` do tmwAthena em `:103`; a posição em `:108`), desenhado em `getActorX/Y` (`being/actorsprite.h:160`, a posição - 16 e - 32) pelo `FloorItem::draw` (`:204`) | o canto de cima do ícone no canto do tile, deslocado pelo `subx`/`suby` do servidor - 8 |
| a origem no alto do tile (`ICON_Y`) | `being/flooritem.cpp:114` (`mYDiff = 31`) e `being/actor.h:99` `getSortPixelY` | na ordem por Y, o item fica atrás dos seres do mesmo tile |
| o fantasma do que o cenário encobre (`TmwGhost`) | `resources/map/map.cpp:495` (no `Map::draw`; a opção `beingopacity`) | o desenho repetido por cima das camadas. Lá, com 30% de opacidade, opcional e em todos os seres; aqui, num padrão de pixels opacos, sempre, e também nas flechas |
| `TmwControl.Action.TAKE` (a até 1 tile) | `being/localplayer.cpp:514` `LocalPlayer::pickUp` (o 3x3 em `:521`) | perto, pega; longe, anda até o item e pega ao chegar |
| a ação `pickup` (`TmwControl._takeNear`) | `being/localplayer.cpp:1612` `LocalPlayer::pickUpItems`; a tecla em `input/inputactionmap.h:277` (`keyPickup`) | o item do tile do jogador; sem ele, um em volta. A tecla Z (o botão 1 do controle de lá vira o A daqui) |
| a vida estimada do `GladeMobMemory` | `being/being.cpp:823` (no `Being::takeDamage`) | o dano levado, e a vida máxima da classe por ele. Lá, vale o maior já visto; aqui, o menor até a morte. O resto das estimativas é nosso |
| ignorar o monstro (`GladeMobMemory.setIgnored`) | `actormanager.cpp:1953` `addIgnoreAttackMob`; pulado em `:1213`; salvo em `:2066` | a lista salva, que a mira pula. Lá, pelo nome, por servidor e por comando; aqui, pela classe, por personagem, e o botão direito também a pula |
| ignorar e calar o jogador (`GladePlayerMemory`) | `being/playerrelations.cpp:355` `setRelation` e `:329` `hasPermission`; conferido no chat em `net/tmwa/chatrecv.cpp:188` e `:401` | a lista salva, só do cliente, e as falas descartadas ao chegar. Lá, há outras relações (amigo, inimigo, o `DISREGARDED`, que só fala sobre a cabeça) e a troca também é recusada; o calar até sair do jogo é nosso |
| a ação `attack` (`TmwControl._aimAround`) | `actions/actions.cpp:915` `targetAttack` (`progs/manaverse/`); a tecla em `input/inputactionmap.h:119` (`keyTargetAttack`, o LCtrl) | o alvo marcado, senão o monstro vivo mais perto (lá, até 90 tiles; aqui, `AUTO_RADIUS`, e pela `_priority`). O X do controle é nosso |
| `TmwWorld._onPickedUp` e `_onPickupFailed` | `being/localplayer.cpp:972` e `:1011` (`addMessageToQueue` com o `PICKUP_INFO`), `gui/userpalette.cpp:245` (`0x28dc28`); as recusas em `:918` (o `Pickup` em `enums/being/pickup.h:31`) | o nome do item pego e as recusas traduzidas: "Item belongs to someone else.", "Inventory is full.", "Stack is too big." e "Item is too heavy." |

## Jogador (`addons/manaGlade/tmwAvatar.gd`, `tmwPlayer.gd` e `tmwOtherPlayer.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `LAYERS` (ordem de desenho) | `net/tmwa/sprite.h` (os `SPRITE_*`) | corpo, pés, pernas, torso, acessórios, cabelo, cabeça, capa, luvas, arma, escudo |
| corpo (`BODY`) e cabelo (`HAIR`) como itens negativos | `being/being.cpp:374` `Being::setSubtype` (raça = -100 - id) e `net/tmwa/beingrecv.cpp:150` (cabelo = -id) | o sprite do `racesprite`/`hairsprite` do `items.xml`; faltam a raça e o cabelo do personagem, e a cor pelo `hair.xml` |
| sprite do item por gênero | `resources/db/itemdb.cpp:966` `loadSpriteRef` | o `<sprite gender="...">` do `items.xml` |
| `TmwOtherPlayer` | `net/tmwa/beingrecv.cpp:236` `processPlayerUpdate1`, `:379` `processPlayerUpdate2` e `:518` `processPlayerMove` | a aparência, o equipamento e o andar dos outros. Lá, o pacote traz a origem e o destino, e o cliente acha o caminho; aqui, vêm o ponto, a velocidade e a direção (`setMotion`) ou um tile por vez (`stepTo`). Faltam o nível, a guilda e os estados |
| `TmwHpBar` (as barras de vida e de mana no pé) | `being/being.cpp:3993` `Being::drawPlayerSpriteAt` (o `showOwnHP`) e `:4318` `Being::drawHpBar`; as cores em `gui/userpalette.cpp:260` | as cores, a altura (4) e a mana 1 pixel abaixo da vida. Lá, 100 de largura, 6 acima da borda de baixo do tile (9 com a mana, que só aparece com `PLAYER_MATK` > 0), sempre e na ordem do sprite; aqui, 80, 2 acima, com 80% de opacidade, só em batalha e por cima dos seres. Faltam os ícones de status e o `hpBarOffsetX/Y` |
| `move_grid` (Alt) vira (`_gridVelocity`) | `progs/manaverse/actions/move.cpp:67` `moveUp` (e os outros: com o `EMOTE`, o `directUp` em `:200`); a tecla em `input/inputactionmap.h:868` (`keySmilie`, Alt esquerdo); `game.cpp:992` (com o `EMOTE`, não anda) | lá, Alt + direção só vira. Aqui, vira e, segurando, anda de tile em tile (o passo do ManaVerse); o Alt não abre os emotes |

## Dica do item (`addons/manaGlade/core/ui/gladeItemTip.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `GladeItemTip` | `gui/popups/itempopup.cpp:189` `ItemPopup::setItem` (as cores em `:421` `setLabelColor`, do tema `jewelry`) | o ícone, o nome na cor do tipo, a descrição, o efeito e o peso. Aqui, também o tipo, e sem o id, e nas listas fica ao lado da janela (lá, embaixo do mouse: `gui/widgets/popup.cpp:236` `Popup::position`); faltam o refino e as cartas |
| `TmwItems.fieldLines` (os números do item na dica) | `gui/popups/itempopup.cpp:379` `getOptionsString`; `resources/db/itemoptiondb.cpp` | as opções do item, com o texto e o `signed` do `itemfields.xml`. Lá, o servidor manda o id da opção, que o `itemoptions.xml` liga a um campo, e elas são de cada item; aqui, o nome do campo, e os números são do jogador. Lá, numa linha com "Options:" e " / "; aqui, uma por número, e o `{nome}` (só nosso) junta dois numa |
| o rodapé do `GladeInventory` | `gui/windows/inventorywindow.cpp:962` `updateWeight` e `:990` `slotsChanged` | o peso numa barra, com as cores do tema (`data/themes/pink/colors.xml:145`, azul, amarelo na metade e vermelho); os espaços em texto (lá, em barra), e o dinheiro junto |
| `GladeContent.items.categoryOf` e a `GladeCategoryTabs` (o inventário e a loja) | `resources/db/itemdb.cpp:459` (as tags `Usable`, `Unusable` e `Equipment`, pelo `type`); `gui/windows/inventorywindow.cpp:184` (o `mFilter`) | uma aba por categoria, depois da de todos. Aqui, também a das moedas (`coin`) e a dos itens de quest (`quest`); faltam as tags próprias do item (`tag`, `tag2`, `tag3`) e o filtro pelo nome |
| `GladeInventory.Sort` e o `_sortKey` | `gui/models/sortlistmodelinv.h:30` (as ordens), `gui/widgets/itemcontainer.cpp:68` (os `SortItem*Functor`) e `gui/windows/inventorywindow.cpp:440` `storeSortOrder` | as ordens, com o empate pelo nome, e a escolha salva. Lá, numa caixa de seleção, e a quantidade e o peso do menor para o maior (aqui, do maior); falta a ordem por id e, na loja, a ordenação (`gui/models/sortlistmodelbuy.h:31`) |
| `TmwItems._loadFields`, `_statsOf` e `effectLines` | `resources/db/itemfielddb.cpp:55` `loadFields`; `resources/db/itemdb.cpp:499` (`readItemStatsString`) e `:620` (`addStats`/`requireStats`) | os atributos do item viram texto pelo `itemfields.xml`, com o `signed`. Lá, separados por " / "; aqui, um por linha, na ordem do arquivo |

## Projétil (`addons/manaGlade/tmwMissile.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `TmwAvatar.attack(target, ...)` atira | `being/being.cpp:986` `Being::handleAttack` (o `fireMissile` da arma equipada em `:1002`) | o projétil do golpe do servidor (até no que errou). Lá, sai na deixa; aqui, no quadro do impacto, e o dano e a morte esperam ela chegar |
| `TmwMissile.fire` | `being/being.cpp:1401` `Being::fireMissile` | a partícula no pé de quem atira; o alvo é o pé do outro + `missile-z`; `setDestination(alvo, speed, 0)`, `setDieDistance`, `setLifetime` |
| `TmwItems.Info.missile*` | `resources/db/itemdb.cpp:371` e `resources/missileinfo.h` | `missile-particle`, `-z` 32, `-lifetime` 500, `-speed` 7, `-diedistance` 8 |
| `TmwMissile._step` | `particle/particle.cpp:130` `Particle::updateSelf` | passo de 10 ms; sem inércia (momentum 0), a velocidade aponta para o alvo com o tamanho `speed`; o `SIN45` no x da distância e no y/z do passo; some perto do alvo, no chão ou no fim do tempo |
| `TmwMissile._frameOf` | `particle/particle.cpp:277` (o `Rotational` do `Particle::update`) | o quadro pelo `atan2(vx, vy)`, uma fatia por quadro (aqui, depois do passo, e não antes) |
| `TmwMissile._draw` | `particle/imageparticle.cpp:55` `ImageParticle::draw` | centrada no ponto, `z` pixels acima (do pé: lá, o `fireMissile` sai do `mPixelX/Y` do ser, a borda de baixo do tile) |
| `TmwMissile._readEffect` | `particle/particle.cpp:411` `Particle::addEffect` | só o `<particle>` com `<rotation>` (o `position-x/y/z` e o `<sequence>`); sem `<animation>`, `<image>` e emissores |

## Partículas (`addons/manaGlade/tmwParticles.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `TmwParticles._step`, `_move` | `particle/particle.cpp:130` `Particle::updateSelf` e `:254` `Particle::update` | as contas do passo de 10 ms, a ordem delas e as mortes (tempo, chão, céu a 800, perto do centro). Falta o `deatheffect` |
| `TmwParticles._animate` | `resources/animation/simpleanimation.cpp` `SimpleAnimation::update` e o `Rotational` do `Particle::update` | o tempo de cada quadro (o sem `delay` para) e o quadro pela direção |
| `TmwParticles._emit`, `EMIT_EVERY` | `particle/particleemitter.cpp` `ParticleEmitter::createParticles`; `particleEmitterSkip` em `defaults.cpp:133` | quantas saem, a posição, a velocidade pelos dois ângulos, a cada 2 passos. O limite é nosso: 400 por efeito (lá, 3000 no total e 200 por imagem) |
| `TmwParticles.Prop`, `_readProp` | `particle/particleemitterprop.h` e `ParticleEmitter::readParticleEmitterProp` | o sorteio entre `min` e `max` e as ondas do `change-func` |
| `TmwParticles._read`, `_readEmitter` | `particle/particleengine.cpp` `ParticleEngine::addEffect` e o construtor do `ParticleEmitter` | o `SIN45` no y e no z, o +1 no `lifetime` e no `output`, o `randomnes`. Faltam o `subimage`, o `adjustEmitterSize` e a tinta do efeito |
| `TmwParticles._paint`, `eachVisible` | `particle/imageparticle.cpp:55` `ImageParticle::draw` | centrada no ponto, subindo com a altura, e o fade |
| `TmwWorld._addMapEffects` | `resources/mapreader.cpp:458` e `resources/map/map.cpp:1108` `Map::initializeParticleEffects` | o efeito no `x`, `y` do objeto |
| `TmwBeing._addEffects` | `being/actorsprite.cpp:418` (o `display.particles`) | o `particlefx` segue o ser |

## Textos no mapa (`addons/manaGlade/tmwSplashText.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `TmwSplashText.ofHit`, a cor de cada golpe | `being/being.cpp:670` `Being::takeDamage` (a escolha em `:690`–`:735`) | crítico, errou e acerto no monstro, para o jogador local |
| `COLOR_HIT`, `COLOR_CRITICAL`, `COLOR_MISS` | `gui/userpalette.cpp:360` (`HIT_LOCAL_PLAYER_MONSTER` `0x00ff00`), `:354` (`HIT_CRITICAL` `0xff0000`), `:372` (`HIT_LOCAL_PLAYER_MISS` `0x00ffa6`) | os valores padrão |
| `COLOR_PLAYER_HIT`, `COLOR_PLAYER_MISS` | `gui/userpalette.cpp:342` (`HIT_MONSTER_PLAYER` `0xff3232`), `:378` (`MISS` `0xffff00`); o crítico e o "desviou" (`AttackType::FLEE`) do monstro são o `HIT_CRITICAL` (`being/being.cpp:688`) | o golpe do monstro no jogador |
| "errou" / "desviou" | `being/being.cpp:801` (`_("dodge")` no `FLEE`, senão `_("miss")`) | o texto do dano 0 |
| `OFFSET`, 16 pixels acima do pé | `being/being.cpp:805` (`mPixelY - 16`) | — |
| sobe, cai, quica e some em 2 s | `particle/particleengine.cpp:279` `ParticleEngine::addTextSplashEffect`; a física em `particle/particle.cpp:130` `Particle::updateSelf` | a velocidade sorteada, a gravidade 0,1 e o passo de 10 ms |
| `TmwSplashText.rising` | `particle/particleengine.cpp:310` `ParticleEngine::addTextRiseFadeOutEffect` | a velocidade 0,5 para cima, a gravidade 0,0015, 3 s de vida e 1 s de fade. O `still` é o mesmo, parado (nosso) |
| a fila do `TmwWorld._notice` | `being/localplayer.cpp:300` (o `LocalPlayer::logic`) e `:1127` `addMessageToQueue` | um aviso a cada 30 passos (0,3 s), até 20 na fila, saindo de `mPixelY - 48` (o `OVER_HEAD`) |

| `TmwWorld._onExpGained` | `being/localplayer.cpp:1302` `LocalPlayer::attributeChanged` e `:1256` `addXpMessage` | o texto que sobe, no amarelo do `EXP_INFO`. Lá sai da diferença da exp, e não aparece no golpe que sobe de nível; o nosso vem do servidor (`expGained`). Falta a exp da profissão |

## Sentar (`addons/manaGlade/tmwControl.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `TmwControl.toggleSit` | `being/localplayer.cpp:766` `LocalPlayer::toggleSit` | senta parado e levanta. Lá a tecla é o S (nosso `move_down`), quem anda não senta, e quem está sentado não anda (`canMove`, `:2907`). Segurar a tecla para virar é nosso |

## Atributos (`addons/manaGlade/core/ui/gladeStats.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| a linha de cada atributo no `GladeStats` | `gui/widgets/attrs/changedisplay.cpp:40` `ChangeDisplay::ChangeDisplay` e `:61` `ChangeDisplay::update` | nome, valor, botão + e o custo ("Max" com custo 0); o + só com pontos que bastem. Falta o `quickStats` (vários cliques de uma vez, `:86`) e o desconto antes da resposta (de propósito) |

## Mini mapa (`addons/manaGlade/ui/tmwMinimap.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `TmwMinimap._textureOf` | `gui/windows/minimap.cpp:118` `Minimap::setMap` | a propriedade `minimap` e, sem ela, `graphics/minimaps/<id>.png`. Sem imagem, o ManaVerse esconde a janela; nós a montamos (`TmxMap.renderMinimap`). Falta o mapa das paredes (`showExtMinimaps`) |
| `TmwMinimap._origin`, `_pixelsPerTile` | `gui/windows/minimap.cpp:269` `Minimap::draw2` e `:219` | a rolagem com o jogador, presa às beiradas, e a escala da imagem. Faltam os pontos dos outros seres e do grupo |

## Chat (`addons/manaGlade/core/ui/gladeChat.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| as abas Geral e Depurador | `game.cpp:295` e `:300` (`localChatTab`, `debugChatTab`) | os nomes e o que vai em cada uma. Fechado, com as linhas e os botões, é nosso |
| a aba da conversa particular | `gui/windows/chatwindow.cpp:1117` `ChatWindow::addWhisper` | abre com a primeira mensagem |

## Janelas (`addons/manaGlade/tmwClient.gd`, `core/gladeWindowMemory.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| as teclas F do `TmwClient._unhandled_input` | `input/inputactionmap.h:597` a `:727` (`keyWindowHelp` a `keyWindowEmoteBar`) | F2, F3, F5, F6, F7, F8 e F9. A janela de debug (F10) é a nossa aba Depurador, no F12. Faltam F1, F4 e os emoticons (F12); o F11 (social) é a nossa tela cheia |
| `GladeWindowMemory` | `gui/widgets/window.cpp:1088` `Window::loadWindowState` e `saveWindowState` | a janela aberta ou fechada (`<nome>Visible`), para todos os personagens. Falta a posição (as nossas janelas são fixas) |

## Opções (`addons/manaGlade/core/ui/gladeOptions.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| `GladeOptions` | `gui/windows/setupwindow.cpp:68` (a janela) e `gui/widgets/tabs/setup_theme.cpp:119` e `:125` (`Font size` e `Npc font size`) | o tamanho das letras, com o dos NPCs à parte; a interface, a barra de atalhos e o chat separados são nossos. Faltam as outras abas |

## Morte do jogador (`addons/manaGlade/core/ui/gladeDeathNotice.gd`)

| Nosso código | ManaVerse | O que copiamos |
|---|---|---|
| o `GladeDeathNotice` com o Reviver | `gui/dialogsmanager.cpp:143` `DialogsManager::playerDeath` (um `OkDialog` com `_("Revive")`) | a frase sorteada e o botão |
| as frases | `data/perserver/default/deadmessages.xml` (o `DeadDB`) | algumas |
| `TmwMob.attack` | `resources/sprite/animatedsprite.cpp:217`, como no jogador | o golpe no tempo do XML (apertado se não cabe no `adelay`) |
