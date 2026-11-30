# Combate e monstros (testes)

O gdMana ainda não tem monstros. Enquanto isso, o servidor dos monstros e as contas do combate ficam em `testes/` e são usados pela `testePraiaPorto` (ver `docs/cenas-de-teste.md`). O status do jogador (`calcStatus`, `hit`, `adelay`...) está no `PlayerServer`: ver `docs/gdmana.md`, "Personagem". Onde cada coisa está no original: `docs/ref-eathena-tmwbr.md`.

## Servidor dos monstros (`testes/servidorMonstros.gd`)

- Os monstros (138, do `_mobs.txt` do mapa, ao lado da cena do `Map`) carregam o `server/npcsTmwBr/mobs.tsv` (um `TsvTable`; colunas `speed` e `mode`). O spawn sorteia o tile na área (o `mob_spawn`).
- **Passeio aleatório** do tmwa (`mob_randomwalk`): 3 a 6 s parado, destino a até 12 tiles, caminho "fácil" do `path_search`. Quem não tem o bit `CAN_MOVE` no modo (Colmeia, Flor) fica parado. A velocidade do passeio é a do `StatusMonstro` (a mutação muda).
- O passeio só acontece sem alvo e fora do `dmotion` (abaixo).

## IA e ataque do monstro

O `mob_ai_sub_hard` do eAthena, sem habilidades, lacaios, saque nem os monstros que chamam os outros (o bit 8). Cada monstro pensa a cada 100 ms (`_pensar`), e o estado fica no `StatusMonstro` (`alvo`, `atacadoPor`, `perseguir`, `atacando`...), que renasce zerado.

- **Revide:** o golpe do jogador marca o `atacadoPor` (o `attacked_id`); no próximo pensamento, ele vira o alvo (se não há outro; o agressivo troca com 25% de chance), e a perseguição vai até a distância dele + 13 (no máximo 26). A 32 tiles ou mais, é esquecido.
- **Agressivo** (bit 4): sem alvo, escolhe, com chances iguais, um jogador do mapa a menos de 9 tiles que ele alcança (o `activesearch`).
- **Quem ataca:** só quem tem o bit `0x80` no modo (as plantas e a Colmeia não). O alvo precisa estar no mapa, vivo e sem a invencibilidade da chegada (`PlayerServer.isInvincible`).
- **Perseguição:** fora do alcance (`range1`, com a parede no meio pelo caminho fácil), quem anda vai até o tile vizinho do alvo pelo caminho de verdade (`TmxMap.findPath`), refazendo o caminho como lá (o `next_walktime` + 500 ms); quem não anda esquece o alvo. Longe demais (o `min_chase`), ou sem caminho, esquece e volta a passear em 3 a 6 s. O `dmotion` do golpe recebido o segura (o `canmove_tick`).
- **Ataque:** no alcance, para e golpeia: o primeiro golpe do revide espera o `amotion`; o do agressivo é na hora; depois, um a cada `adelay`. Cada golpe (o `mob_attack`, com o `mob_check_attack`: alcance + 1 para quem anda; alvo morto, invencível ou a 13 tiles é esquecido) sai no sinal `monstros.golpeNoJogador(mob, jogador, dano, tipo)` e vai para o `PlayerServer.takeDamage`. A cena mostra a animação (`TmwMob.attack`) e o número em cima do jogador, nas cores do ManaVerse (vermelho; amarelo no "errou"; o vermelho do crítico no crítico e no "desviou").
- **Dano** (`Batalha.ataqueDoMonstro(status, jogador, outros)`): o `battle_calc_mob_weapon_attack` do TMW-BR, com o `battle_athena.conf` de lá: a força conta, há crítico (que ignora a defesa), o acerto fica entre 5% e 95%, e o jogador tem a esquiva perfeita (o `flee2`, o `Golpe.DESVIOU`), que vale até contra o crítico. O elemento não muda nada (o ataque do monstro é neutro, e o jogador, neutro 1).

