# Referência: o que usamos do eAthena do TMW-BR

Tabela de consulta rápida: para cada coisa portada, onde está o original. Assim dá para ir direto à função, sem procurar de novo.

**Onde estão os originais** (clones só para leitura em `~/.local/src/`; a história dos repositórios está em `docs/TMW-BR.md`):

| Atalho | Caminho | Versão |
|---|---|---|
| `map/` | `tmw-br-dev/eathena/src/map/` (o servidor C do TMW-BR) | `6880640`, 02/02/2012 |
| `db/` | `themanaworld-br/eathena-data/db/` (`item_db.txt`, `mob_db.txt`, `job_db1.txt`, `exp.txt`) | 09/2013 |
| `conf/` | `themanaworld-br/eathena-data/conf/` (`battle_athena.conf`) | 09/2013 |
| `tmwa/` | `tmwa/src/map/` (tmwAthena atual, C++; o mesmo ramo do eAthena do TMW) | `552e58f`, 12/11/2026 |
| `tmwa-conf/` | `tmwa-server-data/world/map/conf/` (as magias do TMW, `magic-*.sex`) | `b645d401`, 17/09/2014 |

As linhas são as do começo da função. Os comandos de script (`mes`, `getitem`, `warp`...) não estão aqui: a tabela deles fica no `docs/comandos.md`, e os do Hercules/Evol, em `docs/COMANDOS_HERCULES.md`.

## Combate

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `Battle.playerAttack` (`addons/gdMana/server/battle.gd`) | `map/battle.c:2670` `battle_calc_pc_weapon_attack` | ataque normal: acerto, crítico, defesa, planta leva 1 | habilidades, cartas, refino |
| `Battle.mobAttack` | `map/battle.c:2013` `battle_calc_mob_weapon_attack` | ataque normal: força, crítico, defesa, acerto de 5% a 95%, esquiva perfeita do jogador (`:2605`) | habilidades, estados, cartas do jogador |
| `Battle.mobAttackMob` (o golpe do servo) | `map/battle.c:2013` `battle_calc_mob_weapon_attack`, com o alvo monstro | o mesmo golpe, com o `attrFix` do alvo (`:2601`), sem a esquiva perfeita (`enemy_perfect_flee: no`, `:2613`) e a planta leva 1 (`:2625`) | — |
| `Battle.penalty` (3 ou mais atacantes) | `map/battle.c:2097` (esquiva) e `:2438` (defesa) `agi_penaly_type`/`vit_penaly_type`; na conta do jogador, `:2766` e `:3561` | os dois do tipo 1 | — |
| `Map.attackersOf` (`PlayerCombat._othersOnMob`, o servo) / `Mob._othersOnPlayer` | `map/mob.c:3590` `mob_counttargeted`, `map/pc.c:430` `pc_counttargeted` (o `target_lv`, `ATK_*` em `map/map.h:569`) | pelo último golpe de cada atacante (`lastHit`) | o `AREA_SIZE` (todos do mapa contam) |
| `Battle.attrFix` | `map/battle.c:1592` `battle_attr_fix` + `db/attr_fix.txt` | só o ataque neutro (0) | os outros elementos |
| crítico no golpe | `map/battle.c:525` `battle_get_critical` | a sorte tirada de novo no golpe | — |
| `hit`, `flee`, `flee2` | `map/battle.c:449`, `:410`, `:488` `battle_get_hit/flee/flee2` | jogador e monstro, sem estados | — |
| `def2`, `baseAtk` | `map/battle.c:873`, `:563` `battle_get_def2/baseatk` | idem | — |
| `adelay`, `amotion`, `dmotion` | `map/battle.c:996`, `:1070`, `:1133` `battle_get_adelay/amotion/dmotion` | idem; `monster_max_aspd` em `:1063` | — |
| `Map.checkRange`, `Map.isPathClear` | `map/battle.c:5387` `battle_check_range` | o caminho "fácil" e, sem ele, o do tile vizinho (`:5424`), com o passo sem sinal de lá (o `tmwa/battle.cpp:2322` corrige) | — |
| flecha no dano (`Battle.playerAttack`) | `map/battle.c:2831` (`state.arrow_atk` com arco), crítico em `:2952`, golpe normal em `:3005` | o `arrow_atk` inteiro no crítico, sorteado no normal | `arrow_hit`, `arrow_cri`, `arrow_ele` (vêm do `equipScript`) |
| limites (`MAX_HP`, `MIN_ASPD`...) | `conf/battle_athena.conf`, lido em `map/battle.c:5449` `battle_config_read` | constantes no `PlayerServer`/`MobStatus` | — |

## Ataque do jogador

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `PlayerCombat.attack` (`addons/gdMana/server/playerCombat.gd`) | `map/pc.c:4978` `pc_attack` | ataque contínuo | — |
| `PlayerCombat._hit` (um golpe a cada `adelay`) | `map/pc.c:4829` `pc_attack_timer` | um tile a mais que o `attackRange` | — |
| `PlayerCombat.stopAttack` | `map/pc.c:5021` `pc_stopattack` | também ao pegar item (o `pc_takeitem`) | — |
| `PlayerCombat._useArrow` | `map/battle.c:4749` (`arrow_decrement`), `map/clif.c:2790` `clif_arrow_fail` | gasta uma por tiro, antes do dano; sem flecha não atira | — |
| `Map.playerHitMob`, `Map.mobHitPlayer` | `map/clif.c:3746` `clif_damage` | a deixa do cliente, com o `sdelay` (o `delay`) | o `ddelay` |

