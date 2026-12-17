# Combate e monstros

Os monstros e o combate do gdMana, em `addons/gdMana/`. O status do jogador (`calcStatus`, `hit`, `adelay`...), a morte e o respawn estão em `docs/gdmana.md`, "Personagem", e os itens no chão (onde caem os drops), em "Itens no chão". Onde cada coisa está no original: `docs/ref-eathena-tmwbr.md`.

## Arquivos

- `shared/mobRes.gd`: `MobRes`, uma classe de monstro (uma linha do `mob_db`), com o enum `MobRes.Mode` (`CAN_MOVE`, `AGGRESSIVE`, `PLANT`, `CAN_ATTACK`). O jogo lê as linhas da tabela (coluna → texto, com as colunas do `mob_db`) com `MobRes.readRows(linhas)` e a entrega com `Registry.setupMobs(tabela)` (`Registry.getMob(classe)`). No TMW-BR, o autoload `db` lê assim o `mobs.tsv` (`docs/dados.md`), e o `MobRes.afterRead()`, chamado pelo `read(linha)`, faz o que o `mob_readdb` faz ao ler: a exp 0 vira a calculada (`generateExp`, o `mob_gen_exp`), e a chance de drop fica entre 1 e 10000.
- `server/mobSpawnNode.gd`: `MobSpawnNode`, o `monster` dos `_mobs.txt`, filho do `Map` como o `WarpNode` (o canto do tile; `mobClass`, `amount`, `size` = o `xs,ys`, `delay1`, `delay2`, e o evento de morte, `npc` + `event`; abaixo). É `@tool`: no editor, desenha a área em que os monstros nascem (`spawn.area(tamanhoDoMapa)`), com o nome do nó e o `amount`, numa cor por classe; o spawn do mapa todo só tem a borda. O 007 tem os 29 do `_mobs.txt` dele (138 monstros), convertidos à mão.
- `server/mob.gd`: `Mob`, um monstro (filho do `Map`, criado no `_ready` dele, um por unidade do spawn): o passo, a IA, o dano, a morte e o renascimento.
- `server/mobStatus.gd`: `MobStatus`, o status de um monstro vivo (abaixo).
- `server/battle.gd`: `Battle`, as contas do golpe.
- `server/playerCombat.gd`: `PlayerCombat`, a camada do ataque do jogador (`PlayerLife` → `PlayerCombat` → `PlayerServer`).

## Nascer e andar

- **Spawn** (`mob_spawn`): um tile livre sorteado na área (até 50 tentativas; o spawn no (0, 0), o mapa todo), com um `MobStatus` novo. O primeiro passeio é sorteado de 0 a 6 s (no tmwa, 5 s; sorteado para não saírem todos juntos).
- **Passo:** quem anda é o servidor, tile a tile, pelo `speed` do status (ms por tile; na diagonal, 1,4 vez, o `calc_next_walk_step`). O `Mob.cell` muda ao fim de cada passo. Um caminho novo no meio de um passo começa depois dele (o `change_walk_target`). O `stopAtNextTile()` (o `mob_stop_walking` tipo 3) termina o passo e para.
- **Passeio aleatório** (`mob_randomwalk`): 3 a 6 s parado, destino a até 12 tiles, pelo caminho "fácil" do `path_search` (`MapGrid.easyPath`: na diagonal até alinhar, depois reto; parede = desiste). Quem não tem o `CAN_MOVE` (Colmeia, Flor) fica parado. Só sem alvo e fora do `dmotion`.

## IA e ataque do monstro

O `mob_ai_sub_hard`, sem habilidades, lacaios, saque nem a ligação (o bit 8). O servo pensa de outro jeito ("Servos"). Cada monstro pensa a cada 100 ms; o estado é do `Mob` (`target`, `attackedBy`, `chase`, `attacking`...) e zera ao renascer.