## Muitos atacantes

Com 3 ou mais no mesmo alvo (o `agi_penaly` e o `vit_penaly` do TMW-BR, nos dois sentidos), cada um a partir do 3º tira 10% da esquiva e 5% da defesa, do `def2` e da vitalidade do alvo (`Batalha.penalidade`). Contam os outros atacantes pelo último golpe deles (o `target_lv`): para a esquiva, os que acertaram ou erraram; para a defesa, só os que acertaram (`Batalha.CONTA_ESQUIVA`/`CONTA_DEFESA`). O servidor conta (`_outrosNoMonstro`, `_outrosNoJogador`) e passa no `outros` das duas contas.

## Ataque do jogador

- É o `pc_attack` contínuo do eAthena: a cena pede `monstros.atacar(p1, mob)` uma vez por chegada, e o servidor golpeia sozinho enquanto ele está perto, um golpe a cada `p1.adelay`, e para quando ele se afasta (`pararAtaque`). Aceita um tile a mais que o `attackRange` (menos com arco, que precisa de flecha equipada e gasta uma por tiro), e parede no meio espera o próximo golpe.
- **Parede no meio** (`_semObstaculo`, o `battle_check_range`, também no golpe e na perseguição do monstro): a 2 tiles ou mais, passa o caminho fácil ou, sem ele, o de um tile ao lado de cada um (um passo a partir de quem golpeia, até um passo antes do alvo), que deixa golpear em volta da quina. Como no eAthena do TMW-BR, esse passo sai da distância sem o sinal: vai sempre para +x e +y, e só ajuda quem golpeia para baixo e para a direita (o tmwa corrigiu).
- Cada golpe sai no sinal `monstros.golpe(jogador, mob, dano, tipo)` (o `clif_damage`).
- **Dano** (`testes/batalha.gd`): `Batalha.ataqueDoJogador(p, status, distancia, outros)` é o `battle_calc_pc_weapon_attack` do TMW-BR, só o ataque normal, com acerto, crítico, defesa, o `attrFix` do ataque neutro, a planta que só leva 1 e a penalidade de muitos atacantes (abaixo). Devolve `{dano, golpe}`, com `Batalha.Golpe` `ACERTO`/`CRITICO`/`ERROU` (e `DESVIOU`, só no golpe do monstro).
- Atacar acaba a invencibilidade do jogador (`endInvincible`).
- **Flechas:** com arco, o dano soma o ataque da flecha equipada (`p1.arrowAtk`, o `atk` dela no `items.tsv`): no crítico, inteiro; no golpe normal, um sorteio de 0 a ele, antes da defesa. A flecha é gasta antes da conta, como lá: o tiro com a última já sai sem o ataque dela. O acerto, o crítico e o alcance da flecha vêm do `equipScript` (as do TMW-BR não têm). O `items.tsv` tem os arcos (`view` 11) e as flechas do TMW-BR (`type` 10, `loc` 32768), e a `testePraiaPorto` dá ao `p1` o Arco da Floresta, flechas e flechas de ferro.
- O golpe faz o monstro terminar o passo e esperar o `dmotion` (`TmwMob.stopAtNextTile`).

## Morte e renascimento