## Monstros

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `MobRes` (`addons/gdMana/shared/mobRes.gd`), `read`, `readRows`, `afterRead` | `db/mob_db.txt`, lido em `map/mob.c:4538` `mob_readdb` | as colunas que o `mob_readdb` lê; chance de drop nos limites | 5 colunas sem uso tiradas |
| `MobRes.generateExp` | `map/mob.c:263` `mob_gen_exp` | exp 0 no mob_db | — |
| `MobSpawnNode`, `Map._spawnMobs` | `map/npc.c:1933` `npc_parse_mob` | classe, quantidade, área, `delay1`/`delay2`, o evento (`npc` + `event`) | — |
| `Mob._spawn`, `_randomSpawnCell` (`addons/gdMana/server/mob.gd`) | `map/mob.c:1211` `mob_spawn` | tile sorteado na área; 1º passeio 5 s depois (`:1285`) | o 1º passeio é sorteado de 0 a 6 s |
| `MobStatus._init` (`addons/gdMana/server/mobStatus.gd`) | `map/mob.c:293` `mob_init` | mutações, vida cheia | — |
| `MobStatus._mutate` | `map/mob.c:188` `mob_mutate` (tabelas logo acima) | inclusive o `xpBonus` | — |
| `MobStatus._calc` | os `battle_get_*` da seção "Combate" | sem estados | — |
| `MobStatus._mrand` | `MRAND` (`rand() % n`) | com n = 0 dá 0 (lá divide por zero) | — |
| `Mob._process` (o passo), `_stepTime` | `map/mob.c:713` `mob_walk`, `:696` `calc_next_walk_step` | um tile por `speed` ms, 1,4 vez na diagonal | — |
| `Mob._setPath` | `map/mob.c:1117` `mob_walktoxy` (`change_walk_target`, `:1132`) | o caminho novo segue do fim do passo em curso | — |
| `Mob._randomWalk` | `map/mob.c:1884` `mob_randomwalk` (`tmwa/mob.cpp:1734`) | 3 a 6 s parado (`:1876`), até 12 tiles | — |
| `MapGrid.easyPath`, `canMove` | `map/path.c:271` `path_search` (o modo fácil), `:196` `can_move` | diagonal até alinhar, depois reto | — |
| `Mob.stopAtNextTile` | `map/mob.c:1359` `mob_stop_walking` (tipo 3 em `:2647`) | termina o passo e espera o `dmotion` | — |
| `MobRes.Mode.CAN_MOVE` | `map/mob.c:674` `mob_can_move` | bit do `mode` | — |
| `Mob.takeDamage` | `map/mob.c:2583` `mob_damage` | `dmglog` (`:2665`), `attacked_id` (`:2686`), o `canmove_tick` do `dmotion` (`mob_stop_walking` tipo 2, `:1392`) | — |
| `Mob._think` (a cada 100 ms) | `map/mob.c:1940` `mob_ai_sub_hard` (`MIN_MOBTHINKTIME` em `:34`) | revide (`:1999`), agressivo (`:2034`), perseguição (`:2090`), ataque (`:2167`), passeio | habilidades, lacaios, saque, ligação (bit 8) |
| `Mob._canSleep`, `wake` | `map/mob.c:2327` `mob_ai_sub_lazy` | quem ninguém vê não pensa | aqui ele para de todo; lá, anda de vez em quando (`MOB_LAZYMOVEPERC`) e some e aparece noutro lugar (`MOB_LAZYWARPPERC`) |
| `MapArea` | `map/mob.c:766` e `:782` (`clif_moboutsight`, `clif_mobinsight`), o `AREA` do `clif_send` | quem entra e quem sai da área de cada um | por blocos de 8 tiles, e não a cada passo; os NPCs vão todos |
| `Mob._search` | `map/mob.c:1560` `mob_ai_sub_hard_activesearch` | a menos de 9 tiles, chance igual entre os vistos | — |
| `Mob._chase`, `_walkTo` | `map/mob.c:2115` (dentro do `mob_ai_sub_hard`), `mob_walktoxy` | o vizinho do alvo, 4 sorteios, recuo de 2 | o caminho é o `Map.findPath` (o `path_search` de verdade) |
| `Mob._canReach` | `map/mob.c:1407` `mob_can_reach` | — | — |
| `Mob._unlockTarget` | `map/mob.c:1869` `mob_unlocktarget` | passeio em 3 a 6 s | — |
| `Mob._startAttack` | `map/mob.c:966` `mob_changestate` (`MS_ATTACK`) | o revide espera o `amotion` | — |
| `Mob._attack` | `map/mob.c:908` `mob_attack`, `:811` `mob_check_attack` | um golpe a cada `adelay`, alcance + 1 de quem anda | — |
| `Mob._canTarget`, `MobRes.Mode.CAN_ATTACK` | `map/mob.c:1498` `mob_target`, o `mode & 0x80` | vivo, no mapa, sem invencibilidade | esconder-se, GM |
| `Mob._giveExp` (fórmula do Fate) | `map/mob.c:2933` (dentro do `mob_damage`); bônus de grupo `damage_bonus_factor` em `:2575` | os donos dos drops (`mvp_sd`, `second_sd`, `third_sd`, `:2890`) | a fórmula do jAthena (`:2920`) está comentada lá |
| `Mob._dropItems` | `map/mob.c:2998` (dentro do `mob_damage`), o timer em `:3034`, `:2426` `mob_delay_item_drop` | no chão 500 ms + 1 ms por drop depois, com os 3 donos (`item_auto_get: no`) | drops de MVP, `drops_by_luk` (0 no TMW-BR) |
| `Mob._die` (hora de renascer) | `map/mob.c:1156` `mob_setdelayspawn` | `delay1`/`delay2`, mínimo 5 s; o temporário sai do mapa (`:1174`) | — |
| `Mob._die` (evento), `PlayerServer.runEvent` | `map/mob.c:3159` (dentro do `mob_damage`), `map/npc.c:687` `npc_event` | roda para quem matou | lá, sem ele, o `mvp_sd` ou um jogador do mapa (aqui quem mata é sempre um jogador); lá roda antes do aviso da morte |
| `Map.summon`, `Mob.master`, `endsAt` (os servos) | `map/magic-stmt.c:625` `op_spawn` (`MONSTER_ATTITUDE_SERVANT`, o `deletetimer` em `:685`); o `summon` do Hercules | o dono, o tempo, os tiles em volta do dono, sem exp nem drops (`map/mob.c:2950`, `:3006`, `alchemist_summon_reward: no`) | o dono que bate no servo o vira contra si (`map/mob.c:2606`) |
| `Mob._thinkServant`, `_assist`, `_followMaster`, `_hitMob` | `map/mob.c:2039` (a busca do `special_mob_ai`), `map/battle.c:5260` `battle_check_target` (servos do mesmo dono não se atacam), `map/mob.c:2690` (o dano do servo vai para o `dmglog` do dono e o revide é nele) | o revide no dono e a exp dele | difere: lá o servo ataca qualquer monstro a menos de 9 tiles e não segue o dono; aqui ajuda e defende o dono e o segue |
| `Map.monster` | `map/script.c:4388` `buildin_monster`, `map/mob.c:342` `mob_once_spawn` | classe, quantidade, tile, evento | o nome (`""`), a classe sorteada (negativa), o x/y 0 = o do jogador (aqui o (0, 0) é o mapa todo) |
| `Map.areaMonster` | `map/script.c:4411` `buildin_areamonster`, `map/mob.c:449` `mob_once_spawn_area` | o sorteio do tile livre (até 3 × a área, no máximo 1000) e o tile do anterior | idem |
| `Map.killMonster`, `Mob.remove` | `map/script.c:4457` `buildin_killmonster` (`:4436` o `_sub`), `map/mob.c:2500` `mob_delete` | pelo evento (o de spawn renasce) ou `"All"` (só os temporários) | — |
| `Map.mobCount` | `map/script.c:6381` `buildin_mobcount` | os vivos com o evento | sem o `c - 1` (`:6397`): o morto não conta |
| `PlayerServer.message` | `map/script.c:7122` `buildin_message` | o aviso a um jogador | o jogador pelo nome (aqui, o `player`) |
| `PlayerServer.chat` (`''`) | tmwa: `src/map/clif.cpp:4049` `clif_parse_GlobalMessage` (`:4092` a área) | a ordem (tamanho, magia, anti-flood) e a área | os comandos `@`, o calado (`mute`) |
| `PlayerServer.chat` (`'@Nome'`) | tmwa: `src/map/clif.cpp:4468` `clif_parse_Wis` | o nome exato, a recusa a si mesmo | lá, a fala não volta a quem falou; faltam os outros servidores |
| `PlayerServer._isFlood` | tmwa: `src/map/tmw.cpp:58` `tmw_CheckChatSpam`; os números: `world/map/conf/battle_athena.conf:287` | o limite por tempo e o custo da repetida | o banimento, o aviso antes dele, as maiúsculas (`tmw_CheckChatLameness`) e a isenção dos GMs; lá, basta uma começar com a outra para ser repetida |
| `NetModule.received` (`addons/gdMana/shared/netModule.gd`) | tmwa: `src/map/clif.cpp:5967` `clif_check_packet_flood`, os intervalos em `:5417` `clif_parse_func_table`; os números: `tmw-serverdata/world/map/conf/battle_athena.conf:306` | o intervalo por tipo (100 ms; falar com o NPC, 500 ms), e o pedido a mais é ignorado | lá é um intervalo seco, e quem passa 30 vezes em 2 s é desconectado; aqui é um saldo, e só os dados demais desconectam; a isenção dos GMs |
| `MobStatus.servantLog`, `Mob.setupServantReward` | Hercules: `hercules/src/map/mob.cpp:2423` (o `MDLF_HOMUN` no `mob_log_damage`), `:2794` (o `homun->gainexp` da parte dele, no `mob_dead`) | a parte do dano do servo, e o dono ganha por ela também | lá, a entrada do homúnculo conta no bônus de grupo e não dá exp de profissão |
| `ITEM_OvoMonstro` (10% da exp do dono para o companheiro) | Hercules: `hercules/src/map/pc.cpp:7220` (o `hom_bonus_exp_from_master`, no `pc_gainexp`) | os 10% | lá, de toda exp do dono; aqui, só a dos monstros |
| `ITEM_OvoMonstro.preparar` (a velocidade do companheiro), no `Mob.setupServant` | Hercules: `hercules/src/map/status.cpp:2762` (o `hom_setting` 0x8: o homúnculo com o `speed` do dono; também em `:3448` e `clif.cpp:11643`) | o passo do dono ao nascer e no warp | lá, também a cada mudança de velocidade do dono; aqui o passo do jogador é fixo (`WALK_STEP`) |
| `ScriptRes.npcTalk`, `Map.npcTalk` | `map/script.c:7143` `buildin_npctalk`, `map/clif.c:7245` `clif_message` | a fala sobre a cabeça do NPC, a todos | lá só fala o próprio NPC (o segundo argumento é do Hercules) e o texto leva `"Nome : "` na frente; lá vai à área (`AREA`), aqui ao mapa todo |