- **Revide:** o golpe do jogador marca o `attackedBy`; no próximo pensamento, ele vira o alvo (se não há outro; o agressivo troca com 25% de chance), e a perseguição vai até a distância dele + 13 (no máximo 26). A 32 tiles ou mais, é esquecido.
- **Agressivo:** sem alvo, escolhe, com chances iguais, um jogador do mapa a menos de 9 tiles que ele alcança (o `activesearch`). Pula quem está na forma da mesma classe dele (`monTransform`, `docs/gdmana.md`, "Personagem"), que só vira alvo pelo revide; quem já o perseguia continua.
- **Quem ataca:** só quem tem o `CAN_ATTACK`. O alvo precisa estar no mapa, vivo e sem a invencibilidade.
- **Perseguição:** fora do alcance (`Map.checkRange`, abaixo), quem anda vai até o tile vizinho do alvo pelo caminho de verdade (`Map.findPath`), refazendo o caminho como lá (500 ms); quem não anda esquece o alvo. Longe demais ou sem caminho, esquece e volta a passear em 3 a 6 s. O `dmotion` do golpe recebido o segura.
- **Ataque:** no alcance, para e golpeia: o primeiro golpe do revide espera o `amotion`; o do agressivo é na hora; depois, um a cada `adelay`. Cada golpe (o `mob_attack`, com o `mob_check_attack`: alcance + 1 para quem anda; alvo morto, invencível ou a 13 tiles é esquecido) sai no `Map.mobHitPlayer` e vai para o `PlayerServer.takeDamage`.
- **Dano** (`Battle.mobAttack`): o `battle_calc_mob_weapon_attack` com o `battle_athena.conf` do TMW-BR: a força conta, há crítico (que ignora a defesa), o acerto fica entre 5% e 95%, e o jogador tem a esquiva perfeita (o `flee2`, `Battle.Hit.DODGE`), até contra o crítico. O elemento não muda nada.

## O sono

O monstro longe de todos os jogadores não pensa nem anda: num mapa vazio, todos; num mapa grande, os que estão fora da **zona acordada** de todo mundo, que vai `MapArea.AWAKE` (3) blocos além do que o jogador vê (`docs/gdmana.md`, "A área de interesse"; `map.area.isAwakeZone(tile)`).

- **A zona é maior que a vista** para quem passeia fora da tela continuar entrando nela. Se ele dormisse ao sair da vista, a borda dela seria uma porta de mão única: com o jogador parado, a tela esvaziava e os monstros se juntavam logo ali fora.
- **Antes de dormir**, ele acaba o que começou: o caminho, a perseguição, o revide e o renascimento (`Mob._canSleep`). O morto não dorme, então renasce na hora certa mesmo num mapa vazio. O servo também não: é ele quem vê que o dono saiu.
- **Ao dormir**, quem anda volta para um tile sorteado do spawn (o do nascimento, no de script) fora da vista de todos e da borda dela (`KEEP`), senão a borda da zona juntaria os monstros. Se o tile cai dentro da zona, ele continua acordado; sem tile livre em `Mob.SLEEP_TRIES` (10) sorteios, dorme onde está.
- **Acorda** (`Mob.wake()`) quando a zona acordada de um jogador chega a ele (o jogador entrou ou trocou de bloco), e com um golpe. O passeio que já passou da hora é sorteado nos próximos 6 s, para não saírem todos juntos.
- **No código**, `mob.isAsleep()`. O sono é o `process_mode` do nó, e não o `set_process`, que fica livre para quem quiser parar um monstro (os testes).
- **Difere do eAthena:** lá, a IA completa vale para quem está a até 28 tiles de um jogador, e os outros andam raramente (o `mob_ai_lazy`: 5% de chance, a cada 5 a 10 s). Aqui quem dorme não anda, e a volta ao spawn faz o papel desse passeio.

## Parede no meio

`Map.checkRange(de, para, alcance)` é o `battle_check_range` (golpe dos dois lados e perseguição): a 2 tiles ou mais, passa o caminho fácil ou, sem ele, o de um tile ao lado de cada um (`Map.isPathClear`), que deixa golpear em volta da quina. Como no eAthena do TMW-BR, esse passo sai da distância sem o sinal: vai sempre para +x e +y, e só ajuda quem golpeia para baixo e para a direita (o tmwa corrigiu).

## Muitos atacantes

Com 3 ou mais no mesmo alvo (o `agi_penaly` e o `vit_penaly` do TMW-BR, nos dois sentidos), cada um a partir do 3º tira 10% da esquiva e 5% da defesa, do `def2` e da vitalidade do alvo (`Battle.penalty`). Contam os outros atacantes pelo último golpe deles (`lastHit`, o `target_lv`): para a esquiva, os que acertaram ou erraram; para a defesa, só os que acertaram (`Battle.COUNTS_FOR_FLEE`/`COUNTS_FOR_DEF`).

## Ataque do jogador

