---
name: portar-npc
description: Porta um NPC (ou um script de item) do eAthena/Hercules para o gdMana, do original ao teste. Use quando o usuário pedir para portar, converter ou trazer um NPC, placa, baú, quest ou arquivo .conf/.txt do TMW-BR, do Evol ou do Moubootaur Legends, ou todos os NPCs de um mapa.
argument-hint: <nome do NPC, arquivo original ou pasta do mapa>
---

# Portar um NPC para o gdMana

Pedido: $ARGUMENTS

Os detalhes da API não estão aqui. Antes de escrever, leia:

- `docs/comandos.md`: o equivalente de cada comando;
- `docs/gdmana.md`, "API de diálogo" (e a seção do que o NPC usa: toque, quests, itens, warp);
- `docs/combate.md`, "Monstros nos scripts", só se ele cria ou conta monstros;
- `CLAUDE.md`, "Convenções".

Se o comando não está no `docs/comandos.md`, veja o que ele faz em `docs/COMANDOS_HERCULES.md`.

## 1. Achar o original

| Origem | Onde está | Destino | Falas |
|---|---|---|---|
| TMW-BR | `~/.local/src/themanaworld-br/`, pasta `eathena-data/npc/<mapa>/` | `server-data/npcsTmwBr/<mapa>/` | pt-BR, **sem** `l()` |
| Evol / ML | Os scripts não estão clonados: peça o arquivo ao usuário | `server-data/npcs/` (uso de item: `server-data/npcs/items/`) | inglês, em `l()`/`lg()` |

- **Versão do TMW-BR:** o projeto usa a de 16/06/2012 (commit `ca9f2a08`), e o clone está em 2013. Leia e copie por ela: `git -C ~/.local/src/themanaworld-br show ca9f2a08:eathena-data/npc/<mapa>/<arquivo>`. Se o arquivo só existe depois, use o mais novo e avise.
- Alguns arquivos são ISO-8859-1: confira com `file -i` e converta com `iconv`.
- O original vai ao lado do `.gd`, sem mudanças. Confira antes se ele já está lá e se o NPC já foi portado.
- Um arquivo pode ter vários NPCs. Os iguais, que só mudam o texto ou o número, viram um script só, com um `@export` (ex.: `placas.gd`).
- NPC com o cabeçalho comentado no original fica de fora, com uma linha no cabeçalho do `.gd` dizendo isso.

## 2. Levantar o que ele usa

Leia o script inteiro e desenhe o fluxo antes de escrever. Anote:

- **Itens** (`getitem 3022`): confira cada id em `server-data/db/items.tsv` (`grep -P '^3022\t'`). Se falta, siga `docs/dados.md`, "Novo item". `zeny` é `Item.gold`.
- **Variáveis permanentes** (`QUEST_x`, sem `@` nem `$`): são quests no `server-data/db/enums.gd`. Procure antes de criar. A nova leva o próximo número e o nome original no comentário. `QUEST_xTime` não vira outra quest: é a hora dela (`getQuestTime`).
- **`QUEST_MASK1 & MASK1_X`:** `getQuestBit(Quest.questMask1, Mask1.X)`.
- **`@var`:** local, se só vale nesta conversa; `player.temp['x']`, se outro NPC ou outra conversa lê.
- **`callfunc`:** a função está em `npc/functions/`. Pequena e só deste NPC, porte junto. Usada por muitos, pergunte antes de criar uma versão comum.
- **Quem mais mexe na mesma quest:** `git -C ~/.local/src/themanaworld-br grep -l QUEST_x ca9f2a08 -- eathena-data`. Se a quest depende de algo não portado (outro NPC, um monstro), avise no resumo.

## 3. Escrever o `.gd`

Modelos para copiar o estilo:

| Caso | Arquivo |
|---|---|
| Falas e menu simples | `server-data/npcsTmwBr/007_PraiaPorto/igor.gd` |
| Menus em laço, compra, submenus | `server-data/npcsTmwBr/007_PraiaPorto/magico.gd` |
| Muitos `goto` que se cruzam | `server-data/npcsTmwBr/007-4_VilaPescadores/camelia.gd` |
| Área de toque, NPC invisível | `server-data/npcsTmwBr/007_PraiaPorto/regras.gd` |
| Evol, com `l()` e narração | `server-data/npcs/sailors.gd` |
| Uso de item | `server-data/npcs/items/croconut.gd` |

Escolha a forma pelo `goto` do original:

- o rótulo só é alcançado de um lugar: escreva no lugar, com o nome dele num comentário (`# _semGrana`);
- volta para o mesmo menu: `menuLoop` com `.exit()` nas opções que saem;
- é alcançado de vários lugares: nó do `flow()`, e `goto _x` vira `return _x`.

Os erros mais comuns:

- **Índice do menu:** no eAthena começa em 1, aqui em 0. Confira pelo texto da opção, não pelo número.
- **Menu que cai direto:** a opção com `-` continua na linha de baixo do `menu`. Siga o código até o `close`, porque ela pode cair no rótulo seguinte.
- **`next;`:** quase todos somem. Fica `await next()` só antes de um efeito que deve esperar a leitura (item, cura, warp, câmera).
- **`await`:** função que pausa (tem `select`, `menu`, `next`, `close` ou `sleep` dentro) precisa dele em toda chamada.
- **`menu` e o retorno:** o `menu` ignora o que a função da opção devolve. Num nó do `flow()`, a opção que salta fica sem função e o salto vem depois: `if _op == 2: return _curar`.
- **Sem lambda** nas opções: função com nome, ou `funcao.bind(arg)`.
- **Pagar e receber:** `changeItems({...}, {...})`, que confere o pagamento e troca de uma vez, no lugar de `countitem` + `delitem` + `getitem`.
- **Inventário cheio** (`@inventorylist_count`, o rótulo `L_Lotado`/`_cheio`): `if not checkItems({}, {Item.x: n})` antes de dar (ou `checkItems(paga, recebe)` antes do `changeItems`), com a fala do original. O `addItem` e o `changeItems` não recusam o que não cabe: deixam cair no chão.
- **Gênero:** um texto só, com variáveis (`setTextVars({'o': g('a', 'o')})` e `Obrigad{o}`), e não o menu repetido para cada sexo. O feminino vem primeiro.
- **Falas sem aspas** no original costumam ser narração: `narrator()`.
- **`rand`:** `rand(3)` dá 0, 1 ou 2, como no original. Se ele tem uma quarta opção que nunca sai, mantenha o comportamento e comente.

