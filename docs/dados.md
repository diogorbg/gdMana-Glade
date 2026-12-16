# Tabelas de dados (`items.tsv`, `skills.tsv`, `skillCasts.tsv`, `mobs.tsv`, `mobsQuest.tsv`, `mobsDruida.tsv` e `shops.tsv`)

São TSV editados na aba **TSV** do editor (`docs/ferramentas.md`). As fontes da verdade são o `item_db.txt` o `skill_db.txt` e o `mob_db.txt` do TMW-BR (`~/.local/src/themanaworld-br/eathena-data/db/`) e, para as magias, o `conf/magic.conf`.

## `server-data/db/items.tsv`

- Tabela de itens, uma linha por item, importada como `ItemTableRes` (pelo importador do `gdManaTools`).
- O `item_db.txt` do TMW-BR é a fonte da verdade: as colunas são as dele, na mesma ordem, em camelCase (menos o `Slot` das cartas), e os valores dos itens do TMW-BR são os de lá, inclusive as células vazias (vazio = 0, como o `atoi`). Coluna que não existe no item_db não entra (a descrição do item fica no `client-data/items.xml`).
- As colunas ficam descritas e tipadas no topo como `# @coluna(tipo):`, com as linhas "Servidor:" conferidas no `itemdb.c`/`pc.c`.
- O `type` e o `loc` são os do `ItemRes` (`ItemRes.Type` e os bits de `ItemRes.Loc`), e não os números do item_db: o de/para está no topo da tabela. O importador aceita o número ou o nome do tipo.
- **Exceções:** o `key` é o nome no enum (o `Name` de lá em camelCase, porque alguns nem são identificadores), e o `useScript`/`equipScript` são comandos no formato da GDScript no lugar do script do eAthena (`itemHeal(15, 0)` no lugar do `{ itemheal 15,0; }`; ver `docs/gdmana.md`, "Uso de item"). O `equipScript` ainda não roda nem é conferido. O `name` dos itens 3035, 3075, 3076, 3077 e 3223, que no item_db é a key (`cartolaCetim`...), é o do `items.xml`.
- O `client-data/items.xml` segue o `items.tsv` nos números, que aparecem na dica do item: `weight`, `level` (o `lvl`, se passa de 1), `attack` (o `atk`), `attack-range` (o `range`, só nas armas), `mana-cost` (o `mana`), `defense` (o `def`), `mattack` (o `mbonus`), e `hp` e `mp` (o `itemHeal`). Ao mudar um lado, acerte o outro (a `testeLoja` confere todos). O `effect` é só para o que não é número (ex.: o que o script de uso faz, "Só para personagens femininas."). O nome e a ordem de cada número na dica ficam no `client-data/itemfields.xml`, no formato do ManaVerse: atributo novo no `items.xml` só aparece com uma linha lá. O nome pode ser outro: o do XML é o que o jogador vê. O grupo `player` do mesmo arquivo tem os números que o servidor manda por jogador, e não o `items.xml` (`docs/gdmana.md`, "Números do item na dica"): número novo do `setupItemFields` pede uma linha lá. Na descrição desse grupo, o `{nome}` é outro número do mesmo item, que então não tem linha própria ("Nível do companheiro: %s / {companionMaxLevel}").
- **O `type` dos dois lados é diferente:** no `items.tsv`, é a função (o que o servidor faz com o item); no `items.xml`, a categoria em que o jogador o vê, e a aba do inventário dele: `usable`, `equip-*` (a posição no corpo), `coin` e `quest` (do Mana Glade; o ManaVerse não os conhece e os trata como `generic`) e `generic` (o resto). Não precisam combinar (a Pétala é de cura no servidor e `generic` no cliente), menos na moeda, que é `6` num e `coin` no outro, e no item de quest, `7` e `quest` (a `testeLoja` confere).
- Os ids ≤ 25 são experimentos do jogo, fora do TMW-BR.
- Gerados pela importação: `itemIds.gd` (enum `Item`; não edite) e `ItemTable` (a tabela importada).

### Novo item