- `player.attack(mobId)` é o `pc_attack` contínuo: o cliente pede uma vez por chegada, e o servidor golpeia sozinho, um golpe a cada `adelay`, enquanto ele está perto; fora do alcance, o ataque para (`stopAttack()`, e `attackTarget()` diz o alvo). Aceita um tile a mais que o `attackRange` (menos com arco), e parede no meio espera o próximo golpe. Ignorado com o jogador morto ou conversando. Atacar acaba a invencibilidade, e pegar um item do chão para o ataque.
- Cada golpe sai no `Map.playerHitMob` (o `clif_damage`) e vai para o `Mob.takeDamage` (o `mob_damage`), que faz o monstro terminar o passo e esperar o `dmotion`.
- **Dano** (`Battle.playerAttack`): o `battle_calc_pc_weapon_attack` do TMW-BR, só o ataque normal: acerto (menos pela distância), crítico, defesa, o `attrFix` do ataque neutro (o Fantasma leva menos), a planta que só leva 1 e a penalidade acima. Devolve `{damage, hit}`, com `Battle.Hit` `NORMAL`/`CRITICAL`/`MISS` (e `DODGE`, só no golpe do monstro).
- **Flechas:** o arco precisa da flecha equipada e gasta uma por tiro, antes da conta (o tiro com a última já sai sem o ataque dela). O dano soma o `arrowAtk`: no crítico, inteiro; no normal, um sorteio de 0 a ele, antes da defesa. O acerto, o crítico e o alcance da flecha vêm do `equipScript` (as do TMW-BR não têm).
- **Cajado** (regra do jogo, e não do TMW-BR): a arma de `view` 10 (`Battle.STAFF`; hoje, todos de duas mãos: o Cajado de Madeira, o Bastão de Madeira e o Cajado da Vida). A inteligência faz o papel da força no `baseAtk` (no `calcStatus`), e o golpe é dano mágico (`Battle._staffAttack`, a conta do `battle_calc_magic_attack`): não erra, não tem crítico nem o bônus da distância, a inteligência (e não a destreza) dá o dano mínimo, e no lugar da defesa passa pelo `mdef` do monstro (em %) e pelo `mdef2` (inteligência + vitalidade / 2). É lento e forte: o aspd base do cajado vale `Battle.STAFF_DELAY_RATE`% (150) do `JOB_ASPD_BASE`, e o ataque, antes da defesa, `Battle.STAFF_ATK_RATE`% (130). Cada golpe gasta a mana da coluna `mana` do `items.tsv` (no `items.xml`, o `mana-cost`, que a dica mostra), antes do dano; sem ela, o ataque para, como o arco sem flecha. A coluna vale para qualquer arma, e não só para o cajado.

## Morte e renascimento

- **Exp** (a fórmula do Fate): cada jogador vivo do mapa ganha pela parte da vida que tirou (o `MobStatus.damageLog`), com o bônus de grupo. O dano que passa da vida não conta. O que ele ganha é a recompensa (abaixo).
- **Drops:** cada um sai com a chance dele (em centésimos de %; a sorte do jogador não muda nada, porque o `drops_by_luk` do TMW-BR é 0) e cai no chão meio segundo depois (mais 1 ms por drop), em volta do tile do monstro (`Map.addFloorItem`). Os donos são três: o primeiro é quem causou mais dano (sem ninguém no mapa, quem matou), e os outros, como lá, são os que eram o primeiro antes de outro passar, e não o 2º e o 3º maior dano. Drop fora da tabela de itens só é avisado.
- Quem atacava o morto para. O `Mob` fica no mapa (`isDead()`) e renasce no mesmo nó (mesmo id), noutro tile da área e com mutações novas, no mais tarde entre o nascimento + `delay1`, a morte + `delay2` e 5 s (o `mob_setdelayspawn`). O de script (abaixo) não renasce: sai do mapa no fim do quadro.
- Depois, o evento de morte, se houver (abaixo).
- Os monstros esquecem o jogador morto no próximo golpe deles (o `mob_check_attack`).

## Recompensa

O gdMana só divide a morte entre os jogadores; o que cada um ganha é regra do jogo, que a troca no autoload `db` com `Mob.setupReward(func(player, mob, share))`. A função roda uma vez por jogador vivo no mapa que bateu, antes dos drops e do evento de morte, e recebe a parte dele: `share`, de 1/256 a 2 (o dano dele sobre a vida do monstro, vezes o bônus de grupo). `mob.expFor(share)` é a exp do monstro para essa parte, com o `xpBonus` das mutações (pelo menos 1). Sem gancho, só a exp do nível: `player.getExp(mob.expFor(share))`.