O texto: corrija ortografia e acentos, mas não reescreva, corte nem invente falas. Ideias para melhorar a conversa vão no resumo, para o usuário decidir.

Comando sem equivalente fica comentado no lugar dele (`#emotion(7)`), e o que muda o resultado do NPC leva `##fixme:` com o motivo. Não crie comando novo no gdMana por conta própria: diga no resumo qual faltou. **Os portes antigos comentam comandos que já existem hoje** (`message`, `npctalk`, `warp`): decida pelo `docs/comandos.md`, e não pelo que os outros NPCs fazem.

Defeito do original (rótulo que não existe, condição trocada): conserte se a intenção é clara, com um comentário de uma linha. Se há dúvida, mantenha e avise.

## 4. Pôr no mapa

1. Rode `godot --headless --path . --import`, que registra a classe e cria o `.gd.uid`.
2. Na cena do mapa (`.tscn`, com o Edit), acrescente três partes, copiando um NPC vizinho: o `ext_resource` do script (com o uid do `.gd.uid`), o `sub_resource` com o script, e o nó `ScriptNode`, filho da raiz.
3. Do cabeçalho `007-4.gat,97,26,0 script Camélia 119,{` saem:
   - `position` = `Vector2(97 * 32, 26 * 32)`, já calculado;
   - `displayName` = `"Camélia"`, o nome mostrado;
   - `sprite` = 119. Confira se o id existe em `client-data/npcs.xml`. A classe `0` é invisível e vai assim mesmo (`sprite = 0`); com `-1`, omita o `sprite`;
   - `touchSize`, se houver `xs,ys` (`311,4,4`): cada um vezes 2, mais 1 (`Vector2i(9, 9)`).
4. O nome do nó é o `npcId`, em camelCase e sem acento (`banqueiroJonas`).

Se o usuário está com a cena aberta no editor, ela pode sobrescrever a sua edição ao salvar: lembre de recarregá-la.

Se o mapa ainda não tem cena, pare e combine com o usuário: é outra tarefa (`.tmx`, paredes, warps e monstros).

Script de uso de item não vai no mapa: entra no `useScripts` do `server-data/db/gameDb.gd`.

## 5. Testar

Primeiro, a compilação: `godot --headless --path . --check-only --script res://<arquivo>.gd`.

Depois, o simulador desta skill, que conversa com o NPC no mapa real, sem criar cena de teste:

```
godot --headless --path . res://.claude/skills/portar-npc/simular.tscn -- \
  res://server-data/npcsTmwBr/007-4_VilaPescadores/vilaPescadores.tscn \
  npc=camelia escolhas=0,0,0 quests=bauCamelia:1 horas=bauCamelia:200 \
  npc=bau repete escolhas=0 \
  npc=camelia escolhas=2 quests=bauCamelia:1 sexo=m
```

- Cada `npc=` é uma conversa com um jogador novo. Com `repete`, o jogador é o da anterior, com as quests e os itens dele. As outras chaves (`itens`, `skills`, `atributos`, `nivel`, `toque`, `lang`) estão no topo do `simular.gd`.
- Sem `escolhas`, a simulação falha no primeiro menu, mas mostra as opções: serve para descobrir os índices.
- Os índices são os das opções **mostradas**.

Cubra cada estado da quest, cada opção de menu, a falta de item ou dinheiro e os dois sexos, se o texto muda. Compare o caminho com o original, e não só o "ok" do final: o simulador não sabe qual era a fala certa. Procure também `ERROR` e `WARNING` na saída, porque erro de script nem sempre conta como falha.

Uso de item, warp para outro mapa e eventos de monstro o simulador não cobre. Para o item, use um cenário da `testeGodette`. Para os outros, veja `docs/cenas-de-teste.md`.

Por fim, rode a `testeGodette.tscn` (comando no `CLAUDE.md`), se mexeu em algo além do NPC novo. Só acrescente cenários nela se o NPC usa o gdMana de um jeito que nenhum outro usa.

## 6. Traduzir (só os que usam `l()`)

Regere o `server.pot`, rode o `msgmerge` (comandos no `CLAUDE.md`, "Executando") e preencha as entradas novas do `server-data/locale/pt_BR.po`. Confira com `msgfmt --check -o /dev/null server-data/locale/pt_BR.po` e rode o simulador de novo: as falas devem sair em português.

## 7. Fechar

Confira o `git status`: só devem aparecer o `.gd`, o `.gd.uid`, o original, a cena e, se for o caso, `enums.gd`, `items.tsv`/`itemIds.gd` e os de tradução. Não faça commit sem o usuário pedir.

No resumo, diga:

- o que foi portado e quais caminhos você simulou;
- o que ficou comentado ou com `##fixme`, e o que o jogador perde com isso;
- os defeitos do original que você consertou ou manteve;
- o que o usuário precisa conferir na tela (o sprite, a posição, o tamanho das falas na caixa).
