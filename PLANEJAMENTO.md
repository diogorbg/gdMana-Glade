# Planejamento: sistema de NPCs em GDScript

Objetivo: escrever NPCs em GDScript **com a mesma cara de um script eAthena** (diálogo linear, `next`, `select`, quests), mas **sem as dores do eAthena** (rótulos e `goto`, variáveis soltas, reiniciar o servidor para testar, erros sem pista de onde vieram).

**Decisão de arquitetura:** _escrever_ como eAthena, _executar_ como Godot.

- A **API de escrita** (`dialog`, `next`, `select`/`response`, `getQuest`/`setQuest`) imita o eAthena. É o que torna o porte dos `.txt` quase mecânico. Isso combina com a Godot: o script eAthena é uma corrotina (`next;` e `select` pausam até o cliente responder), e o `await` do GDScript faz o mesmo.
- O **motor** segue a Godot. O NPC não imprime, não desenha e não usa rede. Ele só conversa com um **canal de diálogo** (Fase 1), e console, simulador, UI e rede são implementações desse canal.
- Assim como no eAthena, **o script roda no servidor e o cliente só mostra**. A rede da Godot entra no nó da sessão do jogador, e nenhum NPC portado precisa mudar.

Este documento tem três partes:

1. [Como funciona hoje](#1-como-funciona-hoje): para relembrar.
2. [Conceitos de GDScript usados nas melhorias](#2-conceitos-de-gdscript-usados-nas-melhorias): glossário curto.
3. [O que pode ser feito](#3-o-que-pode-ser-feito): tarefas em fases, da mais importante para a menos.

Versão atual: **Godot 4.6**. Itens que dependem de versão mais nova estão marcados.

---

## 1. Como funciona hoje

### 1.1 As peças

| Arquivo | Papel | Equivalente no eAthena |
|---|---|---|
| `npcs/const.gd` | Enums `Quest`, `Flag`, `Item`, `Npc`. Base de tudo, para todo NPC enxergar os nomes. | `constants.conf`, `#define` |
| `npcs/dataBase.gd` | Liga cada `Item` ao seu `.tres` (nome e descrição). | `item_db` |
| `lib/itemRes.gd` | Formato de um item: `name` e `desc`. | linha do `item_db` |
| `lib/npcRes.gd` | **Classe base de todo NPC.** Contém `dialog`, `response`, `op`, `getQuest`, `setQuest` etc. | os comandos do script (`mes`, `select`...) |
| `npcs/*.gd` | Os NPCs em si (`NPC_Narrator`, `NPC_Sailors`, `NPC_Elmo`, `NPC_Godette`). | os `.txt` de NPC |
| `npcs/items/croconut.gd` | Script de **usar** um item. Também é um "NPC". | script de item (`callfunc`) |
| `lib/npcMap.gd` | Nó que coloca um NPC no mapa. Só guarda o recurso `npc`. | a linha `000-0-1,25,28,0 script ...` |
| `lib/map.gd` | O mapa. Ao iniciar, procura os `NpcMap` filhos e registra os NPCs pelo nome do nó. | o mapa no servidor |
| `lib/player.gd` | O jogador (`PlayerServer`). Guarda quests (`quest_data`) e itens (`items_data`). | o personagem |
| `lib/dbGlobal.gd` | Autoload `db`: `db.getItem(...)`, `db.listItems()`. | funções globais |
| `testes/testeGodette.tscn` | **Cena de teste.** Tem `p1`, `p2` e os NPCs. O script dela manda os players falarem com os NPCs visíveis. | — |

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
     └─ getNpc("p1") → DUPLICA o recurso (uma cópia por jogador)
         └─ cópia.conversar(p1)
              ├─ na 1ª vez: guarda o player, define {player}, chama _onStart()
              ├─ _onTalk()                                ← o "corpo" do NPC
              │    └─ dialog / await next / await response → p1.canal
              └─ p1.terminarConversa()  → sinal conversaTerminou, talkNpc devolve true
```

O que você precisa lembrar:

- **Cada jogador conversa com uma cópia do NPC.** Variáveis comuns do script (ex.: `var num = 0` no Godette) são separadas por jogador, como as `.@vars` do eAthena.
- **`npcMap` aponta para o original**, que é compartilhado entre todos. No Godette, `npcMap.num` é o contador "global" do NPC, como as `.vars` do eAthena.
- Funções que você sobrescreve: `_onInit()`, `_onStart()`, `_onTalk()` e, nos itens, `_onUse()`.

### 1.3 Comandos para escrever um NPC (colinha)

| Comando | O que faz | eAthena |
|---|---|---|
| `dialog("Nome: texto", "Nome: texto", ...)` | Mostra falas. O que vem antes de `": "` é quem fala. | `mes`, `mesn`, `mesq`, `narrator` |
| `setDialogVar('Elmo', tr('Elmo'))` | Cria a variável `{Elmo}` para usar nos textos. | `.@nome$` + `sprintf` |
| `{player}` | Nome do jogador, já definido automaticamente. | `strcharinfo(0)` |
| `await next()` | Pausa até o jogador clicar em "próximo". | `next;` |
| `NEXT` (dentro das falas de `op()`) | Pausa no meio da resposta de uma opção. | `next;` |
| `await close()` | Mostra "fechar" e espera o clique. O script continua depois. | `close2;` |
| `await select('A', 'B')` | Opções só de texto; devolve o índice (a partir de 0). `''` esconde. | `select(...)` |
| `await response(...)` | Opções com falas, chaves e funções (ver `op`/`opif`). | `select(...)` / `menu` |
| `op('texto', [falas])` | Opção que responde com falas. | case do `switch` |
| `op('texto', minhaFuncao)` | Opção que executa uma função. | `goto L_Label` |
| `opif(condicao, 'texto', ...)` | Opção que só aparece se a condição for verdadeira. | `rif(...)` |
| `getQuest(Quest.x)` / `setQuest(Quest.x, v)` / `hasQuest` / `delQuest` | Estado de quest do jogador. | `getq` / `setq` |
| `tr("texto em inglês")` | Texto traduzível (`locale/pt_BR.po`). | `l("...")` |

Exemplo real, de `npcs/npcGodette.gd`:

```gdscript
func _onTalk():
	setDialogVar('Godette', name)
	dialog("{Godette}: Olá '{player}'.")
	await next()
	var resp = await response(
		'Uma opção',                                   # só texto
		op('Com resposta', ['{Godette}: Já posso responder aqui.']),
		opif(false, 'Nem mostro esta opção', [...]),   # escondida
		op('Esta opção executa uma função.', funcResp),
	)
	await close()
```

### 1.4 O que ainda é "de mentira" (importante)

A conversa já pausa e espera o jogador de verdade (Fase 1), mas:

- **Não existe tela de diálogo.** O `CanalConsole` imprime no console, avança sozinho e escolhe sempre a opção 0 (`player.canal.escolhaPadrao`).
- **Inventário** não existe no sistema novo. As funções antigas (`itemAdd`, `itemDel`, `itemChange`) estão em `lib/npc.txt`, que é a classe velha guardada como texto. Ela usa nomes antigos (`TItem`, `TFlag`), por isso não compila.

Ou seja: a **sintaxe** e o **motor** da conversa estão prontos. Falta quem responda de verdade (simulador, UI, rede) e os dados do jogador.

---

## 2. Conceitos de GDScript usados nas melhorias

- **Signal:** um aviso que um objeto emite e outros escutam. Ex.: o jogador emite `escolheu(2)` quando clica na opção 2.
- **`await`:** pausa a função até algo acontecer (um signal ou outra função terminar) e depois continua de onde parou. **É o equivalente do `next;` e do `select` do eAthena**, que paravam o script esperando o cliente.
  - Se uma função tem `await` dentro, quem a chama também precisa usar `await`. Senão, quem chamou continua sem esperar, **e a Godot não avisa**.
- **Callable / lambda:** uma função guardada numa variável. Lambda é uma função sem nome escrita no próprio lugar: `func(): dialog("oi")`.
- **Resource × Node:**
  - `Resource` é **dado** (aparece no inspetor e pode ser salvo em `.tres`). Seus NPCs são Resources.
  - `Node` está **na árvore da cena**: tem timers, `_process` e RPC de rede. `Map` e `PlayerServer` são Nodes.
  - Por isso o NPC precisa de `map.createTimer()`, e o `@rpc` dentro dele não faz nada.
- **`RefCounted`:** objeto leve, fora da árvore e sem inspetor, liberado sozinho quando ninguém mais o referencia. Bom para coisas temporárias, como uma conversa em andamento ou um canal de diálogo.
- **Corrotina:** função pausada num `await`. Fica viva na memória até o sinal chegar. Se o sinal nunca chegar (ex.: o jogador desconectou), ela fica pendurada para sempre.
- **`duplicate()`:** copia um Resource. As variáveis com `@export` são copiadas; as outras voltam ao valor inicial. É assim que cada jogador ganha sua cópia "zerada" do NPC.

---

## 3. O que pode ser feito

Legenda: ⭐ = destrava outras tarefas · 🧩 = melhora a escrita de NPCs · 🛠️ = ferramenta/teste · 🐞 = correção

### Fase 0: correções rápidas 🐞

Pequenas, independentes, boas para "reaquecer" no código.

- [x] `npcs/narrator.gd`: remover a chamada de debug a `travelToArgaes()` depois do `match`, que hoje executa sempre.
- [x] `npcs/narrator.gd`: no caso `_` do `match`, trocar `print('error')` por `mesqErro(Quest.generalNarrator, '_onTalk')`.
- [x] `lib/npcRes.gd` → `mesqErro`: a mensagem `"ERROR - %s.'%s': %s ..."` contém `": "`, então o `dialog()` toma tudo antes disso como "nome de quem fala". Provável causa do comentário "bugado aki". Agora o `mesqErro` usa `_exibirFalas()`, que mostra as falas sem separar o falante.
- [x] `lib/npcRes.gd`: declarar `_onUse()` na base (feito na Fase 1).
- [ ] Registrar `Item.halfCroconut` em `DataBase.ItemData` (criar `db/halfCroconut.tres`).
- [ ] `db/croconut.tres` e o Croconut embutido em `testeGodette.tscn` estão com nome e descrição **em português** ("Croco"). Passar para inglês (`Croconut`) e regerar `db/gen_items.gd`, onde ele ainda não aparece.
- [ ] Remover `@rpc` de `narrator.gd` (sem efeito em Resource; ver Fase 8).
- [ ] Decidir o destino de `npcs/npcTestes.gd` (vazio) e de `Npc.npcTestes` / `DataBase.NpcData`, que hoje não são usados por ninguém.

### Fase 1: a conversa acontecer de verdade ⭐ ✅

**Feita.** Arquivos: `lib/canalDialogo.gd`, `lib/canalConsole.gd`, `lib/npcRes.gd`, `lib/player.gd`.

- [x] **Canal de diálogo** (`CanalDialogo`): o contrato entre o NPC e quem mostra a conversa. A implementação sobrescreve os `mostrar...` e, quando o jogador responde, chama `avancar()`, `escolher(indice)` ou `cancelar()`. Os sinais `avancou`, `escolheu` e `cancelado` existem para quem quiser observar.
  ```gdscript
  func abrir() -> void                              # começo da conversa
  func mostrarFalas(falas: Array[Dictionary]) -> void   # [{nome, texto}]
  func mostrarNext() -> void                        # responda com avancar()
  func mostrarClose() -> void                       # responda com avancar()
  func mostrarOpcoes(opcoes: PackedStringArray) -> void # responda com escolher(i)
  func fechar() -> void                             # fim (normal ou cancelada)
  ```
  A resposta pode vir **na hora** (dentro do `mostrar...`) ou **depois** (frame seguinte, clique, RPC). Os dois casos funcionam, sem perder uma resposta que chegue antes do `await`. Uma resposta fora de hora ou com índice inválido é ignorada (proteção para a rede).

  | Canal | Fase | O que faz |
  |---|---|---|
  | `CanalConsole` ✅ | 1 | O `print_rich` de antes. Avança sozinho no frame seguinte e escolhe sempre `escolhaPadrao` (0). |
  | `CanalSimulado` | 2 | Responde a partir de uma lista de escolhas. |
  | `CanalUI` | 7 | Caixa de diálogo de verdade. |
  | `CanalRede` | 8 | Envia por RPC e espera a resposta do cliente. |

  Cada `PlayerServer` tem o seu (`player.canal`, padrão `CanalConsole`).
- [x] **`await next()`** pausa até o jogador avançar.
- [x] **`await close()`** mostra o botão "fechar" e espera o clique. O script continua depois, como o `close2;` do eAthena. A conversa termina quando a função do NPC acaba.
- [x] **`response()` corrigida:** mostra só as opções ativas, espera a escolha, executa só a escolhida (mostrando as falas dela, com `NEXT` pausando de verdade) e devolve, nesta ordem:
  - o retorno do `Callable`, se não for `null`;
  - a chave customizada (`'_minhaKey'`);
  - o índice original, contando as escondidas.

  Uma `String` vazia também fica escondida sem mudar os índices.
- [x] **`await select(...)`** no estilo eAthena: só textos, devolve o índice a partir de 0 (o eAthena começa em 1), e texto vazio esconde a opção, como o `rif()`.
- [x] **Uma conversa por vez:** `talkNpc()`/`useItem()` devolvem `false` se o jogador já está conversando. Com `await`, eles esperam a conversa terminar e devolvem `true`. O sinal `player.conversaTerminou(npc, cancelada)` avisa o fim.
- [x] **Conversa cancelada:** `player.cancelarConversa()` encerra sem rodar o resto do script (ver "Como o cancelamento funciona" abaixo).
- [x] `_onUse()` declarado na base (era da Fase 0).
- [x] Godette, Narrator, Sailors, Elmo e Croconut atualizados com `await`. A cena de teste agora usa `await p1.talkNpc(...)`.
- [x] **`await` esquecido vira erro de compilação** (era da Fase 5): ativado `debug/gdscript/warnings/missing_await = Error` no `project.godot`. O analisador da Godot sabe quais funções são corrotinas, e chamar uma sem `await` passa a ser erro no editor. Para chamar de propósito sem esperar, use `@warning_ignore("missing_await")` na linha anterior.

**Mudanças em relação ao plano original:**

- **`dialog()` não pausa** e não precisa de `await`, como o `mes` do eAthena. As pausas ficam só em `next`, `close`, `response` e `select`, que são os pontos onde o eAthena também pausa. Se `dialog()` pausasse no `NEXT`, viraria corrotina, e com o aviso acima ligado **todo** `dialog()` exigiria `await`. `NEXT` continua funcionando **dentro das falas de `op()`**. Dentro de `dialog()` direto, ele gera um erro avisando para usar `await next()`.
- **`_onInit()` não tem jogador**, então `dialog()` lá só imprime, e `next`/`close`/`response` dão erro. Por isso tirei o `close()` do `_onInit` do Godette.

**Como o cancelamento funciona** (para não esquecer):

- Não dá para "interromper" uma corrotina no GDScript, mas a Godot cancela os `await` pendentes de um objeto quando ele é liberado, sem retomá-los. Por isso `cancelarConversa()` **descarta a cópia do NPC daquele jogador** (`npcMap.npcs.erase(player.name)`). As variáveis dessa cópia se perdem, e a próxima conversa começa com uma cópia nova (e roda `_onStart` de novo).
- Para isso funcionar, todas as corrotinas da conversa pertencem à cópia (`NpcRes.conversar()`), e o `PlayerServer` não guarda referência a ela.
- **Bug da Godot 4.6.1 contornado:** ao liberar um objeto com awaits encadeados, a Godot pode destruir um estado (`GDScriptFunctionState`) antes de limpar a pilha dele, e a corrotina guardada ali vaza (1 objeto por nível de `await`). O contorno é `canal.segurarEsperas()`, que segura os estados enquanto a cópia é liberada. Medido: 200 cancelamentos, 0 objetos a mais.
- **Limitações:**
  - Se o NPC estiver esperando outra coisa que não o canal (ex.: `await map.createTimer(1).timeout`), ele para do mesmo jeito, mas o contorno não alcança esses estados, e vaza cerca de 1 objeto por nível de `await`.
  - Se algo segurar a cópia (ex.: um lambda guardado numa variável), ela não é liberada. Aparece um aviso, e o script fica preso no próximo `next`/`close`/`response` sem rodar mais nada.

- [ ] *(Pode ficar para depois.)* **Separar definição e conversa:** cada jogador ainda ganha um `duplicate()` do Resource, que dura entre conversas (o Godette conta os cliques). Alternativa: o `.tres`/script é a definição, e cada conversa é um objeto próprio (`RefCounted`) com `player`, `canal`, `dialogVars` e as variáveis do script. Também resolve o vazamento da Fase 8.

> ⚠️ **Armadilha principal:** `next()`, `close()`, `response()` e `select()` exigem `await`, e também qualquer função sua que os chame. Agora isso é erro de compilação quando a Godot consegue saber o tipo. **Ela não consegue** em chamadas dinâmicas: `Callable.call()`, variáveis sem tipo (`var npc = ...`) e métodos sobrescritos como `_onTalk()`. Nesses casos, continue usando `await` por conta própria.

### Fase 2: jogador simulado para testar 🛠️ ⭐

Responde a um dos piores pontos do eAthena (reiniciar o servidor para testar um diálogo).

- [ ] Criar o **`CanalSimulado`** (jogador simulado) que, em vez de UI, responde sozinho a partir de uma lista:
  ```gdscript
  simular(npcNarrator, [0, 2, 1])   # escolhe a opção 0, depois a 2, depois a 1
  ```
  Cada `next()` avança sozinho (ou após um pequeno atraso, para ler no console).
- [ ] O simulador imprime o **caminho completo** da conversa: falas, opções mostradas, opção escolhida, quests alteradas.
- [ ] Trocar o script embutido de `testes/testeGodette.tscn` por cenários de simulação nomeados (ex.: "Narrator, quest 0", "Narrator, quest 1", "Croconut com faca").
- [ ] (Opcional) **Testes automáticos** com GUT ou gdUnit4: simular e comparar com a saída esperada, para saber se uma mudança no motor quebrou algum NPC.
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
- [ ] **Classe `Opcao`** (um `RefCounted` com `texto`, `ativa`, `chave`, `falas`) no lugar do `Dictionary` que `op()` e `opif()` devolvem. Ganha autocomplete e erros mostrados já no editor. `op()` e `opif()` continuam com a mesma cara para quem escreve.
- [ ] **Unificar `op` e `opif`:** hoje são quase cópias. `op()` pode virar `opif(true, ...)`.
- [ ] **Tipagem** nas funções da base (`func dialog(...falas: Array) -> void`, `-> int`...) para o editor avisar erros antes de rodar.
- [ ] **Comandos de eAthena que faltam**, criados aos poucos conforme os NPCs portados pedirem: `warp`, `savepoint`, `setcamnpc`/`restorecam`, `addtimer`/`deltimer` (o `onSlow` do Elmo depende disso), `isLegacyAccount` (hoje sempre `true`), `displayBottom`, `npcTalk3`. Primeiro como "stubs" que só imprimem, depois de verdade.
- [ ] **Decidir o formato de fala:** hoje `"[Narrator]: ..."` e `"{Elmo}: ..."` convivem. Escolher um padrão (ex.: `narrator(...)` como função própria, igual ao eAthena).

### Fase 4: dados do jogador 🧩

- [ ] **Inventário** em `PlayerServer`, trazendo de `lib/npc.txt` e atualizando os nomes (`TItem` → `Const.Item`): `countItem`, `addItem`, `delItem`, `delAllItem`, `checkItems`, `changeItems` (troca atômica: só remove e adiciona se tudo for possível).
- [ ] Atalhos no `NpcRes` (`countitem(Item.x)`, `getitem(Item.x, 2)`...), como já existe com `getQuest`/`setQuest`.
- [ ] Trocar os stubs do Croconut (`addItem`, `hasItem`, `confirm_useItem`) pelas funções reais. `hasItem('knife')` passa a usar o enum `Item`.
- [ ] **Flags** (`Flag.intro` existe no enum, mas não há `getFlag`/`setFlag`). Trazer de `npc.txt`.
- [ ] **Salvar e carregar** quests, flags e itens do jogador (JSON ou `ConfigFile`). As quests já são guardadas pelo **nome** do enum, o que é bom: renumerar o enum não estraga um save.

### Fase 5: ferramentas e erros 🛠️

- [ ] **Erro com arquivo e linha:** o `mesqErro` mostraria onde o problema aconteceu, usando `get_stack()` (só em debug) ou `Engine.capture_script_backtraces()` (Godot 4.5+).
- [x] **Verificador de `await` esquecido:** resolvido pela própria Godot com `debug/gdscript/warnings/missing_await = Error` (Fase 1). Só valeria um verificador próprio para os casos que o analisador não pega (chamadas dinâmicas).
- [ ] **Listagens de depuração** já existem (`listNpcs`, `db.listItems`). Somar `listQuests(player)` e `listItems(player)`.
- [ ] Usar os **snapshots do ObjectDB** (debugger, Godot 4.6) para confirmar o vazamento de memória da Fase 8.

### Fase 6: tradução 🧩

- [ ] **Extrair textos de item sem arquivo gerado:** um `EditorTranslationParserPlugin` ensina a Godot a ler os `.tres` de `db/` na geração do POT. Isso substituiria o `db/gen_items.gd` e o passo manual "Gerar Chaves de Item". (A assinatura desse plugin mudou durante a 4.x; conferir na documentação da 4.6 antes de implementar.)
- [ ] **Registrar automaticamente** os scripts de `npcs/` em `translations_pot_files`. Hoje cada NPC novo precisa ser adicionado à mão no `project.godot`, e é fácil esquecer.
- [ ] **Gênero** (o `lg()` do eAthena): `tr("texto", "female")` usa o segundo parâmetro (contexto) para ter uma tradução por gênero.
- [ ] **Plural:** `tr_n("%d item", "%d items", qtd)`.
- [ ] Definir o idioma do teste: hoje o idioma depende do sistema operacional. Um `TranslationServer.set_locale('pt_BR')` na cena de teste deixa o resultado previsível.

### Fase 7: interface de diálogo 🧩

Depois da Fase 1, porque a UI só precisa implementar o `CanalDialogo`: receber `mostrarFalas`/`mostrarOpcoes` e emitir `avancou`/`escolheu`.

- [ ] Criar o **`CanalUI`**, ligado a uma cena de caixa de diálogo.
- [ ] Caixa de diálogo com `RichTextLabel`: BBCode substitui as cores do `mesc` do eAthena.
- [ ] A tag `[item=13.croconut]` (já gerada por `db.getItemTag`) vira um link clicável (`[url]` + `meta_clicked`) que mostra o item.
- [ ] Efeito de máquina de escrever (`visible_ratio` + `Tween`).
- [ ] Botões de opção a partir das opções ativas; clique emite `escolheu(indice)`.
- [ ] *(Godot 4.7+)* `Tween.tween_await()` pausa um Tween até um signal. Útil para cutscenes (`setcamnpc`, movimentos) esperando o jogador.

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
- [ ] **Desconexão e AFK:** ao desconectar (`multiplayer.peer_disconnected`) ou sair do mapa, chamar `player.cancelarConversa()` (já existe, Fase 1). Falta o **tempo limite** para diálogo aberto (ex.: um timer no `CanalRede` que chama `cancelarConversa`).
- [ ] **Liberar a cópia do NPC** (ou a conversa, se a Fase 1 separar) quando o jogador sai do mapa ou desconecta. Hoje o dicionário `npcs` de cada NPC só cresce (vazamento de memória).
- [ ] Conversa pausada **não é salva**: se o servidor reiniciar, ela se perde (como no eAthena). O que persiste são quests, flags e itens (Fase 4).
- [ ] O que mais a rede da Godot oferece: transporte ENet (ou WebSocket/WebRTC para cliente web), `MultiplayerSpawner`/`MultiplayerSynchronizer` para posição e animação de players e NPCs, e o mesmo projeto exportado como cliente e como servidor dedicado headless.
- [ ] **Limites a ter em mente (sem decidir agora):** há uma `SceneTree` por processo. Vários mapas no mesmo servidor exigem controlar o que cada peer vê (visibilidade do `MultiplayerSynchronizer`), ou rodar um processo por mapa. A API de alto nível foi pensada para sessões com dezenas de jogadores. Para escala maior, dá para manter o ENet e trocar só o `CanalRede` por um protocolo próprio, sem mexer nos NPCs.
- [ ] Rever o autoload `server` (`testes/server.tscn`): hoje é um esqueleto carregado em **todas** as cenas, inclusive as 3D.

---

## Ordem sugerida

1. **Fase 0** (aquecimento, pouco risco).
2. **Fases 1 e 2 juntas**: motor de conversa + jogador simulado para ver funcionando.
3. **Fase 4**: inventário e flags, para o Croconut funcionar de verdade.
4. **Fases 3 e 5**: conforto e ferramentas, conforme o incômodo aparecer ao portar mais NPCs.
5. **Fases 6, 7 e 8**: quando o sistema for sair do console.