## Itens no chão (`addons/gdMana/server/map.gd`, `playerLife.gd`)

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `Map.addFloorItem` | `map/map.c:927` `map_addflooritem` → `:865` `map_addflooritem_any` | a vez dos donos (`item_first/second/third_get_time` do `conf/battle_athena.conf:81`), o `subx`/`suby` | o `type` 1 (drop de MVP) |
| tile do item | `map/map.c:815` `map_searchrandfreecell` | o sorteio no 3x3 | — |
| `FLOOR_ITEM_LIFETIME`, `Map.clearFloorItem` | `flooritem_lifetime` (`conf/battle_athena.conf:78`), `map/map.c:788` `map_clearflooritem_timer` | 120 s | — |
| `Map.makeItem` | `map/script.c:3080` `buildin_makeitem` | o item e a quantidade, em volta do tile, sem dono | o mapa vai pelo `Map` (`map.getMap(id)`, e não o nome ou `"this"`); o item pelo nome e o sorteado (id negativo) |
| `PlayerServer.takeItem` | `map/clif.c:7603` `clif_parse_TakeItem`, `map/pc.c:3621` `pc_takeitem` | vivo, sem NPC, a até 1 tile; os donos repetidos; o item que não cabe fica no chão (`pickupFailed` com o motivo); para o ataque (pelo `Map.floorItemRemoved`) | — |
| `Map.FloorItem._ownerAllows` | `map/pc.c:3583` `can_pick_item_up_from` | ninguém, ele mesmo, fora do jogo ou do mapa, a mais de 20 tiles (`drop_pickup_safety_zone`, o padrão em `map/battle.c:5478`) | grupo e casamento |
| `PlayerServer.dropItem` | `map/clif.c:7643` `clif_parse_DropItem`, `map/pc.c:3545` `pc_dropitem` | vivo, sem NPC; o equipamento não se larga (o `FIXME TMW-BR`, `type > 3` menos a flecha); o `NO_DROP` do Hercules (`hercules/src/map/itemdb.cpp:821` `itemdb_isdropable_sub`); o `pc_unequipinvyitem`; no tile do jogador, sem dono | o mapflag `no_player_drops`; troca e armazém; sem tile livre, lá o item some do inventário |

