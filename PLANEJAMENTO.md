# Planejamento: sistema de NPCs em GDScript

Objetivo: escrever NPCs em GDScript **com a mesma cara de um script eAthena** (diálogo linear, `next`, `select`, quests), mas **sem as dores do eAthena** (rótulos e `goto`, variáveis soltas, reiniciar o servidor para testar, erros sem pista de onde vieram).

**Decisão de arquitetura:** _escrever_ como eAthena, _executar_ como Godot. A API (`dialog`, `next`, `select`/`response`, `getQuest`/`setQuest`) imita o eAthena, e o `await` faz o papel da corrotina do eAthena. O NPC não imprime, não desenha e não usa rede: só conversa com um **canal de diálogo**. Como no eAthena, **o script roda no servidor e o cliente só mostra**.

Versão: **Godot 4.7.2**.

---

## 1. Como funciona hoje

### 1.1 As peças

| Arquivo | Papel |
|---|---|
| `npcs/enums.gd`, `npcs/npcBase.gd` | Do jogo: `Enums` (enums `Quest`, `Item`) e `NpcBase`, a base dos NPCs que dá nome aos enums. |
| `addons/gdMana/registry.gd` | `Registry`: o gdMana só vê ids; o jogo entrega os enums e a tabela com `Registry.setup()` (no autoload `db`, `npcs/itemDb.gd`). |
| `npcs/itemTable.gd` + `addons/gdMana/itemRes.gd` + `db/*.tres` | Registro de itens (`name`, `desc`). |
| `addons/gdMana/scriptRes.gd` | **Base de todo NPC e uso de item** (`ScriptRes`): `dialog`, `narrator`, `next`, `close`, `select`, `response`, `op`/`opif`, quests, erros. |
| `addons/gdMana/option.gd` | `Option` devolvida por `op()`/`opif()`. |
| `addons/gdMana/dialogChannel.gd`, `consoleChannel.gd`, `simulatedChannel.gd` | Contrato com quem mostra a conversa e suas implementações. |
| `npcs/*.gd`, `npcs/items/croconut.gd` | NPCs portados e script de uso de item. |
| `addons/gdMana/scriptNode.gd` / `addons/gdMana/map.gd` | `ScriptNode`, nó que põe um NPC no mapa (recurso embutido na cena) / o mapa, que registra os `ScriptNode` filhos pelo nome do nó. |
| `addons/gdMana/playerServer.gd` | `PlayerServer`: quests, itens, `channel`, cópias dos NPCs (`copies`) e `simulate()`/`simulateItem()`. |
| `testes/testeGodette.tscn` | Cena de teste com `p1`, `p2`, os NPCs e os **cenários de simulação**. |

### 1.2 O caminho de uma conversa

```
Map._ready() → registra cada ScriptNode pelo nome do nó; visíveis → _onInit()
await p1.talkNpc("npcGodette")
 └─ já conversando? → false
 └─ p1.copyOf(original)   (1ª vez: duplicate() guardado em p1.copies)
     └─ cópia.converse(p1) → _onStart() na 1ª vez → _onTalk() → endTalk()
```

- **Cada jogador conversa com uma cópia do NPC** (variáveis comuns = `.@vars`). `original` aponta para o recurso compartilhado (= `.vars`).
- **Quem guarda as cópias é o jogador** (Node), nunca o Resource original, e **nenhum Resource guarda `self`** (`original` é um getter). Senão forma ciclo de referências (`RefCounted` não tem coletor de ciclos) e vaza. Ao trocar de mapa, `player.forgetCopies()`.
- Sobrescreva `_onInit()` (sem jogador: pausas dão erro), `_onStart()`, `_onTalk()` e, nos itens, `_onUse()`.
- **Uma conversa por vez:** `talkNpc()`/`useItem()` devolvem `false` se já está conversando. Sinal `player.talkEnded(npc, cancelled)`.

### 1.3 Comandos (colinha)

| Comando | O que faz | eAthena |
|---|---|---|
| `dialog("{Nome}: texto", ...)` | Falas. **Não pausa.** Antes de `": "` é o falante. | `mes`, `mesn`, `mesq` |
| `narrator("texto", ...)` | Narração sem falante (legenda). **Não pausa.** | `narrator(...)` |
| `setDialogVar('Elmo', tr('Elmo'))`, `{player}` | Variáveis nos textos. | `sprintf`, `strcharinfo(0)` |
| `await next()` | Pausa até o jogador ler. Só antes de um efeito (ver 1.3.1). | `next;` |
| `await close()` | "Fechar" e espera; o script continua. | `close2;` |
| `await select('A', 'B')` | Índice a partir de 0; `''` esconde. | `select` |
| `await response(op(...), opif(cond, ...), 'texto')` | Opções com falas, chaves ou `Callable`. Devolve o retorno do `Callable` (se não for `null`), senão a chave, senão o índice original. | `select` / `menu` |
| `getQuest/setQuest/hasQuest/delQuest` | Quests (pelo **nome** do enum). | `getq` / `setq` |
| `questStateError(Quest.x)`, `error(msg)` | Erros com arquivo e linha do NPC (ver 1.7). | `mesc(..., 1)` à mão, `debugmes` |

