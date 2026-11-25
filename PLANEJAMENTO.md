# Planejamento: sistema de NPCs em GDScript

Objetivo: escrever NPCs em GDScript **com a mesma cara de um script eAthena** (diálogo linear, `next`, `select`, quests), mas **sem as dores do eAthena** (rótulos e `goto`, variáveis soltas, reiniciar o servidor para testar, erros sem pista de onde vieram).

**Decisão de arquitetura:** _escrever_ como eAthena, _executar_ como Godot. A API imita o eAthena e o `await` faz o papel da corrotina. O NPC só conversa com um **canal de diálogo**: **o script roda no servidor e o cliente só mostra**.

Versão: **Godot 4.7.2**.

---

## 1. Como funciona hoje

### 1.1 As peças

| Arquivo | Papel |
|---|---|
| `addons/gdMana/scriptRes.gd` | `ScriptRes`, base de todo NPC e uso de item: diálogo, pausas, quests, itens, erros. |
| `addons/gdMana/registry.gd` | `Registry`: o gdMana só vê ids; o jogo entrega enums e tabela com `Registry.setup()` (autoload `db`). |
| `addons/gdMana/*Channel.gd` | Contrato com quem mostra a conversa (`DialogChannel`) e as implementações `ConsoleChannel`/`SimulatedChannel`/`UiChannel`. |
| `addons/gdMana/dialogBox.*` | `DialogBox`: a caixa de diálogo do cliente (paginação, máquina de escrever, botões). |
| `addons/gdMana/scriptNode.gd`, `map.gd` | Nó que põe um NPC no mapa (recurso embutido) e o mapa que os registra pelo nome do nó. |
| `addons/gdMana/playerServer.gd` | Quests, inventário, `channel`, cópias dos NPCs, `simulate()`/`simulateItem()`. |
| `npcs/` | O jogo: `Enums`, `NpcBase`, `ItemTable`, `ItemDb` e os NPCs portados. |
| `db/items.tsv` | Tabela de itens (aba TSV), importada como `ItemTableRes`; gera `npcs/itemIds.gd`. |
| `testes/testeGodette.tscn` | Cenários de simulação. |

### 1.2 O caminho de uma conversa

```
Map._ready() → registra cada ScriptNode; visíveis → _onInit()
await p1.talkNpc("npcGodette")
 └─ já conversando? → false
 └─ p1.copyOf(original) → cópia.converse(p1) → _onStart() (1ª vez) → _onTalk() → endTalk()
```

- **Cada jogador conversa com uma cópia** do NPC (= `.@vars`); `original` é o recurso compartilhado (= `.vars`).
- **Quem guarda as cópias é o jogador**, e nenhum Resource guarda `self` (`original` é getter): senão forma ciclo e vaza. Ao trocar de mapa, `player.forgetCopies()`.
- **Uma conversa por vez:** `talkNpc()`/`useItem()` devolvem `false` se já está conversando. Sinal `talkEnded(npc, cancelled)`.

### 1.3 Pausar não é paginar

- **Paginar** é papel do canal (só o `UiChannel`, no cliente).
- **Pausar** (`next`/`close`) segura o script antes de um efeito: item, quest, câmera, warp, timer. Ao portar, descarte os `next;` que só separam falas.

> ⚠️ `next()`, `close()`, `select()`, `menu()` exigem `await`. `missing_await = Error` só pega quando a Godot sabe o tipo (não pega `Callable.call()`, variáveis sem tipo, `_onTalk()` sobrescrito).

### 1.4 Cancelamento (não mexer sem reler)