## Lojas (`addons/gdMana/server/shop.gd`, `playerServer.gd`)

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `ScriptRes.shop`, `Shop._init` | `map/script.c:7334` `buildin_shop`, `map/npc.c:1386` `npc_parse_shop`, `map/npc.c:913` `npc_click` (o `SHOP`) | os itens e os preços, o `-N` (N vezes o `value_buy`) | a loja é um comando, e não um tipo de NPC; a conversa não acaba; a "mercadoria de troca" (`idItemTrade`, os `nameid=valor`) |
| `PlayerSession.shopOpened`, `Shop.sellList` | `map/clif.c:1605` `clif_npcbuysell`, `:1623` `clif_buylist`, `:1665` `clif_selllist` | as duas listas de uma vez, sem a escolha comprar/vender; o que o jogador tem com `value_sell > 0` | o desconto e a sobretaxa das skills (`pc_modifybuyvalue`, `pc_modifysellvalue`, `map/pc.c:3252`) |
| `Shop.buy`, `PlayerServer.buyItems` | `map/npc.c:1029` `npc_buylist` | tudo ou nada; os números da resposta (`ShopFail`, o `0x00ca`); sem dinheiro, pesado demais (`TOO_HEAVY`), sem espaço (`fitItems` no lugar do `pc_checkadditem` e do `pc_inventoryblank`) | a troca entre jogadores; a exp do `shop_exp` |
| `Shop.sell`, `PlayerServer.sellItems` | `map/npc.c:1158` `npc_selllist` | tudo ou nada, pelo `value_sell` (o `ItemRes.sellPrice`) | o dinheiro acima do máximo recusa (lá, é cortado no `MAX_ZENY`); o equipado não se vende (lá, se vende e sai do corpo); a moeda só com o `sell` da tabela (`Shop.isCoin`) |
| `Shop.sellPriceOf` (a loja de outra moeda, `Shop.coin`, sem taxa nem `sell`, não compra) | Hercules: `hercules-ml/src/map/npc.c:2495` (o `npc_selllist` recusa a loja que não é de zeny, como o `itemshop`) | a recusa da venda | a moeda vem da tabela (`Shop.addTable`), e não de um tipo de NPC; lá, o `itemshop` nunca compra, e aqui o `sell` e a taxa deixam |
| `Shop.refresh` (as condições em função, a cada pedido) | Hercules: `hercules-ml/src/map/npc.c:1569` (o `OnBuyItem` da loja do script, no `npc_buylist`) | conferir a loja na hora da compra | lá, o script faz a compra; aqui, ele só diz as condições, e a loja mudada recusa e vai de novo ao cliente |
| `ItemRes.trade`, `ItemRes.Trade`, `ItemRes.hasTrade` | Hercules: `hercules/src/map/itemdb.h:396` (os `ITR_*`), `itemdb.cpp:821` a `:892` (os `itemdb_*_sub` e o `itemdb_isrestricted`) | os bits do `Trade` do `item_db.conf`; o `NO_DROP` no `dropItem` e o `NO_SELL` no `Shop.sellPriceOf` | o `override` (o grupo de GM); as cartas encaixadas, que lá também contam; o item de quest (`Type.QUEST`, só nosso) tem todos, menos o do cônjuge; o `NO_SELL` também no servidor (lá, só o `clif_selllist` filtra); os outros bits, sem troca, armazém e correio |
| `PlayerServer._checkShop` | `map/npc.c:881` `npc_checknear` | a cada pedido: perto e o NPC ligado | a loja também fecha ao se afastar, no warp, na morte e ao falar com outro NPC |