#### 1.3.1 Pausar não é paginar

- **Paginar** é papel do canal (só o `UiChannel`, no cliente, sem ida ao servidor).
- **Pausar** (`next`/`close`) segura o script antes de um efeito: item, quest, câmera, warp, timer.
- Ao portar, descarte os `next;` que só separam falas: é isso que deixa o TMW lento. Opções já esperam o jogador, não precisam de `next()` antes.

> ⚠️ `next()`, `close()`, `response()`, `select()` e funções que os chamem exigem `await`. `missing_await = Error` pega isso **só quando a Godot sabe o tipo** (não pega `Callable.call()`, variáveis sem tipo, `_onTalk()` sobrescrito). Para não esperar de propósito: `@warning_ignore("missing_await")`.

### 1.4 Canal de diálogo

O canal (`DialogChannel`) sobrescreve `begin`, `showLines(lines)`, `showNext`, `showClose`, `showOptions(options)`, `end` e responde com `advance()`, `choose(i)` ou `cancel()`. Resposta fora de hora ou índice inválido é ignorado.

Prontos: `ConsoleChannel` (avança sozinho, escolhe `defaultChoice`) e `SimulatedChannel`. Faltam `UiChannel` (Fase 7) e `NetChannel` (Fase 8).

### 1.5 Cancelamento (não mexer sem reler)

