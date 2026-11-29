# Combate e monstros (testes)

O gdMana ainda não tem monstros. Enquanto isso, o servidor dos monstros e as contas do combate ficam em `testes/` e são usados pela `testePraiaPorto` (ver `docs/cenas-de-teste.md`). O status do jogador (`calcStatus`, `hit`, `adelay`...) está no `PlayerServer`: ver `docs/gdmana.md`, "Personagem". Onde cada coisa está no original: `docs/ref-eathena-tmwbr.md`.

## Servidor dos monstros (`testes/servidorMonstros.gd`)

- Os monstros (138, do `_mobs.txt` do mapa, ao lado da cena do `Map`) carregam o `server/npcsTmwBr/mobs.tsv` (um `TsvTable`; colunas `speed` e `mode`). O spawn sorteia o tile na área (o `mob_spawn`).
- **Passeio aleatório** do tmwa (`mob_randomwalk`): 3 a 6 s parado, destino a até 12 tiles, caminho "fácil" do `path_search`. Quem não tem o bit `CAN_MOVE` no modo (Colmeia, Flor) fica parado. A velocidade do passeio é a do `StatusMonstro` (a mutação muda).
- Ainda não revidam, não perseguem e não atacam sozinhos.

## Ataque do jogador

- É o `pc_attack` contínuo do eAthena: a cena pede `monstros.atacar(p1, mob)` uma vez por chegada, e o servidor golpeia sozinho enquanto ele está perto, um golpe a cada `p1.adelay`, e para quando ele se afasta (`pararAtaque`). Aceita um tile a mais que o `attackRange` (menos com arco, que precisa de flecha equipada e gasta uma por tiro), e parede no meio (o caminho fácil) espera o próximo golpe.
- Cada golpe sai no sinal `monstros.golpe(jogador, mob, dano, tipo)` (o `clif_damage`).
- **Dano** (`testes/batalha.gd`): `Batalha.ataqueDoJogador(p, status, distancia)` é o `battle_calc_pc_weapon_attack` do TMW-BR, só o ataque normal, com acerto, crítico, defesa, o `attrFix` do ataque neutro e a planta que só leva 1. Devolve `{dano, golpe}`, com `Batalha.Golpe` `ACERTO`/`CRITICO`/`ERROU`.
- Faltam a penalidade de 3 ou mais atacantes (o `agi_penaly`/`vit_penaly`) e o ataque das flechas.
- O golpe faz o monstro terminar o passo e esperar o `dmotion` (`TmwMob.stopAtNextTile`).

## Morte e renascimento

- Sem vida, ele morre (sinal `monstros.morreu(mob)`, e `monstros.morto(mob)`).
- **Exp:** vai para cada jogador do `mapaServidor` pela parte da vida que tirou (o `StatusMonstro.danos`, o `dmglog`; a fórmula do Fate, com o `xpBonus` e o bônus de grupo, via `player.getExp`).
- **Drops** (`dropNPer`, em centésimos de %): vão direto para o inventário de quem causou mais dano. Ainda não há item no chão; drop fora do `items.tsv` só é avisado.
- **Corpo:** fica no chão (`TmwMob.corpse()`, um `Node2D` só com os sprites na ação `dead`, pelo `corpseTime`: `speed` × max(quadros, 10) ms, como o ManaVerse).
- O nó do monstro fica escondido até renascer, no mesmo nó, noutro tile da área e com mutações novas (o `mob_setdelayspawn`: o mais tarde entre o nascimento + `delay1`, a morte + `delay2` do `_mobs.txt` e 5 s).

## Status do monstro (`testes/statusMonstro.gd`)

- Cada monstro tem o seu `StatusMonstro`, em `monstros.status[mob]`: o `mob_init` do eAthena, com as mutações sorteadas ao nascer (`mutationCount`/`mutationStrength`, o `mob_mutate`, que também mexe no `xpBonus`), a vida (`hp`, nasce cheia) e os `battle_get_*` de monstro (`hit`, `flee`, `flee2`, `critical`, `baseAtk`, `def2`, `adelay`...), com os mesmos nomes do `PlayerServer`.
- A exp 0 no `mobs.tsv` vira a calculada (`StatusMonstro.gerarExp`, o `mob_gen_exp`).
- Como no original (`unsigned short`), a vida acima de 65535 dá a volta.