Adicionar uma linha em `server-data/db/items.tsv` (no editor, aba TSV → **Linha**; o id vem preenchido) com `key` (nome no enum), `name` e o resto (os valores do `item_db.txt`, se o item é do TMW-BR; se ele se usa, `useScript` = os comandos, como `itemHeal(15, 0)`, ou, se o uso conversa, um script `ITEM_*` no `useScripts` do `server-data/db/gameDb.gd`) → salvar.

- Para trazer vários de um item_db (o do TMW-BR ou o do tmwa): o `importItemDb` (`docs/ferramentas.md`).
- A descrição e o ícone vão no `client-data/items.xml`, que só tem os itens do `items.tsv` (e os de id negativo, corpo e cabelo): se o item é do TMW-BR, copie a entrada do `tmwdata/items.xml` e o ícone de `tmwdata/graphics/items/` (`docs/TMW-BR.md`).
- A reimportação regera `server-data/db/itemIds.gd`, e `Item.<key>` passa a existir. Fora do editor, rode `godot --headless --path . --import`.
- Depois regere o POT e atualize o `.po`.
- Tabela com erro não é importada (o recurso e o enum ficam como estavam), e os erros saem no Output com `items.tsv:linha`.
- O `itemParser` só existe dentro do editor (classe de editor): não dá para instanciá-lo em `--script`.

### Travas (`locks`)

A coluna `locks` (depois do `stack`) diz o que o dono não pode fazer com o item: a soma dos bits do `ItemRes.Lock` (1 não se larga, 2 não se vende a NPC, 4 não se troca, 8 não se guarda no armazém). Hoje valem o 1 (`dropItem`, `docs/gdmana.md`, "Largar") e o 2 (as lojas, "Lojas"); os outros esperam a troca e o armazém. Ao portar um item do Moubootaur Legends, o bloco `Trade` dele vira: `nodrop` → 1, `noselltonpc` → 2, `notrade` → 4, `nostorage` → 8. A arma, a armadura e o ovo do TMW-BR têm o 1, porque o servidor de lá não deixa largar o equipamento: a regra é do jogo, e não do gdMana. O item_db do TMW-BR não tem a coluna (o do tmwa tem o `Mode`, que o `importItemDb` converte, `docs/ferramentas.md`): lá, o item fica sem venda com `price` e `sell` vazios, ou com um `sell` simbólico (1 a 10) diante de um `price` alto (os Grimórios, a Alma de JackO, o Bilhete Mágico). O item de quest (tipo 7, abaixo) tem todas sem precisar da coluna. Os itens que vêm de uma quest mas se usam ou se equipam não se vendem nem se trocam: `tortaMaca` e `venenoDeNinfas` (`6`), e `roloMacarrao` e `boneGm` (`7`, também não se largam). O material de drop que as quests pedem fica sem restrição.

### Itens de quest (`type` 7)

O item que o jogador só carrega para a quest: "leve isto para fulano", uma chave, uma lista de ingredientes. É o `ItemRes.Type.QUEST`, do gdMana (o item_db não tem).

- **Não ocupa espaço** no inventário, e se empilha.
- **Não sai da posse do jogador:** o `ItemRes.isLocked()` responde sim a todas as travas. Só um script o tira: `delItem`, `delItemAll` ou `changeItems`.
- **Sempre entra:** não pesa, e o que passaria do máximo da pilha entra mesmo assim, em vez de cair no chão, onde outro o pegaria.
- **Na tabela:** `weight`, `loc` e `useScript` vazios (a importação recusa; o `useScript` gastaria o item). No `items.xml`, `type="quest"` e `weight="0"`: ele aparece na aba Quest do inventário.
- **O que se lê** (a lista de ingredientes) usa um script `ITEM_*` no `useScripts` do `gameDb.gd`, que abre uma `page()` e não tira o item.
- **A quest que se abandona** limpa o item com o `delItemAll`.
- **Não serve para o drop de monstro:** ele cai no chão, e qualquer um o pegaria. O ingrediente que se coleta fica no tipo 3.

Hoje: `johanneKey`, `chaveBau`, `cestaMacas`, `lascaRocha` e `corda` (estes dois ainda sem um NPC que os recolha).

### Novo campo de item