## Jogador: status, itens e equipamento

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `PlayerServer.calcStatus` | `map/pc.c:1263` `pc_calcstatus` | o caminho do TMW-BR; `attackrange` em `:1579`; `arrow_atk` em `:1653`; `nhealhp`/`nhealsp` em `:1987` | bônus do `equipScript` (com eles, `arrow_hit`, `arrow_cri` e `arrow_range`, `:2551`), `matk`/`mdef` |
| `_naturalHeal` (no `_process`) | `map/pc.c:8474` `pc_natural_heal` (a cada `NATURAL_HEAL_INTERVAL`, `map/map.h:40`), `:8393` `pc_natural_heal_sub`, `:8062` `pc_natural_heal_hp`, `:8186` `pc_natural_heal_sp`; os intervalos em `conf/battle_athena.conf:329` | a vida só parado (o `walktimer`), a mana sempre, as duas em dobro sentado (`:8008` `pc_spheal`, `:8037` `pc_hpheal`); a conta zera com a barra cheia; com metade do peso máximo, nada volta (`:8439`, o `natural_heal_weight_rate` em `conf/battle_athena.conf:338`) | estados, habilidades, a cura aos poucos do `itemheal` (o `quick_regeneration`) |
| `sit`, `stand` | `map/clif.c:7418` (o `0x02` e o `0x03` do `clif_parse_ActionRequest`), `map/pc.h:12` `pc_setsit`, `map/pc.c:8654` `pc_setstand`; quem levanta: `:4535` `pc_walktoxy`, `:5883` `pc_damage` | sentar para o ataque; andar e o dano levantam | atacar também levanta (nosso) |
| `_isWalking`, `WALK_STEP` | o `walktimer`; `DEFAULT_WALK_SPEED` (150) em `tmw-br-dev/eathena/src/common/mmo.h:33` | andando = entrou num tile há menos de 2 passos | o servidor não tem o caminho |
| vida pelo nível | `map/pc.c:8991` `pc_calc_sigma` (`hp_sigma_val`) | — | — |
| dados da classe (`JOB_*`) | `db/job_db1.txt`, lido em `map/pc.c:8678` `pc_readdb` | só Novice | — |
| `getExp` | `map/pc.c:5224` `pc_gainexp` (o `multi_level_up` em `:5261`) | só a exp do nível; sobe de nível | — (a profissão, `pc_checkjoblevelup` em `:5184`, é do jogo: `Mob.setupReward`) |
| `_checkBaseLevelUp`, `nextBaseExp` | `map/pc.c:5104` `pc_checkbaselevelup`, `:5343` `pc_nextbaseexp` | pontos (nível + 14) / 4, vida e mana cheias | — |
| `setupLevels` (`expTable`, `statPointTable`) | `db/exp.txt` lido em `map/pc.c:8678` `pc_readdb`, `db/statpoint.txt` em `:9008` `pc_statpointdb` | só a coluna do Novice | — |
| `statusUp`, `statusUpCost` | `map/script.c:3776` `buildin_statusup`, `map/pc.c:5473` `pc_statusup`, `:5451` `pc_need_status_point` | até o `max_parameter` (99) | — |
| `resetStatus` | `map/script.c:5121` `buildin_resetstatus`, `map/pc.c:5791` `pc_resetstate` | os pontos do `statpoint.txt` | — (a mais que o original: baixa ou desativa as skills que perderam os atributos, `dropUnmetSkills`) |
| `statusChanged`, `PlayerServer.Stat` | `map/clif.c:2359` `clif_updatestatus` (os `SP_*` em `map/map.h:648`) | vida, mana, nível, exp, pontos e atributos base, pelos setters, só quando mudam; o custo de cada atributo (`SP_USTR`..., `:2477`; os `STR_COST`...) junto com o atributo, e 0 no máximo; o peso (`WEIGHT`) e o máximo (`MAX_WEIGHT`) | os `SP_*` do status calculado (`ATK1`, `HIT`, `FLEE1`, `ASPD`...), a exp da profissão para subir (`NEXTJOBEXP`) e o dinheiro (aqui, um item) |
| `takeDamage`, `_die` | `map/pc.c:5869` `pc_damage` | o dano e a morte; o que ela custa é do jogo (`setupDeathPenalty`) | parar o jogador, os eventos `OnDieEvent`/`OnPCKilledEvent`, PvP |
| `heal` (a morte) | `map/pc.c:6411` `pc_heal` | a vida até 0 mata | — |
| `respawn` | `map/clif.c:7439` `clif_parse_Restart`, `map/pc.c:325` `pc_setrestartvalue` | metade da vida (Novice) | — |
| `savePoint` | `map/script.c:4185` `buildin_savepoint` | — | — |
| `toData` (o morto e o mapa) | `map/pc.c:451` `pc_makesavestatus` | o morto é salvo com a vida do `respawn`, no ponto de retorno | lá, o jogador vivo também muda (o `pc_setrestartvalue`); o mapa `nosave` (salva noutro lugar); a cor da roupa |
| `PlayerLife.toData` (na instância), `savePoint` | Hercules: `hercules-ml/src/map/pc.c:669` (no `pc_makesavestatus`) | quem está numa instância é salvo no ponto de retorno | o `save` do mapa (mapflag `nosave`) |
| `Map.getMap` (na instância) | Hercules: `hercules-ml/src/map/pc.c:5687` (no `pc_setpos`, o `src4instance`) | o mapa que a instância do jogador tem é a cópia dela | lá, também as instâncias do grupo e da guilda, e o `custom_name` |
| `Map.createInstance`, `findInstance` | Hercules: `hercules-ml/src/map/instance.c:74` (`instance_create`), `:186` (`instance_add_map`) e `:408` (`instance_init`) | o dono jogador (`IOT_CHAR`) e sem dono, o "já tem" (o `-4`), a cópia de cada mapa com os NPCs | o dono grupo e guilda, o `usebasename` e o nome escolhido da cópia |
| `MapInstance.destroy`, `setTimeout` | Hercules: `hercules-ml/src/map/instance.c:552` (`instance_destroy`), `:428` (`instance_del_load`), `:644` (`instance_check_idle`) e `:670` (`instance_set_timeout`) | quem está dentro vai ao ponto de retorno, o tempo de vida e o de vazia | o aviso ao cliente (`clif->instance`), as variáveis da instância (`'vars`) e o `instance_set_respawn` |
| `setLook`, `getLook`, `hairStyle`/`hairColor` | `map/script.c:2776` `buildin_setlook`, `:7194` `buildin_getlook`, `map/pc.c:6794` `pc_changelook` (os `LOOK_*` em `map/map.h:690`) | o cabelo e a cor, como variáveis do jogador (`hairStyle`, `hairColor`), salvos e mandados ao cliente (`varChanged`, e o `lookChanged` da sessão) | as outras partes (as do equipamento vêm do `equip`); a cor da roupa |
| `scStart`, `scEnd`, `scCheck` (ids em `Enums.Effect`, os `SC_*` de `map/skill.h:184`) | `map/script.c:4972` `buildin_sc_start`, `:5020` `buildin_sc_end`, `:5035` `buildin_sc_check`; `map/skill.c:9983` `skill_status_change_start`, `:9171` `skill_status_change_end` | o valor e o tempo; o mesmo efeito com valor menor não muda (`:10101`), com igual ou maior recomeça | o que cada efeito faz; lá, as poções (`SC_ATKPOT`, `SC_SPEEDPOTION*`...) recomeçam sempre e os de `SC_STAN` a `SC_BLIND` não renovam; a resistência (`scdef`); o `sc_start2` e o `sc_start4` |
| `endAllEffects` (no `_die`) | `map/pc.c:5968` (no `pc_damage`), `map/skill.c:10843` `skill_status_change_clear` | a morte acaba com todos | — |
| o morto não recebe efeito; salvar o tempo que falta | Hercules: `hercules-ml/src/map/status.c:7618` (no `status_change_start_sub`), `hercules-ml/src/map/chrif.c:1201` `chrif_save_scdata` (tabela `sc_data`) | os dois | o eAthena do TMW-BR não salva os efeitos |
| `monTransform`, `monTransformEnd` | Hercules: `hercules/src/map/script.cpp:27012` `buildin_montransform` (`SC_MONSTER_TRANSFORM`; doc em `hercules/doc/script_commands.txt:5364`) | a classe e a duração; a morte acaba com ela | o `active_transform`, o efeito junto (`sc_type`, `val1`...), a proibição na GvG e com o `disguise`; a mais que o original: o limite de vida e os monstros da mesma classe que não procuram |
| `isInvincible`, `endInvincible` | `map/pc.c:193` `pc_setinvincibletimer` (no `clif_parse_LoadEndAck`, `map/clif.c:6803`) | 5 s; acaba ao andar, usar item ou atacar (`map/clif.c:7008`, `:7687`, `:7413`) | — |
| `addItem` / `delItem` | `map/pc.c:3446` `pc_additem`, `:3511` `pc_delitem` | o item zerado sai do corpo antes | — |
| `PlayerItems._giveItem`, `PlayerLife._dropGiven` | `map/script.c:2928` `buildin_getitem` | o que não cabe cai no tile do jogador, sem dono, e o cliente é avisado (`clif_additem` com o flag → `pickupFailed`); também no `give` do `changeItems`; sem chão, entra passando do limite | — |
| `PlayerItems.fitItems`, `ItemRes.maxStack`/`slotsFor` | `map/pc.c:3295` `pc_checkadditem`, `:3446` `pc_additem`; `common/mmo.h:25` `MAX_INVENTORY`, `:26` `MAX_AMOUNT` | os espaços (o equipamento, um por unidade) e o máximo da pilha, os dois por configuração e o máximo também por item (o `Stack` do Hercules); a moeda (`Type.COIN`) não conta nem se larga; o item de quest (`Type.QUEST`) não conta e nunca cai no chão; o peso primeiro (`TOO_HEAVY`, `:3460`) | — |
| `PlayerStatus.maxWeight`, `PlayerItems.isOverweight` | `map/pc.c:1311` e `:1914` (`pc_calcstatus`), `:8745` (a base, do `job_db1.txt`); `map/pc.h:23` `pc_is50overweight` | base (20000 + 1000 fixos, por configuração) + força × 300; a metade que para a cura | a skill `MC_INCCARRY`, o efeito `SC_FLYING_BACKPACK` (ignora a metade), os 90% (`pc_is90overweight`, que no original impede as skills, `map/skill.c:7375`) |
| `useItem` / `ItemUse` | `map/pc.c:3718` `pc_useitem` | gasta um depois dos comandos | — |
| `itemHeal` | `map/script.c:2392` `buildin_itemheal` | a cura entra de uma vez | lá vem aos poucos (0,5 s) |
| `equip` / `unequip` | `map/pc.c:7445` `pc_equipitem`, `:7622` `pc_unequipitem` | todas as posições do `loc` | regra dos acessórios `0x88` |
| sexo e nível do item | `map/pc.c:630` `pc_isequip` | `gender`, `lvl` | — |
| pedido ignorado na conversa ou morto | `map/clif.c:7696` `clif_parse_EquipItem` | — | — |
| `items.tsv` | `db/item_db.txt`, lido em `map/itemdb.c:295` `itemdb_readdb` | as colunas na ordem de lá | `equipScript` não roda |