Para usar as funções de um script (quests, `message`, `l()`), a recompensa chama um evento numa cópia do NPC: `p.runEvent(npc, &'_onX', [...])`, como o `OnNPCKillEvent` do Hercules.

**No jogo** (`GameDb._recompensa`): a exp do nível, os Pontos de Monstro, as contagens de caça, a revanche (abaixo) e o **Elixir da Sabedoria** (771, `ITEM_ElixirSabedoria`, em `server-data/npcs/items/`). Usar o elixir soma `EXP_POR_ELIXIR` (1000) à variável `expSabedoria` (`OWNER`) e narra o total; se ainda houver exp guardada, ele pergunta antes (no "não", o item fica). Enquanto ela é maior que 0, a recompensa passa a exp para o `_onExp` do elixir (pelo `runEvent`), que dobra cada ganho com o que ainda está guardado e avisa quando acaba. Como o item guarda pontos, e não tempo, o elixir dura um número de mortes, e não um intervalo.

- **Pontos de Monstro** (os do Igor, a quest `mobPt`, para quem tem `mpQuest` em 1): a exp ganha (sem o elixir) dividida por `GameDb.EXP_POR_PONTO` (7), de 1 a `PONTOS_MAX` (100) por monstro (`GameDb.pontosDeMonstro`). No TMW-BR, uma tabela fixa por classe, só para quem matava.
- **Contagens de caça** (o `mobContagem` do TMW-BR, os `Targets` do `quest_db` do Hercules): o `server-data/db/mobsQuest.tsv` (`docs/dados.md`). Cada linha cuja quest está num dos estados soma a morte ao contador, até o máximo, e avisa o jogador (`Verme: 3/15`, como o Tycoon e o Kreist do ML) na primeira morte e a cada `aviso` delas (vazio, a cada uma) e, na última, que acabou (`player.message`). Passado o máximo, não conta nem avisa. Contam todos os que bateram, como os pontos. Assim, os eventos de morte ficam só para o que é do mapa.

Outras regras entram na mesma função. Ex.: a profissão como uma porção da exp, num jogo que a tenha (com o `Registry.declareVar(PlayerSession.JOB_EXP_VAR, ...)` no `db`):

```gdscript
@warning_ignore("integer_division")
p.setVar(PlayerSession.JOB_EXP_VAR, p.getVar(PlayerSession.JOB_EXP_VAR) + mob.expFor(share) / 3)
```

## Monstros nos scripts