Só se ele existe no `item_db.txt`, ou se é uma regra do gdMana que o TMW deixa no código (como o `stack`, depois do `weight`; `docs/gdmana.md`, "Limite do inventário"). `@export var` no `ItemRes` (int, float, bool, String ou enum) + coluna com o mesmo nome no `items.tsv`. Enum se escreve pelo número ou pelo nome, sem diferenciar caixa (`2` ou `usable`). Coluna que o `ItemRes` não tem é erro. Célula vazia vale 0 (o zero do tipo). Descreva a coluna no topo do `items.tsv` (`# @campo(tipo): texto`). Ao mudar o formato do recurso importado, suba `_get_format_version()` no `importer.gd`.

## `server-data/db/skills.tsv`

- As skills, uma linha por skill: hoje as do TMW-BR (as básicas e as classes; as escolas de magia do TMW, 340 a 345, ficaram de fora: o TMW-BR não as usa), com os ids do `skill_db.txt` e do `magic.conf`, e as das magias novas, do druida (`lum`, 420, `versipellis`, 421, e `vinculum`, 422, o dos ovos de monstro, `docs/combate.md`, "Servos"). Importada como "Tabela TSV" com a opção `enum_script` (`docs/ferramentas.md`), que gera o enum `Skill` em `server-data/db/skillIds.gd` (não edite; o `Enums.Skill` aponta para ele, como o `Item`).
- Colunas (descritas no topo da tabela): `id`, `key` (o nome no enum), `name` (em inglês, como o dos itens: o `getSkillName` o traduz pelo `locale/`, porque o `skills.tsv` está em `translations_pot_files`), `kind` (`basic`, `school`, `class`, `active`, a usada por uma magia, e `passive`; só para quem lê a tabela), `maxLevel` (o `max` do `skill_db.txt`; vazio = sem limite) `requires` (o key da skill de que esta depende; vazio = nenhuma) `stats` (os atributos mínimos, `{INT: 10, VIT: 20}`, que podem usar o nível: `{INT: 5 + 5 * lv}`; vazio = nenhum) e `start` (o nível com que o personagem novo começa; vazio = sem a skill; hoje o Emote e o Trade, que o script do início do TMW-BR dava, `npc/000_Inicio/warp_controlado.conf`). As skills de uma classe são a dela e as que dependem dela, direta ou indiretamente (`Registry.skillTree(Skill.druida)`): é o que o Grimorium Verde lista. O `setSkill` não confere o `requires` nem o `stats`: quem ativa ou sobe a skill confere antes com o `player.canLearnSkill` (o Grimorium Verde).
- O autoload `db` entrega as linhas (`TsvTable.rowsOf`, fora do editor) ao `Registry.setupSkills`, que lê o `name`, o `maxLevel`, o `requires` e o `stats` (`docs/gdmana.md`, "Personagem").
- **Nova skill:** uma linha na tabela, e a reimportação regera o `skillIds.gd` (fora do editor, `godot --headless --path . --import`). A magia que a usa vai no `skillCasts.tsv`. O nome entra no `locale/pot.pot` ao gerar o POT no editor, e o ícone, no `client-data/skills.xml`.

## `server-data/db/skillCasts.tsv`