## Mapa, caminho e toque

| Nosso código | Original | Portado | Falta ou difere |
|---|---|---|---|
| `WarpNode` (`_warps.txt`) | `map/npc.c:1310` `npc_parse_warp` | área `xs,ys` + 2 | — |
| `ScriptNode.touchSize` | `map/npc.c:1547` `npc_parse_script` (o `xs,ys` do cabeçalho) | `xs,ys` × 2 + 1 | — |
| `moveTo` → `touchAt` | `map/pc.c:4359` `pc_walk`, `map/npc.c:805` `npc_touch_areanpc` | `_touchedNpc` = `areanpc_id` | — |
| `map.npcList`, `map.npcChanged` | `map/clif.c:1336` `clif_spawnnpc`, `map/clif.c:736` `clif_clearchar` (pelo `map/npc.c:87` `npc_enable`) | o que o cliente desenha e o liga/desliga | lá, só vai para quem está na área (`AREA_SIZE`), e o NPC desligado nem é mandado; aqui, a lista leva todos do mapa |
| `player.info`, `map.playerList` | `map/clif.c:816` `clif_set0078`, `:3602` `clif_getareachar_pc` | a aparência, o equipamento, sentado e morto, para quem entra no mapa, e a direção (`angle`) | o nível, a guilda e os estados; lá, só quem está na área |
| `playerEntered`, `playerLeft` e os `_sendPlayer*` do `Map` | `map/clif.c:1257` `clif_spawnpc`, `:736` `clif_clearchar`, `:1477` `clif_movechar`, `:2599` `clif_changelook`, `:6574` `clif_sitting` | entrar, sair, andar, mudar a aparência, sentar e morrer, para os outros | o `clif_movechar` manda a origem e o destino; aqui, vai cada tile em que ele entra. Lá, só a quem está na área; aqui, ao mapa todo. A forma de monstro é nossa |
| `map.isNpcNear` (no `talkNpc`), `Map.AREA_SIZE` | `map/npc.c:881` `npc_checknear` (o `area_size` 14 em `map/battle.c:5647`) | fala com o NPC a até `AREA_SIZE + 1` tiles; classe negativa (`sprite` -1) sempre | não confere a cada resposta (o `npc_scriptcont`, `map/npc.c:970`) |
| `Map.distance` | `map/battle.c:36` e `map/mob.c:1334` `distance` | o maior dos dois eixos | — |
| `player.warp` | `map/script.c:2256` `buildin_warp` | `SavePoint`, `Save` e `Random` | o `noreturn` e o `noteleport` do mapa |
| `map.landingCell` (no `warp` e no `_ready`) | `map/pc.c:4180` (dentro do `pc_setpos`) | parede, fora do mapa ou (0, 0) = tile livre sorteado fora da beirada | lá, sorteia sem limite; aqui, 1000 vezes |
| `MapGrid.randomFreeCell` | `map/pc.c:4229` `pc_randomwarp` | 1000 sorteios, x de 1 a largura - 2 | — |
| `MapGrid` | o `.gat` (`map/map.c:1676` `map_readmap`) | parede = 1 | só livre e parede (o `.gat` tem outros tipos, como o 5, que lá também não se anda) |
| `moveTo` recusa o passo (`map.canStep`, `_payStep`) | `map/pc.c:4359` `pc_walk` (o caminho do `path_search`) | parede, canto cortado, tile não vizinho, morto e a velocidade | lá, o servidor calcula o caminho e anda; aqui, confere cada passo do cliente |
| `showFixPos` | `map/clif.c:1585` `clif_fixpos` (0x0088), no `map/pc.c:4556` `pc_stop_walking` | o jogador volta ao tile do servidor | lá, vai também aos outros da área; aqui, eles recebem o `showPlayerMotion` |
| `_caminhoFacil` (monstros) | `map/path.c:271` `path_search` (`tmwa/path.cpp`) | diagonal até alinhar, depois reto | — |
| `_podeMover`, `MapGrid.findPath` (diagonal; o `TmxMap.findPath` e o `map.findPath` usam ele) | `map/path.c:196` `can_move` (`tmwa/path.cpp:227`) | diagonal só com os dois vizinhos livres | o `findPath` usa o `AStarGrid2D` |