- **Evento de morte** (o `Mob007::On1002` do `_mobs.txt`): no `MobSpawnNode`, o `npc` (um `ScriptNode` do mapa; no TMW-BR, o `Mob007`, sem aparência) e o `event` (o nome da função). Quando um monstro morre, depois da exp, dos drops e do `mobDied`, a função roda na **cópia de quem matou** (`player.runEvent`, o `npc_event`), como uma conversa sem caixa: as quests, os itens e o `player.temp` são dele. Ela recebe o `Mob` morto (`func _onColmeia(mob: Mob)`), que no eAthena não existe: assim um evento serve vários spawns (o `mob.spawn` diz qual). Sem conversa, o `channel` é `null`: as falas só vão ao console, e menus e pausas são erro. Para avisar o jogador, `player.message(texto)` (o `message`; o sinal `messaged`, que o cliente mostra). O `_onStart` roda na primeira vez da cópia, como numa conversa. O `Map` confere no `_ready` se o NPC tem a função.
- **`map.monster(x, y, classe, n, evento)`** e **`map.areaMonster(x0, y0, x1, y1, classe, n, evento)`** (o `monster` e o `areamonster`): monstros **temporários**, que não renascem (o `MobSpawnNode` deles é criado na hora, com `temporary`, e é filho do `Mob`). No `monster`, todos no tile (o (0, 0) sorteia no mapa todo); no `areaMonster`, cada um num tile livre sorteado do retângulo, com as pontas (até 3 × a área, no máximo 1000 sorteios; sem achar, o tile do anterior, e sem anterior, para). Devolvem os `Mob` criados. Para outro mapa, `map.getMap(id)`.
- **O evento nos comandos** é uma função do script, com ou sem `.bind` (`_onKill`, `_onAbelha.bind('Colmeia 1')`). O `Mob` guarda o NPC **original**, o nome e os argumentos (`Mob.eventOf`), e não a cópia de quem chamou: o evento roda na cópia de quem matar. Lambda é erro. Os eventos se comparam pelos três, e não pelo `==` do `Callable`, que só conta o número de argumentos do `.bind`.
- **`map.killMonster(evento)`** (o `killmonster`): os monstros do mapa com o evento somem (`Mob.remove`, o `mob_delete`), sem exp, drops nem evento, e quem os vê recebe o `hideMob`, e não a morte (no eAthena, a morte); os de spawn renascem depois, como mortos. **`map.killMonster()`**, o `"All"`: todos os temporários, menos os servos ("Servos").
- **`map.mobCount(evento)`** (o `mobcount`): os vivos do mapa com o evento, de spawn ou não. O do eAthena devolve **um a menos** (`c - 1`), porque o monstro que morre ainda está no mapa no evento dele; aqui o morto já não conta, então a conta é a certa. Ao portar: no evento de um dos contados, dá o mesmo; fora dele (numa conversa, ou no evento de outro monstro), o original conta um a menos, então some 1 à conta dele. Ex.: as colmeias contam as abelhas no evento da colmeia, e o `4 - mobcount` vira `5 - mobCount`.
- **O 007:** `server-data/npcsTmwBr/007_PraiaPorto/mobs007.gd` (`NPC_Mobs007`, o `Mob007`), sobre a base `MobsTmwBr` (`server-data/npcsTmwBr/mobsTmwBr.gd`: `bilheteVermeGuloso` e `sumonaAbelhas`, funções globais do TMW-BR). Só o Verme guloso e as colmeias têm evento: os pontos e as contagens estão na recompensa. As 7 colmeias usam o mesmo `_onColmeia`, e as abelhas de cada uma levam o nome do spawn no `.bind` (o `_onAbelha`, vazio, só as separa para o `mobCount`). **Difere do original:** a colmeia renasce 60 s depois de **morrer** (`delay2`); lá, 60 s depois de nascer (`delay1`), e a que já estava de pé havia mais de um minuto voltava em 5 s.

## Servos

O monstro que luta por um jogador: o `summon` do Hercules (também no `useScript` dos itens) e o `spawn` das magias do tmwAthena com o `MONSTER_ATTITUDE_SERVANT` (`magic-stmt.c:625`). Nos dois, `Mob.master` é o dono (`null` = selvagem) e `Mob.endsAt`, quando ele some (0 = nunca).

