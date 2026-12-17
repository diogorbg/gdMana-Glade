# Créditos e licenças

De onde vem cada parte deste repositório, quem a fez e sob qual licença. A licença do projeto está na seção "Licença" do [README](README.md). Se você é autor de algo daqui e o crédito falta ou está errado, abra uma issue.

## Código

| Origem | O que usamos | Autores | Licença |
|---|---|---|---|
| [tmwAthena](https://github.com/themanaworld/tmwa) | Caminho, combate e monstros do gdMana | Athena Dev Teams, The Mana World Development Team, Ben Longbons, Vincent Petithory, Freeyorp, Stefan Dombrowski | GPL 3 ou posterior |
| eAthena do TMW-BR | Combate, monstros, status, itens e mapa do gdMana | Athena Dev Teams, The Mana World Development Team, equipe do TMW-BR | GPL (distribuído com o texto da versão 2) |
| [ManaVerse](https://git.themanaworld.org/mana/verse) | Regras do cliente no Mana Glade: mapas, sprites, tinta, seres e controles | The Mana World Development Team, The Mana Developers, The ManaPlus Developers, The ManaVerse Developers | GPL 2 ou posterior |

O que veio de cada função está em [docs/ref-eathena-tmwbr.md](docs/ref-eathena-tmwbr.md) e [docs/ref-manaverse.md](docs/ref-manaverse.md).

## Scripts de NPC e tabelas

| Arquivos | Origem | Autores | Licença |
|---|---|---|---|
| `server-data/npcs/sailors` | [Evol Online](https://git.themanaworld.org/evol/serverdata) | 4144, Qwerty Dragon, Reid, Vasily_Makarov, Jesusalva | GPL 3 |
| `server-data/npcs/elmoSailors` | Evol Online | Ablu, Qwerty Dragon | GPL 3 |
| `server-data/npcs/narrator` | Evol Online (o cabeçalho também cita o Moubootaur Legends) | Reid, Jesusalva | GPL 3 |
| `server-data/npcs/items/croconut` | Evol Online | 4144, Reid | GPL 3 |
| `server-data/npcsTmwBr/` | The Mana World Brasil (TMW-BR) | Diogo_RBG, Lunovox, alastrim, tmw.org e a equipe do TMW-BR; o cabeçalho de cada arquivo diz o autor, quando conhecido | GPL (distribuído com o texto da versão 2) |
| `server-data/db/items.tsv`, `server-data/db/mobs.tsv`, `server-data/maps/` | TMW-BR | equipe do TMW-BR e do The Mana World | idem |

Os `.gd` portados seguem a licença do script original.

## Gráficos, mapas e XML do cliente

Tudo em `client-data/` vem do `tmwdata` do **TMW-BR**, que o distribui sob a GPL 2 ([client-data/COPYING](client-data/COPYING)), fora o que está em "Montados aqui". Boa parte nasceu no **The Mana World**.

**O que mudamos:** as imagens são as originais, mas só as usadas aqui, em pastas reorganizadas. Quase todos os XML foram adaptados, e as cenas de `client-data/maps/` foram geradas a partir dos mapas `.tmx` do TMW-BR.

Os 192 PNGs foram comparados, pelo conteúdo exato do arquivo, com o histórico do [cliente oficial do TMW](https://github.com/themanaworld/tmwa-client-data) (commit `fe76a0c`), cujo `license.md` dá o crédito por arquivo (os de `particles/` com crédito foram comparados pelos pixels: lá, o arquivo foi recomprimido). O próprio `license.md` avisa que pode estar incompleto: nos primeiros anos, os artistas não eram anotados.

Os caminhos abaixo são relativos a `client-data/graphics/`.

### Com crédito no TMW (91)

"GPL 2, CC BY-SA 3.0" é como o `license.md` escreve: [GPL 2](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html) e [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). "desconhecido" é um autor que o TMW não identificou.

| Arquivo | No cliente do TMW (`graphics/`) | Artistas | Licença |
|---|---|---|---|
| `items/armor-chest-cottonshirt.png` | `items/equipment/chest/cottonshirt.png` | VxD | GPL 2, CC BY-SA 3.0 |
| `items/armor-chest-leathershirt.png` | `items/equipment/chest/leathershirt.png` | EJlol | GPL 2, CC BY-SA 3.0 |
| `items/armor-chest-robe.png` | `items/equipment/chest/silk-robe.png` | Fate | GPL 2, CC BY-SA 3.0 |
| `items/armor-chest-tanktop-short.png` | `items/equipment/chest/tanktop-short.png` | Modanung, Crush, Fate | GPL 2, CC BY-SA 3.0 |
| `items/armor-chest-tanktop.png` | `items/equipment/chest/tanktop.png` | Modanung, Crush, Fate | GPL 2, CC BY-SA 3.0 |
| `items/armor-chest-vnecksweater.png` | `items/equipment/chest/vnecksweater.png` | Saphy | GPL 2 |
| `items/armor-head-deserthat.png` | `items/equipment/head/deserthat.png` | Kr0n05931 | GPL 2 |
| `items/armor-head-gmcap.png` | `items/equipment/head/gmcap.png` | Black Don | GPL 2 |
| `items/armor-head-gradcap.png` | `items/equipment/head/gradcap.png` | Arilious | GPL 2 |
| `items/armor-head-minershat.png` | `items/equipment/head/minershat.png` | Crush | GPL 2, CC BY-SA 3.0 |
| `items/armor-head-rabbitears.png` | `items/equipment/head/rabbit-ears.png` | Black Don, Harufym | GPL 2 |
| `items/armor-shield-steelshield.png` | `items/equipment/shield/steel.png` | Irukard | GPL 2, CC BY-SA 3.0 |
| `items/generic-bugleg.png` | `items/generic/bugleg.png` | desconhecido, Enchilado | GPL 2 |
| `items/generic-casinocoins.png` | `items/generic/casinocoins.png` | desconhecido, Enchilado | GPL 2 |
| `items/generic-coinbag.png` | `items/generic/coinbag.png` | desconhecido, Enchilado | GPL 2 |
| `items/generic-emptybottle.png` | `items/generic/bottle-empty.png` | FotherJ, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/generic-hardspike.png` | `items/generic/hardspike.png` | Crush, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/generic-herb.png` | `items/generic/herb.png` | Irukard | GPL 2, CC BY-SA 3.0 |
| `items/generic-pearl.png` | `items/generic/pearl.png` | Fate, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/generic-powder.png` | `items/generic/powder.png` | Crush, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/generic-root.png` | `items/generic/root.png` | Haay, Enchilado | GPL 2 |
| `items/generic-rose.png` | `items/generic/rose.png` | Fate, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/generic-scorpionstinger.png` | `items/generic/scorpionstinger.png` | desconhecido, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/generic-smallmushroom.png` | `items/generic/smallmushroom.png` | desconhecido, Enchilado | GPL 2 |
| `items/generic-treasurekey.png` | `items/generic/treasurekey.png` | desconhecido, Enchilado | GPL 2 |
| `items/generic-whitefur.png` | `items/generic/whitefur.png` | Crush, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/use-food-apple.png` | `items/use/food/apple.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-cake.png` | `items/use/food/cake.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-candy.png` | `items/use/food/candy.png` | Kekskiller, Enchilado | GPL 2 |
| `items/use-food-candycane.png` | `items/use/food/candycane.png` | Kekskiller, Enchilado | GPL 2 |
| `items/use-food-cherrycake.png` | `items/use/food/cherrycake.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-chocolatebar.png` | `items/use/food/chocolatebar.png` | Kinwa, Enchilado | GPL 2 |
| `items/use-food-decorcandy.png` | `items/use/food/decorcandy.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-easteregg.png` | `items/use/food/easteregg.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-gingerbreadman.png` | `items/use/food/gingerbreadman.png` | Kekskiller, Enchilado | GPL 2 |
| `items/use-food-milk.png` | `items/use/food/milk.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-orangecupcake.png` | `items/use/food/orangecupcake.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-roastedmaggot.png` | `items/use/food/roastedmaggot.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-xmascake.png` | `items/use/food/xmascake.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-food-xmascandycane.png` | `items/use/food/xmascandycane.png` | desconhecido, Enchilado | GPL 2 |
| `items/use-potion-b.png` | `items/use/potions/b.png` | Varuna, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/use-potion-d.png` | `items/use/potions/d.png` | Varuna, Enchilado | GPL 2, CC BY-SA 3.0 |
| `items/weapon-arrow-arrow.png` | `items/equipment/ammo/arrow.png` | Irukard | GPL 2, CC BY-SA 3.0 |
| `items/weapon-arrow-iron.png` | `items/equipment/ammo/ironarrow.png` | Irukard | GPL 2, CC BY-SA 3.0 |
| `items/weapon-bow-desertbow.png` | `items/equipment/weapon/bow-desertbow.png` | Adarias | GPL 2 |
| `items/weapon-dagger-setzer.png` | `items/equipment/weapon/dagger-setzer.png` | Adarias | GPL 2 |
| `items/weapon-dagger-sharpknife.png` | `items/equipment/weapon/dagger-sharpknife.png` | EJlol | GPL 2, CC BY-SA 3.0 |
| `particles/fog-medium-a.png` | `particles/fog-medium-a.png` | Crush | GPL 2, CC BY-SA 3.0 |
| `particles/fog-medium-b.png` | `particles/fog-medium-b.png` | Crush | GPL 2, CC BY-SA 3.0 |
| `particles/gloworb-medium.png` | `particles/gloworb-medium.png` | Crush | GPL 2, CC BY-SA 3.0 |
| `particles/orb-small.png` | `particles/orb-small.png` | Crush | GPL 2, CC BY-SA 3.0 |
| `particles/waterfall-a.png` | `particles/waterfall-a.png` | Modanung | GPL 2, CC BY-SA 3.0 |
| `sprites/acessorios/slime-seajelly.png` | `sprites/monsters/accessories/slime-seajelly.png` | FotherJ | GPL 2, CC BY-SA 3.0 |
| `sprites/equipment/chest/chest-leather-female.png` | `sprites/equipment/chest/leather-female.png` | Modanung | GPL 2, CC BY-SA 3.0 |
| `sprites/equipment/chest/chest-leather-male.png` | `sprites/equipment/chest/leather-male.png` | Modanung | GPL 2, CC BY-SA 3.0 |
| `sprites/equipment/chest/chest-robe-female.png` | `sprites/equipment/chest/robe-female.png` | Mon, Slave | GPL 2 |
| `sprites/equipment/chest/chest-robe-male.png` | `sprites/equipment/chest/robe-male.png` | Mon, Slave | GPL 2 |
| `sprites/equipment/chest/chest-shorttanktop-female.png` | `sprites/equipment/chest/shorttanktop-female.png` | Modanung, Crush, Fate | GPL 2 |
| `sprites/equipment/chest/chest-shorttanktop-male.png` | `sprites/equipment/chest/shorttanktop-male.png` | Modanung, Crush, Fate | GPL 2 |
| `sprites/equipment/chest/chest-tanktop-female.png` | `sprites/equipment/chest/tanktop-female.png` | Modanung, Crush, Fate | GPL 2, CC BY-SA 3.0 |
| `sprites/equipment/chest/chest-tanktop-male.png` | `sprites/equipment/chest/tanktop-male.png` | Modanung, Crush, Fate | GPL 2, CC BY-SA 3.0 |
| `sprites/equipment/chest/chest-vnecksweater-female.png` | `sprites/equipment/chest/vnecksweater-female.png` | Saphy | GPL 2 |
| `sprites/equipment/head/head-deserthat.png` | `sprites/equipment/head/deserthat.png` | Kr0n05931 | GPL 2 |
| `sprites/equipment/head/head-gmcap.png` | `sprites/equipment/head/gmcap.png` | Black Don | GPL 2 |
| `sprites/equipment/head/head-gradcap.png` | `sprites/equipment/head/gradcap.png` | Arilious | GPL 2 |
| `sprites/equipment/head/head-minershat.png` | `sprites/equipment/head/minershat.png` | Crush | GPL 2, CC BY-SA 3.0 |
| `sprites/equipment/head/rabbit-ears.png` | `sprites/equipment/head/rabbit-ears.png` | Black Don, Harufym | GPL 2 |
| `sprites/equipment/leg/leg-skirt-mini.png` | `sprites/equipment/legs/miniskirt-female.png` | jak1 | GPL 2 |
| `sprites/equipment/shield/steel.png` | `sprites/equipment/shields/steel.png` | desconhecido, Irukard, TMW-Br Team | GPL 2 |
| `sprites/equipment/weapon/weapon-setzer.png` | `sprites/equipment/weapons/dagger-setzer.png` | desconhecido, TMW-Br Team | GPL 2 |
| `sprites/hairstyles/hairstyle1.png` | `sprites/hairstyles/hairstyle01.png` | Kineticstorm, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle10.png` | `sprites/hairstyles/hairstyle10.png` | Saphy, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle11.png` | `sprites/hairstyles/hairstyle11.png` | Saphy, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle12.png` | `sprites/hairstyles/hairstyle12.png` | Modanung, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle13.png` | `sprites/hairstyles/hairstyle13.png` | Modanung, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle15.png` | `sprites/hairstyles/hairstyle15.png` | Slave, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle17.png` | `sprites/hairstyles/hairstyle17.png` | Sir_lance, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle18.png` | `sprites/hairstyles/hairstyle18.png` | LokiF, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle2.png` | `sprites/hairstyles/hairstyle02.png` | Kineticstorm, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle3.png` | `sprites/hairstyles/hairstyle03.png` | Kineticstorm, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle4.png` | `sprites/hairstyles/hairstyle04.png` | Kineticstorm, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle5.png` | `sprites/hairstyles/hairstyle05.png` | Modanung, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle6.png` | `sprites/hairstyles/hairstyle06.png` | Kineticstorm, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle7.png` | `sprites/hairstyles/hairstyle07.png` | Kineticstorm, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle8.png` | `sprites/hairstyles/hairstyle08.png` | Saphy, Nami, Wushin | GPL 2 |
| `sprites/hairstyles/hairstyle9.png` | `sprites/hairstyles/hairstyle09.png` | Saphy, Nami, Wushin | GPL 2 |
| `sprites/monsters/monster-goblin-fire.png` | `sprites/monsters/goblin-fire.png` | desconhecido, Neoriceisgood | GPL 2 |
| `sprites/monsters/monster-maggot.png` | `sprites/monsters/maggot.png` | Neoriceisgood | GPL 2 |
| `sprites/monsters/monster-mushroom-red.png` | `sprites/monsters/mushroom-red.png` | Yuuki | GPL 2 |
| `sprites/monsters/monster-mushroom-spiky.png` | `sprites/monsters/mushroom-spiky.png` | Yuuki | GPL 2 |
| `tiles/desert_x5.png` | `tiles/desert_x5.png` | desconhecido, Wushin | GPL 2 |

### No TMW, sem crédito individual (24)

O arquivo existe no histórico do TMW, mas não achamos a linha dele no `license.md`. Vale a licença geral, a GPL 2.

- `items/`: `armor-hands-gloves.png`, `armor-hands-minergloves.png`, `armor-head-fluffyhat.png`, `generic-bluepresentbox.png`, `generic-maggotslime.png`, `generic-purplepresentbox.png`, `generic-rawlog.png`, `use-potion-a.png`, `weapon-bow-bow.png`, `weapon-bow-forestbow.png`, `weapon-bow-shortbow.png`, `weapon-dagger-dagger.png`
- `particles/`: `arrowh.png`
- `sprites/acessorios/`: `generic-shadow-small-circle.png`
- `sprites/equipment/head/`: `head-fluffyhat.png`
- `sprites/equipment/leg/`: `leg-skirt.png`
- `sprites/equipment/weapon/`: `weapon0.png`, `weapon1.png`
- `sprites/hairstyles/`: `hairstyle16.png`
- `sprites/monsters/`: `monster-bee.png`, `monster-fluffy.png`
- `sprites/`: `player_female_base.png`, `player_male_base.png`
- `tiles/`: `Pots_x2.png`

### Sem arquivo idêntico no TMW (77)

São do TMW-BR ou versões alteradas de arquivos do TMW, sem autor identificado. Vale a licença geral do TMW-BR, a GPL 2.

- `items/`: `armor-chest-tnecksweater.png`, `armor-feet-boots.png`, `armor-head-pinkiehat.png`, `armor-head-standardheadband.png`, `armor-legs-long-pants.png`, `armor-legs-shorts.png`, `armor-legs-skirt-mini.png`, `armor-legs-skirt.png`, `generic-bilhete.png`, `generic-carta-necromante.png`, `generic-cesta-macas.png`, `generic-corda.png`, `generic-honey.png`, `generic-mouse-tail.png`, `generic-mouse-tooth.png`, `generic-pedra.png`, `generic-petal.png`, `generic-pinkantennae.png`, `generic-queijo.png`, `weapon-arrow-poison.png`, `weapon-dagger-facao.png`, `weapon-dagger-rolo-macarrao.png`
- `particles/`: `bee.png`, `beehive.png`
- `sprites/equipment/chest/`: `chest-cotton-female.png`, `chest-cotton-male.png`, `chest-tnecksweater-female.png`, `chest-tnecksweater-male.png`, `chest-vnecksweater-male.png`
- `sprites/equipment/feet/`: `feet-boots-female.png`, `feet-boots-male.png`
- `sprites/equipment/hands/`: `hands-gloves-generic-female.png`, `hands-gloves-generic-male.png`
- `sprites/equipment/head/`: `head-pinkiehat.png`, `head-standardheadband.png`
- `sprites/equipment/leg/`: `leg-shorts-female.png`, `leg-shorts-male.png`, `long-pants-female.png`, `long-pants-male.png`
- `sprites/hairstyles/`: `hairstyle14.png`, `hairstyle19.png`, `hairstyle20.png`, `hairstyle21.png`, `hairstyle22.png`, `hairstyle23.png`
- `sprites/monsters/`: `monster-flower.png`, `monster-pinkie.png`, `monster-scorpion.png`, `monster-slime.png`, `monstro-coelho.png`, `monstro-colmeia.png`, `rato.png`
- `sprites/npcs/`: `npc-cartola.png`, `npcs-br.png`, `npcs.png`
- `tiles/`: `Tulimshar_Docks.png`, `Woodland_ground.png`, `Woodland_village.png`, `Woodland_x3.png`, `blockWalls.png`, `blockWalls_x2.png`, `cabana_in.png`, `cabana_in_x3.png`, `collision.png`, `desert3.png`, `desert_x3.png`, `navio-br-mastro1.png`, `navio-br-mastro2.png`, `navio-br.png`, `navio-br2.png`, `outdoor_x6_donate.png`, `placas_x2.png`, `praia_vila.png`, `trans_woodland-desert.png`, `water-anime.png`, `woodland_indoor.png`, `woodland_indoor_x3.png`

### Montados aqui (1)

| Arquivo | Como foi feito | Artistas | Licença |
|---|---|---|---|
| `sprites/weapon-staff-wizard.png` | O `sprites/weapon-staff.png` do TMW-BR com a cabeça do `staff-wizard.png` do [Moubootaur Legends](https://git.themanaworld.org/ml/clientdata) (`graphics/sprites/equipment/weapons/`, © Evol Online) colada na ponta de cada quadro, na paleta da vara | equipe do TMW-BR (a vara), Micksha (a cabeça) | GPL 3 (a cabeça é CC BY-SA 4.0 ou GPL 3) |

## Ícones da interface

| Arquivos | Origem | Autor | Licença |
|---|---|---|---|
| `addons/manaGlade/core/ui/icons/` | [Board Game Icons 1.1](https://kenney.nl/assets/board-game-icons) | [Kenney](https://kenney.nl) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

Só os ícones usados, sem mudanças.

## Ícone

O `icon.svg` é o ícone padrão de projeto da [Godot Engine](https://godotengine.org/), com o logotipo da Godot, de Andrea Calabró, sob a [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
