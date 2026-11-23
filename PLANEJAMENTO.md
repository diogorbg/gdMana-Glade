# Planejamento: sistema de NPCs em GDScript

Objetivo: escrever NPCs em GDScript **com a mesma cara de um script eAthena** (diálogo linear, `next`, `select`, quests), mas **sem as dores do eAthena** (rótulos e `goto`, variáveis soltas, reiniciar o servidor para testar, erros sem pista de onde vieram).

**Decisão de arquitetura:** _escrever_ como eAthena, _executar_ como Godot.

- A **API de escrita** (`dialog`, `next`, `select`/`response`, `getQuest`/`setQuest`) imita o eAthena. É o que torna o porte dos `.txt` quase mecânico. Isso combina com a Godot: o script eAthena é uma corrotina (`next;` e `select` pausam até o cliente responder), e o `await` do GDScript faz o mesmo.
- O **motor** segue a Godot. O NPC não imprime, não desenha e não usa rede. Ele só conversa com um **canal de diálogo**, e console, simulador, UI e rede são implementações desse canal.
- Assim como no eAthena, **o script roda no servidor e o cliente só mostra**. A rede da Godot entra no nó da sessão do jogador, e nenhum NPC portado precisa mudar.

Este documento tem três partes:

1. [Como funciona hoje](#1-como-funciona-hoje): para relembrar.
2. [Conceitos de GDScript](#2-conceitos-de-gdscript): glossário curto.
3. [O que falta fazer](#3-o-que-falta-fazer): tarefas em fases, da mais importante para a menos.

Versão atual: **Godot 4.7.2**. Itens que dependem de versão mais nova estão marcados.

---

## 1. Como funciona hoje

### 1.1 As peças

| Arquivo | Papel | Equivalente no eAthena |
|---|---|---|
| `npcs/const.gd` | Enums `Quest`, `Flag`, `Item`. Base de tudo, para todo NPC enxergar os nomes. | `constants.conf`, `#define` |
| `npcs/dataBase.gd` | Liga cada `Item` ao seu `.tres` (nome e descrição). | `item_db` |
| `lib/itemRes.gd` | Formato de um item: `name` e `desc`. | linha do `item_db` |
| `lib/npcRes.gd` | **Classe base de todo NPC.** Contém `dialog`, `response`, `op`, `getQuest`, `setQuest` etc. | os comandos do script (`mes`, `select`...) |
| `lib/canalDialogo.gd` | Contrato entre o NPC e quem mostra a conversa. | o cliente |
| `lib/canalConsole.gd` | Canal que imprime no console e responde sozinho. | — |
| `lib/canalSimulado.gd` | Jogador simulado: responde a partir de uma lista de escolhas e registra o caminho. | — |
| `npcs/*.gd` | Os NPCs em si (`NPC_Narrator`, `NPC_Sailors`, `NPC_Elmo`, `NPC_Godette`). | os `.txt` de NPC |
| `npcs/items/croconut.gd` | Script de **usar** um item. Também é um "NPC". | script de item (`callfunc`) |
| `lib/npcMap.gd` | Nó que coloca um NPC no mapa. Só guarda o recurso `npc`. | a linha `000-0-1,25,28,0 script ...` |
| `lib/map.gd` | O mapa. Ao iniciar, procura os `NpcMap` filhos e registra os NPCs pelo nome do nó. | o mapa no servidor |
| `lib/player.gd` | O jogador (`PlayerServer`). Guarda quests (`quest_data`), itens (`items_data`), o `canal` e as **cópias dos NPCs** dele (`copias`). `simular()` roda uma conversa com o jogador simulado. | o personagem |
| `lib/dbGlobal.gd` | Autoload `db`: `db.getItem(...)`, `db.listItems()`. | funções globais |
| `testes/testeGodette.tscn` | **Cena de teste.** Tem `p1`, `p2` e os NPCs. O script dela roda **cenários de simulação** nomeados e mostra um resumo no fim. | — |

### 1.2 O caminho de uma conversa

Ao rodar `testes/testeGodette.tscn` (F6):

```
Map._ready()
 └─ para cada filho NpcMap (ex.: nó "npcGodette"):
      registra npcs["npcGodette"] = recurso NPC_Godette
      se o nó estiver visível → chama _onInit()          ← como o OnInit: do eAthena

script da cena: await p1.talkNpc("npcGodette")
 └─ já está conversando? → devolve false
 └─ map.getNpc("npcGodette")        → recurso original
     └─ p1.copiaDe(original) → na 1ª vez DUPLICA o recurso e guarda em p1.copias
         └─ cópia.conversar(p1)
              ├─ na 1ª vez: guarda o player, define {player}, chama _onStart()
              ├─ _onTalk()                                ← o "corpo" do NPC
              │    └─ dialog / await next / await response → p1.canal
              └─ p1.terminarConversa()  → sinal conversaTerminou, talkNpc devolve true
```

O que você precisa lembrar:

- **Cada jogador conversa com uma cópia do NPC.** Variáveis comuns do script (ex.: `var num = 0` no Godette) são separadas por jogador, como as `.@vars` do eAthena.
- **`npcMap` aponta para o original**, que é compartilhado entre todos. No Godette, `npcMap.num` é o contador "global" do NPC, como as `.vars` do eAthena.
- **Quem guarda as cópias é o jogador** (`player.copias`, pelo recurso original), não o NPC. Resource é dado compartilhado e não deveria ser dono de estado de jogo: se o original guardasse as cópias, ele e elas formariam um ciclo de referências (`RefCounted` não tem coletor de ciclos), e nada seria liberado. Com o jogador como dono, quando o Node dele sai da árvore (desconexão, fim da tela dividida), as cópias vão junto. Ao trocar de mapa, `player.esquecerCopias()`.
- Pelo mesmo motivo, **nenhum Resource guarda `self` numa variável**: `npcMap` é um getter (`_original` ou `self`).
- Funções que você sobrescreve: `_onInit()` (sem jogador: `dialog()` só imprime, e as pausas dão erro), `_onStart()`, `_onTalk()` e, nos itens, `_onUse()`.
- **Uma conversa por vez:** `talkNpc()`/`useItem()` devolvem `false` se o jogador já está conversando. O sinal `player.conversaTerminou(npc, cancelada)` avisa o fim.

### 1.3 Comandos para escrever um NPC (colinha)

| Comando | O que faz | eAthena |
|---|---|---|
| `dialog("{Nome}: texto", "{Nome}: texto", ...)` | Mostra falas. **Não pausa.** O que vem antes de `": "` é quem fala. | `mes`, `mesn`, `mesq` |
| `narrator("texto", "texto", ...)` | Narração, sem falante (o canal mostra como legenda). **Não pausa**, como `dialog()`. | `narrator(S_LAST_NEXT/S_LAST_CLOSE, ...)`, `mesn l("Narrator")` + `mesc(..., 9)` |
| `setDialogVar('Elmo', tr('Elmo'))` | Cria a variável `{Elmo}` para usar nos textos. | `.@nome$` + `sprintf` |
| `{player}` | Nome do jogador, já definido automaticamente. | `strcharinfo(0)` |
| `await next()` | **Pausa o script** até o jogador ler o que já foi mostrado. Só antes de algo que deve esperar a leitura (ver 1.3.1). | `next;` |
| `await close()` | Mostra "fechar" e espera o clique. O script continua depois. | `close2;` |
| `await select('A', 'B')` | Opções só de texto; devolve o índice (a partir de 0). `''` esconde. | `select(...)` |
| `await response(...)` | Opções com falas, chaves e funções (ver `op`/`opif`). Devolve o retorno do `Callable` (se não for `null`), senão a chave customizada, senão o índice original. | `select(...)` / `menu` |
| `op('texto', [falas])` | Opção que responde com falas. | case do `switch` |
| `op('texto', minhaFuncao)` | Opção que executa uma função. | `goto L_Label` |
| `opif(condicao, 'texto', ...)` | Opção que só aparece se a condição for verdadeira. | `rif(...)` |
| `getQuest(Quest.x)` / `setQuest(Quest.x, v)` / `hasQuest` / `delQuest` | Estado de quest do jogador. | `getq` / `setq` |
| `tr("texto em inglês")` | Texto traduzível (`locale/pt_BR.po`). | `l("...")` |
| `mesqErro(Quest.x)` | Estado de quest inesperado: avisa o jogador e registra o erro com arquivo e linha do NPC. O contexto (2º parâmetro) é opcional e, sem ele, vem o nome da função. | `mesqErro` |
| `erro("mensagem")` | `push_error` com o nome do NPC e a linha do script dele (ver 1.8). | `consolemes`, `debugmes` |
| `listQuests()` / `listItems()` | Listam as quests e os itens do jogador da conversa (também em `player.listQuests()`). | — |

Exemplo real, de `npcs/npcGodette.gd`:

```gdscript
func _onTalk():
	setDialogVar('Godette', name)
	dialog("{Godette}: Olá '{player}'.")
	var resp = await response(                         # a UI mostra as opções depois das falas
		'Uma opção',                                   # só texto
		op('Com resposta', ['{Godette}: Já posso responder aqui.']),
		opif(false, 'Nem mostro esta opção', [...]),   # escondida
		op('Esta opção executa uma função.', funcResp),
	)
	await close()
```

#### 1.3.1 Pausar não é paginar

- **Paginar** (mostrar uma fala por vez e esperar o clique para a próxima) é papel do **canal**, e só o `CanalUI` precisa disso. Ele recebe todas as falas de uma vez e pagina **no cliente**, sem ida e volta ao servidor. Console e simulado não paginam.
- **Pausar** (`await next()`, `await close()`) segura o **script** no servidor até o jogador ler o que já foi mostrado. Serve para um efeito não acontecer antes da hora: dar ou tirar item, mudar quest antes de mostrar o resultado, mover a câmera, teleportar, iniciar timer.

```gdscript
dialog("{Elmo}: Vou te dar um item.")
await next()                       # o item só chega depois que o jogador leu
addItem(Item.croconut, 1)
narrator(tr("You got a {croconut}."))
```

- No eAthena, todo `next;` é uma ida ao servidor, e é isso que deixa os diálogos do TMW lentos. **Não herdamos isso.** Ao portar, só mantenha o `next;` que vem antes de um efeito. Os que só separam falas somem, e as falas vão juntas num `dialog()`/`narrator()`.
- Opções (`response`/`select`) já esperam o jogador, então não precisam de `next()` antes. O canal mostra as falas pendentes e depois as opções.

> ⚠️ **Armadilha principal:** `next()`, `close()`, `response()` e `select()` exigem `await`, e também qualquer função sua que os chame. Com `debug/gdscript/warnings/missing_await = Error` no `project.godot`, esquecer vira erro de compilação, **mas só quando a Godot sabe o tipo**. Ela não sabe em `Callable.call()`, variáveis sem tipo (`var npc = ...`) e métodos sobrescritos como `_onTalk()`: ali, use `await` por conta própria. Para chamar de propósito sem esperar, use `@warning_ignore("missing_await")`.

### 1.4 Canal de diálogo

O NPC fala com `player.canal` (`CanalDialogo`). Uma implementação sobrescreve os `mostrar...` e, quando o jogador responde, chama `avancar()`, `escolher(indice)` ou `cancelar()`:

```gdscript
func abrir() -> void                                  # começo da conversa
func mostrarFalas(falas: Array[Dictionary]) -> void   # [{nome, texto}]
func mostrarNext() -> void                            # responda com avancar()
func mostrarClose() -> void                           # responda com avancar()
func mostrarOpcoes(opcoes: PackedStringArray) -> void # responda com escolher(i)
func fechar() -> void                                 # fim (normal ou cancelada)
```

A resposta pode vir na hora ou depois (frame seguinte, clique, RPC). Resposta fora de hora ou com índice inválido é ignorada (proteção para a rede).

| Canal | Fase | O que faz |
|---|---|---|
| `CanalConsole` ✅ | — | Imprime, avança sozinho no frame seguinte e escolhe sempre `escolhaPadrao` (0). |
| `CanalSimulado` ✅ | 2 | Responde a partir de uma lista de escolhas e registra o caminho (ver 1.7). |
| `CanalUI` | 7 | Caixa de diálogo de verdade. **Pagina as falas no cliente** (ver 1.3.1). |
| `CanalRede` | 8 | Envia por RPC e espera a resposta do cliente. |

### 1.5 Cancelamento (não mexer sem reler)

- Não dá para interromper uma corrotina no GDScript, mas a Godot cancela os `await` pendentes de um objeto quando ele é liberado. Por isso `player.cancelarConversa()` **descarta a cópia do NPC daquele jogador** (`player.copias.erase(original)`). A próxima conversa começa com uma cópia nova (e roda `_onStart` de novo).
- Todas as corrotinas da conversa pertencem à cópia (`NpcRes.conversar()`). Fora o dicionário `copias`, o `PlayerServer` não guarda referência a ela (nem em corrotina: `_iniciar()` não tem `await`).
- Um `await` em outra coisa que não o canal (ex.: `map.createTimer(1).timeout`) também para quando a cópia é liberada.
- **Limitação:** se algo segurar a cópia (ex.: um lambda guardado), ela não é liberada. Aparece um aviso e o script fica preso no próximo `next`/`close`/`response`.
- **Vazamento da 4.6.x, corrigido na 4.7** (godotengine/godot#117053). Na 4.6, liberar a cópia vazava 1 objeto (`GDScriptFunctionState`) por nível de `await`. O contorno `canal.segurarEsperas()` resolvia só em parte: ainda vazava quando a função já tinha dado um `await` antes (ex.: `await next()` e depois `await response()`) e nos `await` em timers. Medido na 4.7.2, nenhum desses casos vaza sem o contorno, que foi removido.

### 1.7 Jogador simulado

```gdscript
var sim := await p1.simular('npcNarrator', [0, 2, 1])   # usar = true para itens
print(sim.ok, sim.erro, sim.caminho)
```

- Cada escolha é o índice entre as opções **mostradas**, na ordem. `next`/`close` avançam sozinhos no frame seguinte (ou após `atraso` segundos).
- O caminho (falas, `[next]`, `[close]`, opções, `→` escolhida, `[quest] nome: antes → depois`, `[fim]`/`[cancelado]`) é impresso e guardado em `sim.caminho`, em texto puro.
- **Falha** (e cancela a conversa) se as escolhas acabarem ou o índice não existir. Sobrar escolha no fim também é falha, porque indica que o caminho do NPC mudou.
- Na `testeGodette.tscn`, cada cenário é um `Dictionary` (`nome`, `player`, `npc`, `usar`, `quests`, `escolhas`). As quests do jogador são zeradas antes de cada um. A constante `SO` filtra pelo nome, e cenários com player ou NPC invisível são pulados.

### 1.8 Erros e depuração

- **Erro com arquivo e linha:** os erros do motor (`response()` sem opção ativa, `next()` fora de conversa, NPC inexistente no `talkNpc`...) e o `mesqErro` saem com `em res://npcs/<npc>.gd:<linha> em <função>()`. É o primeiro quadro de `get_stack()` fora de `res://lib/` (`NpcRes.quadroNoScript()`/`ondeNoScript()`). Dentro de `lib/`, use `erro(msg)` no lugar de `push_error`, e fora do `NpcRes` use `NpcRes.ondeNoScript()`.
- A pilha só existe em build de editor/debug (ou com `debug/settings/gdscript/always_track_call_stacks`). Sem ela, a mensagem sai sem o local, e o contexto do `mesqErro` vira `?`.
- A Godot 4.7 já imprime o backtrace GDScript completo abaixo de todo `push_error`. A linha `em ...` serve para achar o NPC sem ler a pilha toda, e aparece também no painel Depurador > Erros.
- **Listagens:** `map.listNpcs()` (NPCs e cópias por jogador), `db.listItems()` (itens do jogo), `player.listQuests()` e `player.listItems()` (estado do jogador). A `testeGodette.tscn` chama as do `p1` no fim.
- **Vazamentos (ObjectDB Profiler, desde a 4.6):** rode a `testeGodette.tscn` pelo editor (F6) com `ATRASO = 0.5`. Em Depurador > ObjectDB Profiler, tire um snapshot logo no começo e outro depois do resumo `N cenário(s) ok`, e compare com *Diff Against*. Na aba Classes, veja o Delta de `NPC_*`, `CanalSimulado` e `GDScriptFunctionState`: cada jogador deve ter no máximo uma cópia por NPC (`player.copias`). Em *Objects* > *Inbound References*, aparece quem segura uma cópia que deveria ter sido liberada (ver 1.5, "Limitação").

### 1.6 O que ainda é "de mentira"

- **Não existe tela de diálogo.** Só o `CanalConsole` e o `CanalSimulado`.
- **Inventário e flags** não existem no sistema novo. As funções antigas (`itemAdd`, `itemDel`, `itemChange`) estão em `lib/npc.txt`, a classe velha guardada como texto (usa `TItem`/`TFlag`, por isso não compila). O Croconut ainda usa stubs (`hasItem`, `addItem`, `confirm_useItem`).

---

## 2. Conceitos de GDScript

- **Signal:** um aviso que um objeto emite e outros escutam. Ex.: o canal emite `escolheu(2)` quando o jogador clica na opção 2.
- **`await`:** pausa a função até algo acontecer e depois continua de onde parou. **É o equivalente do `next;` e do `select` do eAthena.** Quem chama uma função com `await` dentro também precisa usar `await`.
- **Callable / lambda:** uma função guardada numa variável. Lambda é uma função sem nome escrita no próprio lugar: `func(): dialog("oi")`.
- **Resource × Node:** `Resource` é **dado** (inspetor, `.tres`); os NPCs são Resources. `Node` está **na árvore da cena** (timers, `_process`, RPC); `Map` e `PlayerServer` são Nodes. Por isso o NPC precisa de `map.createTimer()`, e `@rpc` dentro dele não faz nada.
- **`RefCounted`:** objeto leve, fora da árvore, liberado sozinho quando ninguém mais o referencia. Bom para coisas temporárias, como uma conversa em andamento ou um canal.
- **Corrotina:** função pausada num `await`. Se o sinal nunca chegar (ex.: o jogador desconectou), ela fica pendurada para sempre.
- **`duplicate()`:** copia um Resource. As variáveis com `@export` são copiadas; as outras voltam ao valor inicial. É assim que cada jogador ganha sua cópia "zerada" do NPC.

---

## 3. O que falta fazer

Legenda: ⭐ = destrava outras tarefas · 🧩 = melhora a escrita de NPCs · 🛠️ = ferramenta/teste

**Já feito:** Fase 0 (correções rápidas), Fase 1 (a conversa pausa e espera o jogador: canal de diálogo, `next`/`close`/`select`/`response` com `await`, uma conversa por vez, cancelamento, `missing_await` como erro) e Fase 2 sem os opcionais (`CanalSimulado`, `player.simular()`, cenários na `testeGodette.tscn`, ver 1.7). Detalhes no histórico do git.

### Fase 2: opcionais pendentes 🛠️

- [ ] (Opcional) **Testes automáticos** com GUT ou gdUnit4: simular e comparar `sim.caminho` com a saída esperada, para saber se uma mudança no motor quebrou algum NPC.
- [ ] (Opcional) **Botão "Testar conversa" no inspetor** do `NpcMap` com `@export_tool_button` (Godot 4.4+). Exige `@tool` e cuidado para não executar NPC dentro do editor sem querer.

### Fase 3: escrever NPC com mais conforto 🧩

- [ ] **Lambdas no `op()`:** a resposta fica junto da opção, sem criar funções avulsas (`_weak`, `_good`...):
  ```gdscript
  await response(
  	op(tr("Yes."), func(): dialog(tr("{Elmo}: Great!"))),
  	op(tr("No.")),
  )
  ```
  Funções nomeadas continuam valendo quando o bloco é grande ou reaproveitado.
- [x] **Classe `Opcao`** (`lib/opcao.gd`, um `RefCounted` com `texto`, `ativa`, `chave`, `falas`) no lugar do `Dictionary` que `op()` e `opif()` devolvem. Ganha autocomplete e erros mostrados já no editor. `op()` e `opif()` continuam com a mesma cara para quem escreve. `response()` dá erro se receber algo que não seja `String` nem `Opcao`.
- [x] **Unificar `op` e `opif`:** hoje são quase cópias. `op()` pode virar `opif(true, ...)`.
- [x] **Tipagem** nas funções da base (`func dialog(...falas: Array) -> void`, `-> int`...) para o editor avisar erros antes de rodar. Quests agora são `int` (`quest_data: Dictionary[String, int]`). Os `_on*()` são `-> void`, e o override sem tipo herda isso.
- [ ] **Comandos de eAthena que faltam**, criados aos poucos conforme os NPCs portados pedirem: `warp`, `savepoint`, `setcamnpc`/`restorecam`, `addtimer`/`deltimer` (o `onSlow` do Elmo depende disso), `isLegacyAccount` (hoje sempre `true`), `displayBottom`, `npcTalk3`. Primeiro como "stubs" que só imprimem, depois de verdade.
- [x] **Formato de fala:** falas de personagem usam `dialog("{Elmo}: ...")` (nome traduzido uma vez via `setDialogVar`). Narração usa `narrator(...)`, que manda as falas com `estilo = CanalDialogo.Estilo.NARRACAO` e sem falante: o canal decide como mostrar (legenda na UI, itálico no console, `[narração]` no simulado). O `"[Narrator]: ..."` saiu dos textos e do `.po`. O `close()` duplicado do Narrator saiu.
- [x] **Pausar não é paginar** (ver 1.3.1): saíram os `next()` que só separavam falas (Narrator, Godette, um do Sailors), a constante `NEXT` das falas de `op()` e a pausa entre as linhas do `narrator()`, que agora não pausa. Ficaram só as pausas antes de efeitos, como câmera, timer e warp. O Elmo já estava certo: um `dialog()` só e `close()` no fim.

### Fase 4: dados do jogador 🧩

- [ ] **Inventário** em `PlayerServer`, trazendo de `lib/npc.txt` e atualizando os nomes (`TItem` → `Const.Item`): `countItem`, `addItem`, `delItem`, `delAllItem`, `checkItems`, `changeItems` (troca atômica: só remove e adiciona se tudo for possível).
- [ ] Atalhos no `NpcRes` (`countitem(Item.x)`, `getitem(Item.x, 2)`...), como já existe com `getQuest`/`setQuest`.
- [ ] Trocar os stubs do Croconut (`addItem`, `hasItem`, `confirm_useItem`) pelas funções reais. `hasItem('knife')` passa a usar o enum `Item`.
- [ ] **Flags** (`Flag.intro` existe no enum, mas não há `getFlag`/`setFlag`). Trazer de `npc.txt`.
- [ ] **Salvar e carregar** quests, flags e itens do jogador (JSON ou `ConfigFile`). As quests já são guardadas pelo **nome** do enum, o que é bom: renumerar o enum não estraga um save.

### Fase 5: ferramentas e erros 🛠️

- [x] **Erro com arquivo e linha** (ver 1.8): `mesqErro` e os erros do motor apontam a linha do script do NPC, via `get_stack()`. O contexto do `mesqErro` ficou opcional. `Engine.capture_script_backtraces()` não foi necessário, porque `get_stack()` basta para achar um quadro.
- [x] **Listagens de depuração:** `player.listQuests()`/`player.listItems()` e os atalhos `listQuests()`/`listItems()` no `NpcRes`. O `listItems` lê `items_data`, que ainda não tem as funções de inventário (Fase 4).
- [x] **Snapshots do ObjectDB:** só a receita manual (ver 1.8), sem ferramenta. Automatizar, se fizer falta, comparando `Performance.OBJECT_COUNT` antes e depois dos cenários.
- [ ] (Se fizer falta) Verificador próprio de `await` esquecido, só para as chamadas dinâmicas que o analisador da Godot não pega. Fica para quando um `await` esquecido causar um bug de verdade.

### Fase 6: tradução 🧩

- [ ] **Extrair textos de item sem arquivo gerado:** um `EditorTranslationParserPlugin` ensina a Godot a ler os `.tres` de `db/` na geração do POT. Isso substituiria o `db/gen_items.gd` e o passo manual "Gerar Chaves de Item". (A assinatura desse plugin mudou durante a 4.x; conferir na documentação da 4.7 antes de implementar.)
- [ ] **Registrar automaticamente** os scripts de `npcs/` em `translations_pot_files`. Hoje cada NPC novo precisa ser adicionado à mão no `project.godot`, e é fácil esquecer.
- [ ] **Gênero** (o `lg()` do eAthena): `tr("texto", "female")` usa o segundo parâmetro (contexto) para ter uma tradução por gênero.
- [ ] **Plural:** `tr_n("%d item", "%d items", qtd)`.
- [x] **Idioma do teste:** a constante `IDIOMA` (`'pt_BR'`) da cena `testeGodette` chama `TranslationServer.set_locale()` antes do `super._ready()`, então o resultado não depende mais do sistema operacional (`''` volta ao idioma do sistema).

### Fase 7: interface de diálogo 🧩

A UI só precisa implementar o `CanalDialogo`: receber `mostrarFalas`/`mostrarOpcoes` e responder com `avancar()`/`escolher(i)`.

- [ ] Criar o **`CanalUI`**, ligado a uma cena de caixa de diálogo.
- [ ] Caixa de diálogo com `RichTextLabel`: BBCode substitui as cores do `mesc` do eAthena.
- [ ] A tag `[item=13.croconut]` (já gerada por `db.getItemTag`) vira um link clicável (`[url]` + `meta_clicked`) que mostra o item.
- [ ] Efeito de máquina de escrever (`visible_ratio` + `Tween`).
- [ ] Botões de opção a partir das opções ativas; clique chama `escolher(indice)`.
- [ ] `Tween.tween_await()` (novo na 4.7) pausa um Tween até um signal. Útil para cutscenes (`setcamnpc`, movimentos) esperando o jogador.

### Fase 8: servidor e rede 🧩

Seguir o modelo do próprio eAthena: **o script roda no servidor, o cliente só mostra.**

- [ ] Scripts de NPC rodam **só no servidor**. O cliente nunca executa `NpcRes`.
- [ ] Criar o **`CanalRede`**. A rede fica nos **Nodes** (`PlayerServer`), não nos NPCs: `@rpc` só funciona em Node, e o nó precisa ter o **mesmo `NodePath`** no cliente e no servidor (a Godot confere um checksum de todas as RPCs do script). O protocolo é pequeno, como os pacotes do eAthena:

  | Direção | RPC | eAthena |
  |---|---|---|
  | servidor → cliente | `mostrarFalas(falas)` | `mes` |
  | servidor → cliente | `mostrarNext()` | `next` |
  | servidor → cliente | `mostrarOpcoes(textos)` | `select` |
  | servidor → cliente | `fechar()` | `close` |
  | cliente → servidor | `avancou()` | resposta do `next` |
  | cliente → servidor | `escolheu(indice)` | resposta do `select` |

  O cliente só devolve "avançou" ou um índice, e o servidor confere se o índice está entre as opções ativas. Isso evita trapaça, porque o cliente não decide nada. As RPCs não levam objetos nem `Callable`, só textos e números.
- [ ] **Desconexão e AFK:** ao desconectar (`multiplayer.peer_disconnected`) ou sair do mapa, chamar `player.cancelarConversa()` (já existe). Falta o **tempo limite** para diálogo aberto (ex.: um timer no `CanalRede` que chama `cancelarConversa`).
- [x] **Liberar a cópia do NPC** quando o jogador sai do mapa ou desconecta. As cópias ficam em `player.copias` e são liberadas com o Node do jogador. Ao trocar de mapa, chamar `player.esquecerCopias()`. Antes ficavam num dicionário `npcs` no NPC original, que formava um ciclo com as cópias e vazava tudo (19 objetos na saída da `testeGodette.tscn`).
- [ ] *(Pode ficar para depois.)* **Separar definição e conversa:** cada jogador ainda ganha um `duplicate()` do Resource, que dura entre conversas (o Godette conta os cliques). Alternativa: o `.tres`/script é a definição, e cada conversa é um objeto próprio (`RefCounted`) com `player`, `canal`, `dialogVars` e as variáveis do script.
- [ ] Conversa pausada **não é salva**: se o servidor reiniciar, ela se perde (como no eAthena). O que persiste são quests, flags e itens (Fase 4).
- [ ] O que mais a rede da Godot oferece: transporte ENet (ou WebSocket/WebRTC para cliente web), `MultiplayerSpawner`/`MultiplayerSynchronizer` para posição e animação de players e NPCs, e o mesmo projeto exportado como cliente e como servidor dedicado headless.
- [ ] **Limites a ter em mente (sem decidir agora):** há uma `SceneTree` por processo. Vários mapas no mesmo servidor exigem controlar o que cada peer vê (visibilidade do `MultiplayerSynchronizer`), ou rodar um processo por mapa. A API de alto nível foi pensada para sessões com dezenas de jogadores. Para escala maior, dá para manter o ENet e trocar só o `CanalRede` por um protocolo próprio, sem mexer nos NPCs.
- [ ] Rever o autoload `server` (`testes/server.tscn`): hoje é um esqueleto carregado em **todas** as cenas, inclusive as 3D.

---

## Ordem sugerida

1. **Fase 4**: inventário e flags, para o Croconut funcionar de verdade (os cenários do Croconut ganham itens).
2. **Fases 3 e 5**: conforto e ferramentas, conforme o incômodo aparecer ao portar mais NPCs.
3. **Fases 6, 7 e 8**: quando o sistema for sair do console.