- **`map.summon(dono, classe, ms := 0, n := 1)`**: `n` monstros temporários, cada um num tile livre sorteado a até `Map.SUMMON_RADIUS` (2) tiles do dono (o `rbox` do `summon_spell` do `magic.conf`; os tiles como no `areaMonster`), por `ms` ms (0 = `SUMMON_TIME`, 60 s, o padrão do Hercules; `Map.FOREVER`, sem tempo). Devolve os `Mob`. `map.servantsOf(dono)`: os servos vivos dele no mapa, do mais antigo ao mais novo. Dono fora do mapa é erro, com a linha do NPC. Nas magias, é o comando `spawn(classe, n, ms)` do `effect` (`docs/gdmana.md`, "Magias").
- **Fim:** some (`remove`, sem exp, drops nem evento; o cliente o vê sumir, e não morrer) quando o tempo acaba ou o dono morre, sai do mapa ou do jogo. Guardar o companheiro (abaixo) é o mesmo `remove`. O `killMonster()` sem evento não o leva.
- **Warp:** os servos vão com o dono para o mapa novo, com o tempo que faltava (somem do velho e nascem em volta dele, `PlayerLife._bringServants`).
- **Ajuste do jogo:** `Mob.setupServant(func(mob))`, no autoload `db`, roda a cada servo que nasce (também no warp), antes do `mobSpawned`: o jogo muda o `mob.status` (ex.: a velocidade, `stats[MobStatus.Stat.SPEED]`; depois de mudar os que entram nas contas, `status.recalc()`). Sem gancho, o status da classe.
- **Exp do servo:** o dano do servo também fica em `status.servantLog` (o `MDLF_HOMUN` do Hercules, `mob.cpp:2423`). Na morte, depois da recompensa dos jogadores, `Mob.setupServantReward(func(servant, mob, share))` recebe a parte de cada servo vivo no mapa, com o dono vivo (a mesma conta do `share` dos jogadores e o mesmo bônus de grupo). Como no Hercules (`mob.cpp:2794`), o dono também ganha por esse dano, que está no `damageLog` dele. Sem gancho, o servo não ganha nada.
- **Alvo** (`_assist`, a cada pensamento): o monstro que o dono ataca (`attackTarget()`); sem ele, o atual; sem ele, o mais perto dos que atacam o dono (`target` = o dono) a menos de 9 tiles. Só monstros selvagens e vivos: os servos não se atacam, nem a jogadores. Com alvo, persegue e golpeia como os outros ("IA e ataque do monstro").
- **Seguir o dono** (`_followMaster`): sem alvo, a mais de `Mob.FOLLOW_RANGE` (2) tiles do dono, anda até o lado dele, refazendo o caminho a cada 500 ms. A `Mob.TELEPORT_RANGE` (14, o `AREA_SIZE`) ou mais, ou sem caminho, reaparece num tile livre ao lado dele (um `mobSpawned` de novo). Quem não ataca (sem `CAN_ATTACK`) só segue; quem não anda fica parado.
- **Golpe** (`Battle.mobAttackMob`): o do monstro, sem a esquiva perfeita (o `enemy_perfect_flee` do TMW-BR é "no"), com o elemento do alvo (`attrFix`) e a planta levando 1. Sai no `Map.mobHitMob`. O dano entra no `takeDamage` em nome do dono, como no `mob_damage` (`mob.c:2690`): a exp, os drops, o evento de morte e o revide do monstro são do dono. A penalidade de muitos atacantes conta os jogadores e os servos (`Map.attackersOf`).
- **Intocável, por enquanto:** o `player.attack` recusa o servo (e o cliente não mira nele), e os monstros só procuram jogadores e revidam no dono, então o servo não leva dano. Se morrer, não dá exp nem drops (o `alchemist_summon_reward` do TMW-BR é "no").
- **Difere do eAthena:** lá, o servo é agressivo com qualquer monstro a menos de 9 tiles (`mob.c:2039`) e passeia sem seguir o dono (o `mob_ai_sub_hard_slavemob` é só dos lacaios de monstro); aqui ele ajuda e defende o dono e o segue. Lá, o dono que bate no servo o vira contra si (`MOB_MODE_TURNS_AGAINST_BAD_MASTER`, `mob.c:2606`), e o servo não acompanha o warp. Falta o servo apanhar (`docs/planejamento.md`, a base comum do `PlayerServer` e do `Mob`).
- **No jogo: os ovos de monstro** (`ITEM_OvoMonstro`, em `server-data/npcs/items/`; hoje os de Abelha, Escorpião e Morcego): o `mobsDruida.tsv` diz o ovo de cada monstro e como ele evolui (`docs/dados.md`), e o `GameDb` registra o uso de cada ovo da tabela (`classeDo(ovo)`, `ovoDa(classe)`). Usar o ovo chama o monstro como **companheiro**, um servo sem tempo (`Map.FOREVER`), e o ovo não se gasta. Quem tem a skill `vinculum` no nível N tem até N companheiros (sem ela, o ovo só avisa); sem vaga, o ovo troca o mais antigo pelo dele. Usar o ovo de um companheiro que já está fora o guarda: cada espécie tem um só companheiro, mesmo com dois ovos (`ITEM_OvoMonstro.alternar(dono, classe)`). Os servos com tempo (as magias) não contam.
	- **Velocidade:** o companheiro anda no passo do dono (`WALK_STEP`, 150 ms por tile), como o homúnculo com o `hom_setting` 0x8 do Hercules (`conf/map/battle/homunc.conf`). É o `ITEM_OvoMonstro.preparar`, no `setupServant`. Os servos com tempo mantêm o da classe.
	- **Exp:** cada espécie tem uma variável do jogador (`ITEM_OvoMonstro.varExp(classe)`, ex.: `expOvo1049`, `OWNER`), declarada no `GameDb` para cada linha do `mobsDruida.tsv`: o nível é da espécie. Ela ganha a parte do dano do companheiro (`setupServantReward`) e `EXP_DO_DONO` (10%) da exp de cada monstro que o dono ganha, uma vez por espécie que está fora (o `hom_bonus_exp_from_master` do Hercules, `pc.cpp:7220`; lá, de toda exp do dono, aqui só da dos monstros). O servo de uma classe sem ovo (o sem tempo de um script) não ganha.
	- **Nível:** a exp é acumulada; `ITEM_OvoMonstro.nivel(classe, exp)` parte do nível da classe (5, na abelha) e sobe pela tabela do jogador (`PlayerServer.expTable`), até os `niveis` da tabela acima dele (`nivelMax`; vazio, não sobe), onde a exp para (`expMax`). Ao subir, os companheiros dessa espécie que estão fora crescem ali mesmo e o dono é avisado ("Abelha chegou ao nível 6!").
	- **Status:** a vida, o ataque, a defesa (`def`) e a destreza vão em linha reta do da classe, no nível dela, até o do `mobsDruida.tsv`, no `nivelMax`; o `atk1` segue a proporção do `atk2`. Esses ficam sem as mutações, que valem nos outros atributos e nos de coluna vazia, que não evoluem. O `LV` é o do companheiro, e o acerto é a destreza mais o nível. Hoje, a vida 2,5x e o ataque 4x, a defesa igual e a destreza no nível máximo: a abelha 35 tem vida 125, ataque 20-40 e acerto 70. Ao crescer, a vida ganha o que o máximo ganhou. `ITEM_OvoMonstro.atributo(classe, lv, stat)` dá o valor sem um monstro, e `progresso(classe, exp)`, a % do próximo nível.
	- **O Larne** (`server-data/npcs/larneSimples.gd`), para quem tem o Grimorium Verde, mostra numa página (`companheiros.*.md`) cada ovo do jogador: o nível (e o máximo), a vida, o dano, a defesa, a % do próximo nível e, com o Vinculum, o link que o chama ou guarda (o mesmo que usar o ovo; a página volta atualizada), além do nível do Vinculum.
	- **A dica do ovo** mostra o nível do companheiro, a % do próximo nível (some no máximo) e o máximo: `ITEM_OvoMonstro.campos`, no `setupItemFields` (`docs/gdmana.md`, "Números do item na dica"). O `_onExp` pede de novo a cada exp.