- As magias, uma linha por magia: hoje as 7 de classe do TMW-BR (`magic.conf:600`): `#hulk`, `#flame`, `#summon-sukeruton`, `#lum`, `#tsukuru-doku`, `#summon-tenshi` e `#traslar`; e a nova `#versi` (o druida toma a forma do monstro, pela skill `versipellis`). Importada como "Tabela TSV" (`TsvTable`): o autoload `db` entrega as linhas (`TsvTable.rowsOf`, fora do editor) ao `Spell.readRows` (`docs/gdmana.md`, "Magias"). A linha com erro fica de fora, com o erro no Output (`Spell, magia <key>: ...`).
- Colunas (descritas no topo da tabela): `key`, `word` (o que se diz no chat), `skill` (o nome no enum `Skill`), `level`, `target` (`none`, `player`, `otherPlayer`, `mob`, `being`), `catalysts`, `components`, as fórmulas `mana`, `castTime`, `range` e `require`, e o `effect`.
- Do original: `CATALYSTS`, `COMPONENTS`, `MANA` e `CASTTIME` têm coluna própria; `REQUIRE skill(caster, X) >= n` vira `skill` + `level`; `REQUIRE rdistance(...) <= n` vira `range`; `REQUIRE alvo <> caster` vira o `target` `otherPlayer`; o resto do `REQUIRE` vai no `require`. Os `sfx` ficam de fora.
- O `effect` está escrito com os comandos do lançamento (`docs/gdmana.md`, "Magias"). Só o `instaHeal` e o `monTransform` existem: as magias com os outros ainda não saem.
- Os itens das magias (os grimórios, 3207 a 3212, e os componentes) vieram do `item_db.txt` para o `items.tsv`. Os grimórios ainda não se usam: o uso deles é o `openGrimorium` (`npc/functions/livros/book_Grimoriums.conf`), um script a portar.

## `server-data/db/mobs.tsv`

- O `mob_db.txt` do TMW-BR em TSV: uma linha por monstro, as colunas na ordem do eAthena em camelCase, com `key` no lugar do `Name`.
- Os comentários originais estão no topo, como `# @coluna:`, completados pelo código do eAthena do TMW-BR (`~/.local/src/tmw-br-dev/eathena/src/map/mob.c`, linhas "Servidor:"). Os monstros desativados no original estão lá como `#1311...`.
- As colunas depois do `drop8Per` seguem o que o `mob.c` lê (o `mob_readdb`), e não o cabeçalho original (`mexp` onde ele dizia `Item1`). As 5 que o servidor não usa foram tiradas (`range2`, `range3`, `expPer` e as duas antes das mutações), e todas as colunas têm tipo. O `jobExp` também saiu: a exp da profissão, num jogo que a tenha, sai da exp na recompensa (`docs/combate.md`, "Recompensa").
- **Valores que não são os do TMW-BR:** o ataque do Tufo (16–22; era 6–10), do Trasgo Rosa (18–25; era 7–15) e do Cogumelo (14–19; era 10–13), e a vida do Trasgo Rosa (400; era 500). Com os de lá, a defesa do jogador anulava quase todo golpe deles, e o Trasgo de Fogo, de nível 20, era mais perigoso.
- É importado como "Tabela TSV" (`TsvTable`, do tsvEditor). O autoload `db` entrega as linhas (`TsvTable.rowsOf`, fora do editor) ao `MobRes.readRows` (`docs/combate.md`).

## `server-data/db/mobsQuest.tsv`

- As contagens das quests de caça, uma linha por monstro e quest: `quest` e `state` (a quest, pelo nome no enum `Quest`, e os estados em que a morte conta, separados por vírgula), `mob` (a classe), `counter` (a quest que guarda a contagem), `count` (o máximo), `aviso` (avisa na primeira morte e a cada tantas; vazio, a cada uma) e `map` (só neste mapa; vazio, em todos). O autoload `db` lê as linhas (Tabela TSV) e conta na recompensa (`docs/combate.md`, "Recompensa"). A linha com erro fica de fora, com o erro no Output.
- Quest nova de caça: uma linha, sem script de mapa. Hoje, as do `_mobs.txt` do 007 do TMW-BR, todas com `map` 007, como lá (os spawns de outros mapas não contavam).

## `server-data/db/mobsDruida.tsv`

- Os companheiros do druida, uma linha por monstro: `mob` (a classe), `ovo` (o item que o chama, pelo nome no enum `Item`; os dois são `!unique`, `docs/ferramentas.md`), `niveis` (quantos níveis ele sobe acima do da classe) e o atributo no nível máximo: `vidaMax`, `ataqueMax` (o `atk2`; o `atk1` vai na proporção), `defesaMax` (o `def`) e `dexMax`. Vazio = não sobe ou não evolui. As regras: `docs/combate.md`, "Servos".
- O autoload `db` entrega as linhas (`TsvTable.rowsOf`, fora do editor) ao `ITEM_OvoMonstro.setup` e registra o uso e a variável de exp de cada ovo. A linha com erro (monstro ou ovo desconhecido ou repetido, número inválido) fica de fora, com o erro no Output.
- **Novo companheiro:** o ovo no `items.tsv` (tipo 5, companheiro) e no `client-data/items.xml`, e uma linha aqui. Nenhum script muda.