## Habilidades e magias (portadas as skills no jogador e a tabela de magias)

As habilidades do TMW-BR são as magias do tmwAthena, num arquivo à parte, e não as do `skill_db.txt`: ali ficam só o id e o nível máximo das escolas e das classes, ao lado das básicas e passivas herdadas do Ragnarok (Emote, Trade, Party, regeneração, carga). A magia sai digitando a palavra (`#flame`) no chat.

| O quê | Original | Observação |
|---|---|---|
| magias do TMW-BR → `server-data/db/skillCasts.tsv` (as 7 de classe) | `conf/magic.conf:600` (as de classe; os comandos de GM vêm antes) | as de classe estão na tabela, sem os `sfx`: `#hulk` (cavaleiro), `#flame` (mago), `#lum` (druida; aqui, a skill `lum`), `#summon-sukeruton` (necromante), `#summon-tenshi` (paladino), `#tsukuru-doku` e `#traslar` (ninja), e as avulsas (`#curar`, `#dracum`, `#afrontar`, `#koi`, `#poisonarrow`...) |
| as skills → `server-data/db/skills.tsv` (enum `Skill` gerado) | `db/skill_db.txt:2` (1 a 3), `:54` (397), `:60` (400 a 405) | o id e o `max` (o `maxLevel`, que o `setSkill` confere). As outras colunas (alcance, `inf`, `skill_type`, `pool`) ficam de fora; os nomes das classes vêm do `tmwdata/skills.xml`. O `start` (o Emote e o Trade do personagem novo) vem do `skill 1, 1; skill 2, 1;` do `npc/000_Inicio/warp_controlado.conf:11`. As escolas do TMW (`:26`, 340 a 345) não entram: nenhum script do TMW-BR as usa |
| `PlayerBase.setSkill`/`getSkillLv` (portado; ids em `Enums.Skill`) | `map/script.c:3883` `buildin_setskill`, `:3923` `buildin_getskilllv` (o `pc_checkskill`, `map/pc.c:4661`) | o nível por id, salvo; falta mandar ao cliente (`clif_skillinfoblock`, o `0x010f`) |
| as classes (`CONST CAVALEIRO = 400`...) | `conf/magic.conf:22`; nomes em `themanaworld-br/tmwdata/skills.xml` (400 a 405) | o nível da "skill" da classe escala alcance, mana, recarga e efeito |
| quem dá a classe | `themanaworld-br/eathena-data/npc/halicarnazo/MestreDosCavaleiros.conf`, `npc/froz001/MestreDosNinjas.conf`, `npc/halloween/2011/mestreMagia.conf` (`setskill`) | NPCs a portar |
| ícones | `themanaworld-br/tmwdata/graphics/skills/` (`magic/`, `basic/`) | — |
| catálogo do TMW | `tmwa-conf/magic-level1.sex` a `magic-level5.sex` (`#lum`, `#flar`, `#chiza`, `#confringo`...) | cerca de 54 magias, no mesmo formato |
| a palavra no chat → magia → `PlayerServer.castSpell` | `map/magic.c:57` `magic_message`; `map/magic-interpreter-base.c:66` `magic_find_spell`; o alvo `(x : PC)`: `:183` `spell_create_env` (nome que não acha = o lançador) | a palavra e o alvo pelo nome (só no mapa do jogador; lá, em qualquer um). Do gdMana: o monstro como alvo, pelo nome (o mais perto) ou pelo id. Falta o `matk` (`power`: quem tem 0 não lança), o esconderijo e o chat do cliente |
| requisitos, custo e recarga → `Spell.checkCast`, `cast`, `manaCost`, `castDelay`, `rangeOf` | `map/magic-interpreter-base.c:288` `spellguard_can_satisfy`; `:264` `check_prerequisites`, `:278` `consume_components` | `CATALYSTS` (itens que precisam estar no inventário), `COMPONENTS` (gastos), `MANA`, `REQUIRE`. O `CASTTIME` é uma recarga **única do jogador** (`cast_tick` → `castUntil`), não por magia. O `cast` gasta os componentes e a mana e arma a recarga. Falta salvar a recarga (lá, no `MAGIC_CAST_TICK`: `map/pc.c:834`, `:9147`) e o `MIN_CASTTIME` |
| os efeitos → `Spell.Effect` | `map/magic-stmt.c:713` `op_injure`, `:295` `op_instaheal`, `:625` `op_spawn`; execução em `:1518` `spell_execute_d` | portados o `instaHeal` (sem o `battle_heal` do monstro) e o `spawn` (só o servo, em volta do lançador: `spawn(classe, n, ms)`; `Map.summon`). Do gdMana: o `monTransform` (o `montransform` do Hercules). Faltam `injure`, `scStart` e `warp`, que o `effect` da tabela já cita |