## O monstro em fúria

O desafio para quem fica muito tempo no mesmo monstro (sobretudo no automático). É um estado do `Mob`, e não outra classe: o Tufo em fúria continua sendo o 1020, com os drops, as contagens de caça e a forma de monstro dele.

- **`map.furious(prey, classe, ms := FURIOUS_TIME)`** (gdMana): um monstro temporário (`Mob.furious`) que só persegue o jogador `prey`, por 2 minutos. Nasce de 5 a 7 tiles dele, num tile de onde o alcança sem uma volta grande (`Map.FURIOUS_RADIUS`). Devolve `null` sem um tile assim, ou se o jogador já tem um atrás dele. A classe que não anda ou não ataca é erro (`Mob.canBeFurious`).
- **IA** (`_thinkFurious`): não troca de alvo, nem por quem bate nele, e não desiste pela distância. Sem caminho, tenta de novo em 3 a 6 s. Não dorme. Some (`remove`, sem exp nem drops) quando o tempo acaba ou o `prey` morre ou sai do mapa. Qualquer jogador pode matá-lo.
- **Ajuste do jogo:** `Mob.setupFurious(func(mob))` muda o `mob.status` ao nascer, antes do `mobSpawned`, como o `setupServant`. Sem gancho, o status da classe.
- **No jogo** (`GameDb`, as constantes `FURIA_*`): cada jogador conta as mortes de cada espécie à parte (na recompensa, então também as que ele só ajudou a matar), e matar outra não interrompe; 2 minutos sem matar a espécie recomeçam a contagem dela. O furioso e quem não pode ficar em fúria (a Colmeia) não contam. A partir da 30ª (ou da primeira, se o furioso da espécie deve uma revanche, abaixo), cada morte tem 5% de chance de chamar o furioso, com um aviso, e a contagem da espécie recomeça. As contagens ficam no `player.temp` e não são salvas. Ele tem 3x a vida, 2,5x o ataque e 4x a exp, 30 a mais de destreza, e anda a 200 ms por tile (ou no passo da classe, se for mais rápido). O nível do jogador não conta: num mapa fraco, ele continua fraco.
- **No cliente:** o nome com "em fúria", o tom avermelhado e o emote de raiva ao aparecer (`docs/cliente-tmwBr.md`, "Seres").

## A revanche

O que a morte custa no jogo (`Revanche`, em `server-data/db/revanche.gd`): o monstro que mata o jogador fica com uma parte do que é dele, até o jogador vencer a mesma espécie.