- `player.cancelTalk()` **descarta a cópia**; a Godot cancela os `await` pendentes dela. A próxima conversa começa com cópia nova.
- **Limitação:** se algo segurar a cópia (ex.: lambda guardado), o script fica preso no próximo `next`/`close`/`menu`.
- Na 4.6.x isso vazava (corrigido na 4.7, godotengine/godot#117053). Não voltar para a 4.6.

### 1.5 Testes e depuração

- `await p1.simulate(npcId, escolhas)` / `simulateItem(Item.x, escolhas)` devolvem `ok`, `error` e `transcript`. Na `testeGodette.tscn`, cada cenário é um `Dictionary`; `SO` filtra pelo nome e `IDIOMA` fixa o locale.
- Erros saem com `em res://npcs/<npc>.gd:<linha>`. Em `addons/gdMana/`, use `error(msg)` ou `ScriptRes.scriptLocation()`.
- A `testeGodette.tscn` deve sair sem `ObjectDB instances leaked`. Se voltar, `--verbose` ou ObjectDB Profiler (*Inbound References* mostra quem segura a cópia).

---

## 2. O que falta fazer

### Fase 4: dados do jogador (próxima)

- [ ] **Salvar e carregar** quests e itens (pelo nome do enum). ⚠️ O JSON da Godot lê números como `float`: bits 53 a 63 perdem precisão. Use `ConfigFile`/`var_to_str` ou grave as quests como texto.
- [ ] Limite de itens no inventário.

### Fase 3: conforto ao escrever NPC

- [x] **Funções e lambdas no `op()`** (`op(tr("Yes."), func(): dialog(...))`): o `menu()` chama a função com `await`, então ela pode pausar (`await next()`) e abrir outro `menu()`/`select()`. O retorno é ignorado (o `menu()` devolve só o índice). Cancelar no meio da função não roda o resto nem vaza. Exemplo: `funcPausa()` da Godette.
- [ ] **Comandos de eAthena que faltam**, conforme os portes pedirem (primeiro como stubs): `warp`, `savepoint`, `setcamnpc`/`restorecam`, `addtimer`/`deltimer`, `isLegacyAccount`, `displayBottom`, `npcTalk3`. Referência em `addons/gdMana/npc.txt`.
- [ ] Croconut: descomentar `piouSlayer`, `woodenSword` e `artisBacksword` quando existirem no `items.tsv`.

### Ferramentas (opcionais)

- [ ] Testes automáticos (GUT/gdUnit4) comparando `sim.transcript` com o esperado.
- [ ] Botão "Testar conversa" no inspetor do `ScriptNode` (`@export_tool_button`, exige `@tool`).
- [ ] Contagem de objetos (`Performance.OBJECT_COUNT`) antes/depois dos cenários.
- [ ] Verificador de `await` esquecido em chamadas dinâmicas (só se causar bug real).

### Fase 6: tradução

- [ ] Registrar automaticamente os scripts de `npcs/` em `translations_pot_files`.
- [ ] Separar os dados de cliente do item (`icon`/`visual`) quando houver cliente.
- [ ] Gênero (`lg()`): `tr("texto", "female")`. Plural: `tr_n(...)`.

### Fase 7: interface de diálogo

- [x] **`UiChannel`** com `RichTextLabel` (BBCode no lugar do `mesc`), paginação no cliente, máquina de escrever (`visible_ratio` + `Tween`), botões de opção. A caixa é a `DialogBox` (`addons/gdMana/dialogBox.tscn`), que não conhece o canal: o `NetChannel` do cliente pode usar a mesma. Teste: `testes/testeDialogo.tscn`.
- [x] Paginar fala longa que não cabe na caixa: a `DialogBox` divide a fala pelas linhas que cabem (`scroll_to_line` + `visible_characters`, sem barra de rolagem) e refaz a página se a caixa mudar de tamanho. Avisa quando pagina (`warnOverflow`); o corte manual é `[page]` (`DialogChannel.PAGE_BREAK`), feito pelo `ScriptRes.splitPages()`, que também serve nas traduções.
- [x] Escapar o BBCode das variáveis das falas (`{player}` com `[` virava tag): o `setTextVars` escapa (`DialogChannel.escapeBBCode`, `[` → `[lb]`), e só o `setTextVarsBBCode` aceita BBCode. O `formatText()` troca as `{chaves}` numa passada só (um valor `{x}` não vira outra variável), e o `dialog()` separa o falante antes, então um `: ` no valor não muda quem fala.
- [ ] Tag `[item=13.croconut]` (`db.getItemTag`) como link clicável (`[url]` + `meta_clicked`).
- [ ] `Tween.tween_await()` (4.7) para cutscenes esperando o jogador.

### Fase 8: servidor e rede

- [ ] **`NetChannel`** nos Nodes (`PlayerServer`, mesmo `NodePath` no cliente e no servidor), só com textos e números:

  | servidor → cliente | cliente → servidor |
  |---|---|
  | `showLines`, `showNext`, `showOptions`, `end` | `advance()`, `choose(index)` (servidor confere o índice) |

- [ ] Desconexão/saída do mapa → `cancelTalk()`; tempo limite para diálogo aberto (AFK).
- [ ] *(Depois)* Cada conversa como `RefCounted` próprio em vez de `duplicate()` do Resource.
- [ ] Transporte (ENet/WebSocket/WebRTC), `MultiplayerSpawner`/`Synchronizer`, servidor headless. Limite: uma `SceneTree` por processo.
- [ ] Rever o autoload `server` (`testes/server.tscn`), carregado em todas as cenas, inclusive as 3D.

## Ordem sugerida

1. **Fase 4** (salvar e carregar).
2. **Fase 3** e ferramentas, conforme o incômodo aparecer ao portar NPCs.
3. **Fases 6, 7 e 8**, quando o sistema sair do console.