- Sem vida, ele morre (sinal `monstros.morreu(mob)`, e `monstros.morto(mob)`).
- **Exp:** vai para cada jogador do `mapaServidor` pela parte da vida que tirou (o `StatusMonstro.danos`, o `dmglog`; a fórmula do Fate, com o `xpBonus` e o bônus de grupo, via `player.getExp`).
- **Drops** (`dropNPer`, em centésimos de %): caem no chão meio segundo depois (mais 1 ms por drop, o `mob_delay_item_drop`), em volta do tile do monstro (abaixo). Os donos são três (o `mvp_sd`, o `second_sd` e o `third_sd`, que o `_darExp` devolve): o primeiro é quem causou mais dano (sem ninguém no mapa, quem matou), e os outros, como lá, são os que eram o primeiro antes de outro passar, e não o 2º e o 3º maior dano. Drop fora do `items.tsv` só é avisado.
- **Corpo:** é do cliente. O servidor só marca a morte (`morto(mob)`) e avisa (`morreu`); a cena esconde o nó e põe o corpo no chão (`_mostrarMorte`: `TmwMob.corpse()`, um `Node2D` só com os sprites na ação `dead`, pelo `corpseTime`: `speed` × max(quadros, 10) ms, como o ManaVerse). Se a flecha do `p1` que matou ainda está voando, o monstro só cai quando ela chega (`_acertosPendentes`, no máximo `MORTE_MAX`, 2 s), mas a cena já o trata como morto (`_presente`: o alvo, a mira, o automático e o mouse o ignoram).
- O nó do monstro fica escondido até renascer, no mesmo nó, noutro tile da área e com mutações novas (o `mob_setdelayspawn`: o mais tarde entre o nascimento + `delay1`, a morte + `delay2` do `_mobs.txt` e 5 s).

## Itens no chão (`testes/itensNoChao.gd`)

O flooritem do eAthena, enquanto o gdMana não tem. O `servidorMonstros` cria um por mapa (`monstros.chao`), e cada item é o nó do cliente (`TmwFloorItem`, em `chao.itens`, com os dados do servidor: item, quantidade, tile, donos, a vez de cada um e a hora de sumir).

- **Cair** (`chao.soltar(item, quantidade, tile, donos)`, o `map_addflooritem`): num tile livre sorteado no 3x3 em volta (o `map_searchrandfreecell`), com o deslocamento sorteado no tile (o `subx`/`suby`). Some em 120 s (o `flooritem_lifetime`).
- **Pegar** (`chao.pegar(p, item)`, o `clif_parse_TakeItem` e o `pc_takeitem`): vivo, sem conversar, no mapa e a até 1 tile do item. A vez dos donos vem do `battle_athena.conf` do TMW-BR: até 15 s depois de cair, só o primeiro; até 25 s, o segundo também; até 30 s, o terceiro; depois, qualquer um. O dono fora do mapa, que saiu do jogo ou a mais de 20 tiles (o `drop_pickup_safety_zone`) não segura o item. Pegar para o ataque. Sinais `pegou(jogador, item, quantidade)` e `naoPegou(jogador, item)` (o "Item belongs to someone else." do ManaVerse).
- Faltam o peso e o limite do inventário, o grupo e o casamento (que dividem a vez) e largar item do inventário (o `pc_dropitem`).

## Morte do jogador

O `PlayerServer` (`docs/gdmana.md`, "Personagem"): `takeDamage` mata, o sinal `died` é a deixa do cliente, e o `respawn()` leva ao ponto de retorno com metade da vida. Na `testePraiaPorto`, o `p1` tem o ponto no hospital (`saveMap` `007-4`, `saveCell` (101, 20), o `start_point` comentado do `char_athena.conf` do TMW-BR), e o aviso de morte tem o botão Reviver. Os monstros esquecem o morto no próximo golpe deles (o `mob_check_attack`), como lá. A vida e a mana voltam com o tempo (o `natural_heal`, no `PlayerServer`: `docs/gdmana.md`).

## Status do monstro (`testes/statusMonstro.gd`)

- Cada monstro tem o seu `StatusMonstro`, em `monstros.status[mob]`: o `mob_init` do eAthena, com as mutações sorteadas ao nascer (`mutationCount`/`mutationStrength`, o `mob_mutate`, que também mexe no `xpBonus`), a vida (`hp`, nasce cheia) e os `battle_get_*` de monstro (`hit`, `flee`, `flee2`, `critical`, `baseAtk`, `def2`, `adelay`...), com os mesmos nomes do `PlayerServer`.
- A exp 0 no `mobs.tsv` vira a calculada (`StatusMonstro.gerarExp`, o `mob_gen_exp`).
- Como no original (`unsigned short`), a vida acima de 65535 dá a volta.