- **O gancho** (gdMana): `PlayerServer.setupDeathPenalty(func(player, mob))` diz o que a morte custa. Roda antes do sinal `died`, com o `Mob` do golpe que matou (o `takeDamage(dano, mob)`), ou `null` (um script, o `heal` negativo). Sem gancho, nada.
- **A morte** (`Revanche.perder`): do nível 20 (`NIVEL`) em diante, e só por um monstro, 10% da exp que o nível pede (`EXP_POR_CENTO`, no máximo a que ele tem: não se desce de nível) e 10% do gold que ele leva (`GOLD_POR_CENTO`). Os avisos, no idioma do jogador, dizem quem ficou com quanto, o que se perdeu e o risco de insistir.
- **O que cada espécie guarda** se soma a cada morte e não tem prazo. A primeira morte é poupada; **cair de novo** para a mesma espécie sem ter vencido a revanche perde de vez 10% do que ela já guardava (`PERDA_POR_CENTO`), e só então soma o novo, mesmo que o jogador não tenha mais nada para deixar. Assim, o guardado por uma espécie nunca passa de 10 mortes (100% da exp do nível): perto disso, cada morte perde tanto quanto guarda. O comum e o em fúria são espécies à parte (a chave é a classe, negativa em fúria). Fica na variável `revanche` (`SERVER`, um `var_to_str`), salva com o jogador (`Revanche.pendentes(player)`).
- **A vitória** (`Revanche.recuperar`, na recompensa): vencer a mesma espécie devolve tudo a quem causou pelo menos metade do dano (o dos servos conta para o dono); com menos, só um aviso. O furioso só se acerta vencendo um furioso, mesmo o que persegue outro jogador. A exp volta inteira, sem o corte do `getExp` nem o dobro do Elixir da Sabedoria, e o gold que passaria do máximo continua com a espécie.
- **O furioso lembra:** com uma revanche pendente dele, a chance de ele vir vale desde a primeira morte da espécie.
- **O Caçador Breno** (`server-data/npcs/cacador.gd`, no 007, em (101,72)) só informa: a página `revanches.*.md`, com a exp e o GP que cada espécie guarda.

## Status do monstro (`MobStatus`)

O `mob_init`: os atributos da classe com as mutações sorteadas ao nascer (`mutationCount`/`mutationStrength`, o `mob_mutate`, que também mexe no `xpBonus`), a vida (nasce cheia) e os `battle_get_*` de monstro (`hit`, `flee`, `flee2`, `critical`, `baseAtk`, `def2`, `adelay`...), com os nomes do `PlayerServer`. Como no original (`unsigned short`), o atributo acima de 65535 dá a volta. `baseStat(s)`: o atributo da classe, sem as mutações (`MobStatus.baseOf(mobRes, s)`, sem um monstro). `recalc()`: refaz os `battle_get_*` depois de mudar os `stats` (a vida fica).

## O que o cliente sabe

O cliente não lê os `Mob`. O `map.mobList()` dá os vivos (com um jogador, só os que ele vê), cada um como `{'id', 'mobClass', 'cell', 'speed', 'path', 'aggressive', 'master', 'furious'}` (`path`: os tiles que faltam do caminho atual; `aggressive`: ataca quem chega perto; `master`: o nome do dono do servo, `''` no selvagem; `furious`: "O monstro em fúria"; os três são extras do gdMana, que o servidor do TMW não manda). Depois, os sinais do `Map`, que chegam ao cliente pelo `player.world` (`docs/gdmana.md`, "O que o cliente vê"; lá o jogador vai pelo nome):

- `mobSpawned(info)`: nasceu ou renasceu (o mesmo dicionário). O cliente recebe também o `showMob` de quem chega perto e o `hideMob` de quem se afasta, que não são sinais do `Map`.
- `mobWalked(mobId, path)`: o caminho novo, a partir do próximo tile (com um tile só, ele para nele).
- `mobDied(mobId)`.
- `playerHitMob(player, mobId, damage, hit, delay)`, `mobHitPlayer(mobId, player, damage, hit, delay)` e `mobHitMob(mobId, targetId, damage, hit, delay)` (o do servo): os golpes (até os que erraram, com dano 0). O `delay` é o `adelay` de quem golpeou.

O corpo é do cliente (o `TmwWorld`; `docs/cliente-tmwBr.md`). A mira (o `TmwControl`, no mesmo doc) deduz pelos golpes quem está atacando o jogador: o servidor não conta o alvo do monstro.