- `player.cancelTalk()` **descarta a cópia do NPC** do jogador. A Godot cancela os `await` pendentes do objeto liberado (inclusive em timers). A próxima conversa começa com cópia nova.
- Todas as corrotinas da conversa pertencem à cópia; fora `copies`, o `PlayerServer` não guarda referência a ela.
- **Limitação:** se algo segurar a cópia (ex.: lambda guardado), ela não é liberada e o script fica preso no próximo `next`/`close`/`response`.
- Na 4.6.x isso vazava 1 objeto por nível de `await` (corrigido na 4.7, godotengine/godot#117053). Não voltar para a 4.6.

### 1.6 Jogador simulado

```gdscript
var sim := await p1.simulate('npcNarrator', [0, 2, 1])
var sim2 := await p1.simulateItem(Enums.Item.croconut, [0, 1])   # useItem
print(sim.ok, sim.error, sim.transcript)
```

- Escolhas = índices entre as opções **mostradas**. Escolhas que acabam, índice inválido ou escolhas sobrando = falha.
- `sim.transcript` é texto puro: falas, `[next]`, `[close]`, opções, `→` escolhida, `[quest] nome: antes → depois`, `[item] nome: antes → depois`, `[fim]`/`[cancelado]`.
- Na `testeGodette.tscn`, cada cenário é um `Dictionary` (`nome`, `player`, `npc` ou `item`, `quests`, `items`, `itemsFim`, `escolhas`, `comeca`); quests e itens zerados antes de cada um, `itemsFim` diferente do inventário final = falha, `comeca = false` espera que a conversa nem comece; `SO` filtra pelo nome; `IDIOMA` fixa o locale.

### 1.7 Erros e depuração

- Erros do motor e `questStateError` saem com `em res://npcs/<npc>.gd:<linha>` (primeiro quadro de `get_stack()` fora da pasta do gdMana). Em `addons/gdMana/`, use `error(msg)` ou `ScriptRes.scriptLocation()`. Só funciona em build de editor/debug.
- **Listagens:** `map.listNpcs()`, `db.listItems()`, `player.listQuests()`, `player.listItems()`.
- **Vazamentos:** a `testeGodette.tscn` deve sair sem `ObjectDB instances leaked`. Se voltar, rode com `--verbose`, ou use o ObjectDB Profiler (snapshot no começo e depois do resumo, *Diff Against*; em *Inbound References* aparece quem segura a cópia).

---

## 2. O que falta fazer

**Já feito:** fases 0 a 2 (canal, pausas com `await`, cancelamento, simulador e cenários), `Option`, tipagem, `narrator()`, pausar ≠ paginar, erros com linha, listagens, idioma fixo no teste, cópias guardadas pelo jogador (sem vazamentos) e NPCs como recurso embutido na cena.

### Fase 4: dados do jogador (próxima)

- [x] **Inventário** em `PlayerServer`, trazendo de `addons/gdMana/npc.txt` (`TItem` → `Enums.Item`): `countItem`, `addItem`, `delItem`, `delAllItem`, `checkItems`, `changeItems(take, give)` (troca atômica, quantidades sempre positivas). Sinal `itemChanged` (anotado pelo simulador). Ainda sem limite de itens.
- [x] Atalhos no `ScriptRes` (`countItem`, `addItem`, `delItem`, `delItemAll`, `checkItems`, `changeItems`), como `getQuest`/`setQuest`, e `getItemName` (nome traduzido).
- [x] Trocar os stubs do Croconut pelas funções reais. O croconut só é gasto ao abrir/destruir (no eAthena, gasto ao usar e devolvido com `getitem`). Das armas, só `knife` e `trainingGladius` existem; as outras 3 opções estão comentadas.
- [x] `useItem(Item.x)` confere se o jogador tem o item. O item aponta para o script: `ItemRes.useScript` = nome do `ScriptNode` (como o `doevent` do item_db). `simulate` não tem flag de item; para itens há `simulateItem`.
- [x] **Flags** como bits de quest: `getQuestBit`/`setQuestBit` (bit 0 a 63, números soltos; o script cria enum próprio se quiser). `Const.Flag` e `flag_data` removidos. Quests fora do enum agora dão erro com a linha do NPC.
- [ ] **Salvar e carregar** quests e itens (JSON ou `ConfigFile`), pelo nome do enum. ⚠️ O JSON da Godot lê números como `float`: valores acima de 2^53 (bits 53 a 63) perdem precisão. Use `ConfigFile`/`var_to_str` ou grave as quests como texto.

### Fase 3: conforto ao escrever NPC

- [ ] **Lambdas no `op()`** (`op(tr("Yes."), func(): dialog(...))`) no lugar de funções avulsas.
- [ ] **Comandos de eAthena que faltam**, conforme os portes pedirem: `warp`, `savepoint`, `setcamnpc`/`restorecam`, `addtimer`/`deltimer` (`onSlow` do Elmo), `isLegacyAccount`, `displayBottom`, `npcTalk3`. Primeiro como stubs.

### Ferramentas (opcionais)

- [ ] Testes automáticos (GUT/gdUnit4) comparando `sim.transcript` com o esperado.
- [ ] Botão "Testar conversa" no inspetor do `ScriptNode` (`@export_tool_button`, exige `@tool`).
- [ ] Contagem automática de objetos (`Performance.OBJECT_COUNT`) antes/depois dos cenários.
- [ ] Verificador de `await` esquecido em chamadas dinâmicas (só se causar bug real).

### Fase 6: tradução

- [x] `EditorTranslationParserPlugin` para ler os `.tres` de `db/` e eliminar o `gen_items.gd`. Feito em `addons/trGenerator/itemParser.gd` (assinatura da 4.7: `_parse_file(path) -> Array[PackedStringArray]`, cada entrada `[msgid, msgctxt, plural, comentário, linha]`). Os `.tres` precisam estar em `translations_pot_files`; o `_customize_strings` avisa se um item do `ItemTable` ficou de fora.
- [x] Itens numa tabela só: `db/items.tsv`, editado na aba TSV (`addons/tsvEditor/`) e importado como `ItemTableRes` (`addons/itemImporter/`), que também gera o enum `Item` (`npcs/itemIds.gd`). Os `.tres` de `db/` saíram; o `itemParser` lê a tabela, e `translations_pot_files` tem uma entrada só para todos os itens.
- [x] `trGenerator` fundido no `itemImporter` (os dois cuidavam da tabela de itens): um `EditorPlugin` só registra o importador e o `itemParser`. O aviso de tabela fora de `translations_pot_files` não usa mais o `ItemTable` do jogo: procura os `.tsv` importados como `gdmana.item_table`.
- [ ] Registrar automaticamente os scripts de `npcs/` em `translations_pot_files`. Para os itens isso não é mais preciso.
- [ ] Separar os dados de cliente do item (ícone, sprite ao equipar) quando houver cliente: por enquanto `icon`/`visual` são só caminhos no `ItemRes`, que o servidor não carrega.
- [ ] Gênero (`lg()`): `tr("texto", "female")`. Plural: `tr_n(...)`.

### Fase 7: interface de diálogo

- [ ] **`UiChannel`** com `RichTextLabel` (BBCode no lugar do `mesc`), paginação no cliente, máquina de escrever (`visible_ratio` + `Tween`), botões de opção.
- [ ] Tag `[item=13.croconut]` (de `db.getItemTag`) como link clicável (`[url]` + `meta_clicked`).
- [ ] `Tween.tween_await()` (4.7) para cutscenes esperando o jogador.

### Fase 8: servidor e rede

- [ ] Scripts de NPC **só no servidor**. **`NetChannel`** nos Nodes (`PlayerServer`, mesmo `NodePath` no cliente e no servidor), só com textos e números:

  | servidor → cliente | cliente → servidor |
  |---|---|
  | `showLines`, `showNext`, `showOptions`, `end` | `advance()`, `choose(index)` (servidor confere o índice) |

- [ ] Desconexão/saída do mapa → `cancelTalk()`; tempo limite para diálogo aberto (AFK).
- [ ] *(Depois)* Separar definição e conversa: cada conversa como `RefCounted` próprio em vez de `duplicate()` do Resource.
- [ ] Transporte (ENet/WebSocket/WebRTC), `MultiplayerSpawner`/`Synchronizer`, servidor dedicado headless. Limite: uma `SceneTree` por processo (vários mapas exigem controle de visibilidade ou um processo por mapa).
- [ ] Rever o autoload `server` (`testes/server.tscn`), carregado em todas as cenas, inclusive as 3D.

## Ordem sugerida

1. **Fase 4** (falta salvar e carregar).
2. **Fase 3** e ferramentas, conforme o incômodo aparecer ao portar mais NPCs.
3. **Fases 6, 7 e 8**, quando o sistema sair do console.