## `server-data/db/shops.tsv`

- As lojas dos NPCs que vendem pelo gold (os `_shops.txt` do TMW-BR), uma linha por loja e item: `shop` (a key, que o script passa ao `shop()`), `item` (pelo nome no enum `Item`), `price` (por quanto vende; `-N` = N vezes o `price` do `items.tsv`; vazio = não vende), `sell` (quanto paga; `-N` = N vezes o que o item vale; `0` = não compra; vazio = o que ele vale) e `condition` (texto livre; vazio = sempre). O autoload `db` entrega as linhas ao `Shop.addTable`. A linha com erro (item desconhecido, número inválido, key que já está em outra tabela) fica de fora, com o erro no Output. As regras: `docs/gdmana.md`, "Lojas".
- **Outra moeda:** uma tabela por moeda, com as mesmas colunas (ex.: `shopsConcha.tsv`), registrada no `GameDb` com a moeda e a taxa: `Shop.addTable(linhas, Item.concha, 100)` (uma concha vale 100 de gold). A taxa converte o `-N` e o que a loja paga pelos itens sem `sell` (o item da região vai com um `sell` valorizado, e os comuns saem pela taxa). Sem taxa, a loja só compra os itens com `sell`, e o `-N` é erro. A moeda da tabela vira moeda em todas as lojas: as outras só a compram com o `sell` (`docs/gdmana.md`, "Lojas").
- A `condition` não é conferida: ela só vale porque o script a passa ao `shop()`. Variação por nível, quest ou classe é uma linha com condição, e o script decide quando passá-la, de preferência numa função, que vale também na hora da compra (`shop(&'lady', _condicoes)`).
- Hoje, as lojas do 007 (Nestor) e do 007-4 (Lady, Mina e Ravino), na ordem do original.

## `server-data/db/exp.txt` e `statpoint.txt`

Do `db/` do eAthena do TMW-BR (`themanaworld-br/eathena-data/db/`), um número por linha: a exp que cada nível pede para o próximo (o nível com 0 é o último, o 99) e os pontos de atributo de cada nível (para o `resetStatus`). O `exp.txt` original tem 14 colunas, os grupos de classe do Ragnarok (7 de exp base e 7 de profissão); no TMW todo personagem é Novice, então ficou só a 1ª (as outras nunca valeram no TMW-BR, que trocou a exp de profissão por fórmula). O `setupLevels` ainda aceita o formato de 14 colunas, lendo a 1ª. A curva é a mesma do TMW (tmwa) até o 98 e a do Moubootaur Legends até o 60. O autoload `db` passa os dois ao `PlayerServer.setupLevels` (`docs/gdmana.md`, "Personagem").

## NPCs do TMW-BR (`server-data/npcsTmwBr/`)

Mapas 007 e 007-4, versão de 16/06/2012, com o `.conf` original ao lado. Uma cena `Map` por pasta (a raiz se chama como o mapa, `007` e `007-4`, e tem os `WarpNode` do `_warps.txt`). Falas em pt-BR sem `l()`; os itens deles estão no `items.tsv` (ids originais) e as quests no `Enums` (com o enum `Mask1`, os bits do `questMask1`).

**Dicas do Oráculo** (`NPC_Oraculo`, na 007-4): o NPC que dá uma quest escreve a própria previsão em `func _dica() -> String`, pelo estado do jogador. O Oráculo só prevê o que está disponível ao jogador: a `_dica()` devolve `''` se a quest acabou ou se faltam os pré-requisitos dela (o Gismo, só para quem é caçador de necromantes), e o Oráculo só pergunta aos NPCs ligados (`isNpcEnabled`) dos mapas carregados, na cópia do jogador, e fala na ordem dos mapas e dos nós. Hoje: Camélia, Cornélia, Pablo e Gismo. As previsões do original para NPCs ainda não portados estão no cabeçalho do `oraculo.gd`.
