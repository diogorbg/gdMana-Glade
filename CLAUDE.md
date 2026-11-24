# CLAUDE.md

Guia para agentes trabalhando neste repositório. Comunique-se em **pt-BR**.

## Visão geral

Protótipo de **The Mana World (TMW)** na **Godot 4.7** (renderer Forward Plus, GDScript). É um projeto experimental, com duas frentes independentes:

1. **Sistema de NPCs/scripts** — porte dos scripts eAthena/Hercules do Evol Online / Moubootaur Legends (`.txt`) para GDScript. Roda só no console (saída via `print_rich`), sem UI.
2. **Experimentos de renderização 2.5D** — sprites pixel art (billboard) em câmera perspectiva, mapas 3D pintados, shaders de profundidade/máscara e navegação por NavMesh.

Não há cena principal (`run/main_scene`) configurada: cada cena de teste é executada individualmente (F6 no editor).

## Executando

- O editor roda no Windows, mas há um binário Linux **4.7.2 headless** no WSL (`godot` → `~/.local/opt/godot-4.7.2/`). Há também 4.6.1 (`~/.local/opt/godot/`), 4.6.3 e 4.8-beta4 em `~/.local/opt/godot-<versão>/`, só para comparar comportamento numa **cópia** do projeto. Use-o para validar código; o visual (renderização 2.5D, shaders) só o usuário consegue conferir no editor.
  - Rodar a cena de NPCs: `godot --headless --path . res://testes/testeGodette.tscn --quit-after 60` (a saída do `print_rich` vem com códigos ANSI).
  - Checar um script: `godot --headless --path . --check-only --script res://<arquivo>.gd`.
  - A `testeGodette.tscn` sai **sem** `ObjectDB instances leaked` nem `resources still in use at exit`. Se voltarem a aparecer, é um ciclo de referências novo: rode com `--verbose` para ver os objetos (ver `PLANEJAMENTO.md` 1.5).
  - Depois de criar um script com `class_name`, rode `godot --headless --path . --import` para registrar a classe (e gerar o `.uid`), senão ela não é encontrada.
  - Em `--script`/`--check-only` o autoload `db` não existe na compilação: scripts que o usam (ex.: `croconut.gd`) dão `Identifier not found: db` ali, mas funcionam rodando a cena. Em testes avulsos, carregue esses scripts com `load()` em tempo de execução.
  - Mantenha exatamente a mesma versão do editor (4.7.2, `ed1daf0bf`), senão os assets são reimportados. Confira o `git status` depois de rodar.
- **Referência da Godot 4.7.2** (fora do repo, só leitura; consulte antes de responder de memória sobre a API/engine):
  - Código-fonte na tag `4.7.2-stable`: `~/.local/src/godot-4.7.2/`. A referência de classes fica em `doc/classes/*.xml` (e `modules/*/doc_classes/`), e o GDScript em `modules/gdscript/`.
  - Documentação (branch `4.7`): `~/.local/src/godot-docs-4.7/` (`.rst`). Tutoriais em `tutorials/`, guia do GDScript em `tutorials/scripting/gdscript/`.
- Cena de teste do sistema de NPCs: `testes/testeGodette.tscn`. O script embutido (estende `Map`) roda **cenários de simulação** nomeados (`cenarios()`) e termina com um resumo `N cenário(s) ok` ou a lista das falhas. `SO` filtra pelo nome; cenários com player ou NPC invisível são pulados. Use `--quit-after 3000` (o Godette espera um timer de 1 s).
- Cena da caixa de diálogo: `testes/testeDialogo.tscn` (botão por NPC, uso do Croconut e cancelamento). Para testá-la no headless, rode um `--script` que chame `Registry.setup(...)`, instancie a cena e acione `box._onAdvanceInput()`/`box._onOptionPressed(i)`.
- Cenas de renderização: `teste_3d/ilhaPirata_3D.tscn` (mais recente), `perspectiva/perspectiva.tscn`, `teste_depth/teste_depth.tscn`, `testes/viewport_teste.tscn`, `testes/shader_depth.tscn`.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `addons/gdMana/` | Módulo **gdMana** (sem `plugin.cfg`: é só código de runtime): `ScriptRes`, `ScriptNode`, `Map`, `PlayerServer`, `Registry`, `Option`, `*Channel`, `ItemRes`, `ItemTableRes`, `Server`. **Não depende do jogo**: nada ali cita `Enums`, `ItemTable`, `NpcBase` nem o autoload `db`. Para conferir, copie só a pasta para um projeto vazio e rode `--check-only` em cada `.gd` |
| `npcs/` | O jogo: `Enums` (enum `Quest`; o `Item` vem de `itemIds.gd`, **gerado** pelo importador), `ItemTable` (a tabela de itens importada), `ItemDb` (autoload `db`), `NpcBase` e os NPCs portados (`.gd` + `.txt` original) |
| `npcs/items/` | Scripts de uso de item (ex.: `croconut.gd`), que também estendem `NpcBase` |
| `db/` | `items.tsv`: tabela de itens, uma linha por item, importada como `ItemTableRes` |
| `locale/` | `pt_BR.po` e `pot.pot` |
| `addons/tsvEditor/` | Plugin de editor: aba **TSV** na tela principal que edita `.tsv` como tabela (`tsvData.gd` lê e grava, sem depender do editor). Ao salvar, reimporta o arquivo |
| `addons/itemImporter/` | Plugin de editor: importador de `.tsv` → `ItemTableRes`. As colunas são as propriedades exportadas do `ItemRes`, pelo nome (`itemTsv.gd`). Valida a tabela (erros com `arquivo:linha`) e gera o enum das keys (opção `enum_script`, padrão `res://npcs/itemIds.gd`). Também registra o `EditorTranslationParserPlugin` (`itemParser.gd`) que extrai `name`/`desc` da tabela para o POT e avisa se algum `.tsv` importado por ele ficou fora de `translations_pot_files`. Não depende do jogo; usa o `tsvData.gd` do `tsvEditor` (a pasta precisa existir, o plugin não precisa estar ativo) |
| `perspectiva/`, `teste_3d/`, `teste_depth/`, `sprites/` | Experimentos 2.5D, modelos `.glb` e sprites |
| `iso_map/` | Textura pixel art pintada por scripts Python sobre um render 3D (ver `iso_map/README.md`) |
| `testes/` | Cenas de teste e uma coleção de shaders experimentais |

## Arquitetura do sistema de NPCs

- **Hierarquia:** `ScriptRes` (gdMana, `@abstract`, `Resource`) → `NpcBase` (jogo, `npcs/npcBase.gd`, `@abstract`, com `const Item = Enums.Item` e `const Quest = Enums.Quest`) → `NPC_*` / `ITEM_*`. Os scripts escrevem `Item.x`/`Quest.x`, até como tipo (`func f(i: Item)`). O `NpcBase` sobrescreve os atalhos de quest e item (`getQuest`, `addItem`, `questStateError`...) com os tipos do jogo e repassa com `super`: assim uma quest no lugar de item é erro de compilação (os números se repetem entre os enums) e número solto dá aviso. Se o gdMana mudar uma assinatura, acompanhe no `NpcBase`. Ele chama `ScriptRes.hideFromStack(NpcBase)` no `_static_init`, para os erros apontarem a linha do NPC e não a do repasse. `ItemTable.ITEMS` (`Dictionary[int, ItemRes]`) é o `items` da tabela importada (`const TABLE = preload("res://db/items.tsv")`).
- **Registry** (`addons/gdMana/registry.gd`): para o gdMana, quests e itens são só **ids (`int`)**. O jogo entrega os enums e a tabela uma vez, com `Registry.setup(Enums.Quest, Enums.Item, ItemTable.ITEMS)` no `_init` do autoload `db`. O módulo valida e dá nome pelos `static`: `questName(id)`, `itemName(id)` ('' se não existe) e `getItem(id)` (`ItemRes`). Registry vazio = erro com a dica de chamar o `setup()`.
- **Plano e detalhes** (cancelamento, canais, próximas fases): `PLANEJAMENTO.md`.
- **Autoloads:** `db` = `npcs/itemDb.gd` (`ItemDb`, do jogo: preenche o `Registry`; `getItem`, `getItemId`, `getItemTag`, `listItems`) e `server` = `testes/server.tscn`.
- **Mapa:** `Map` (`addons/gdMana/map.gd`) percorre os filhos `ScriptNode` no `_ready`, registra o `ScriptRes` de cada um pelo nome do nó (o `npcId` de `talkNpc`, `simulate` e `map.getNpc`; o `name` do `ScriptRes` é só o nome mostrado) e chama `_onInit()` dos visíveis.
- **Instância por jogador:** `player.copyOf(original)` faz `duplicate()` do recurso (`ScriptRes.createCopy()`) e guarda em `player.copies`, então cada player tem seu próprio estado. `ScriptRes.original` aponta para o recurso original compartilhado (útil para estado global do NPC; no próprio original, é ele mesmo). **Quem guarda as cópias é o jogador (Node), nunca o Resource original**, e nenhum Resource guarda `self` numa variável: os dois formavam ciclos de referência e vazavam (`PLANEJAMENTO.md` 1.2).
- **Ciclo de vida:** `_onInit()` (mapa pronto, sem jogador) → `_onStart()` (primeira interação do player) → `_onTalk()` (via `await player.talkNpc`) / `_onUse()` (via `await player.useItem(Item.x)`). Quem roda a conversa é `ScriptRes.converse()` na cópia do jogador.
- **Canal de diálogo:** o NPC não imprime nem desenha; fala com `player.channel` (`DialogChannel`, `addons/gdMana/dialogChannel.gd`). A implementação sobrescreve `begin/showLines/showNext/showClose/showOptions/end` e responde com `advance()`/`choose(i)`. As falas chegam como `[{'name', 'text', 'style'?}]`. Existem o `ConsoleChannel` (imprime, avança sozinho no frame seguinte, escolhe `defaultChoice` = 0), o `SimulatedChannel` (`addons/gdMana/simulatedChannel.gd`) e o `UiChannel` (`player.channel = UiChannel.new(box)`), que só repassa para a `DialogBox` (`addons/gdMana/dialogBox.tscn`). A caixa não conhece o canal (responde pelos sinais `advanced`/`chose`): ela guarda as falas numa fila e mostra uma por vez, com máquina de escrever (`charsPerSecond`, 0 = desliga), e o pedido do script (próximo, fechar, opções) só aparece depois da última fala. `close()` só esconde a caixa (a conversa segue, como `close2;`) e a próxima fala a reabre; no fim do script o `end()` mostra "fechar" se ainda há fala para ler, então não precisa de `close()` no final. O texto das falas é **BBCode** (no lugar do `mesc`); o `SimulatedChannel` tira as tags com `DialogChannel.plainText()`, para o transcript seguir em texto puro. Cena de teste: `testes/testeDialogo.tscn` (o visual só o usuário confere).
- **Uso de item:** `player.useItem(Item.x)` confere se o jogador tem o item e roda o `_onUse()` do `ScriptNode` cujo nome está em `ItemRes.useScript` (como o `doevent "Croconut::OnUse"` do item_db). Não ter o item devolve `false` sem erro; item sem `useScript` é erro. Gastar o item é papel do script (`delItem`).
- **Jogador simulado:** `await player.simulate(npcId, choices, delay)` (ou `simulateItem(Item.x, choices, delay)`) troca o canal pelo `SimulatedChannel` durante uma conversa e devolve o canal com `ok`, `error` e `transcript` (texto puro, inclui `[quest] nome: antes → depois` e `[item] nome: antes → depois` via os sinais `PlayerServer.questChanged`/`itemChanged`). As escolhas são índices entre as opções **mostradas**. Escolhas que acabam, índice inválido ou escolhas sobrando = falha (as duas primeiras cancelam a conversa).
- **Uma conversa por vez:** `talkNpc` devolve `false` se o player já está conversando. `player.cancelTalk()` encerra sem rodar o resto do script: descarta a cópia do NPC (a Godot cancela os awaits dela). Na 4.6.x isso vazava 1 objeto por nível de `await` e precisava de um contorno. O bug foi corrigido na 4.7 (godotengine/godot#117053), e o contorno foi removido (ver `PLANEJAMENTO.md` 1.4). Não volte para a 4.6.
- **API de diálogo** (em `addons/gdMana/scriptRes.gd`):
  - `dialog("Nome: texto", ...)` — **não pausa** (como `mes`); divide em `": "` para extrair o falante; strings passam por `.format(dialogVars)`.
  - `narrator("texto", ...)` — narração sem falante (como o `narrator` do eAthena); as falas vão com `style = DialogChannel.Style.NARRATION` e o canal decide a apresentação (legenda). **Não pausa**, como `dialog()`. Não escreva `"[Narrator]: ..."` em `dialog()`.
  - **Pausar não é paginar** (`PLANEJAMENTO.md` 1.3): paginar falas é papel do canal (só o `UiChannel`, no cliente). `await next()` só segura o script antes de um efeito que deve esperar a leitura (item, quest, câmera, warp, timer). Ao portar, descarte os `next;` que só separam falas, porque a paginação pelo servidor é o que deixa o TMW lento.
  - `setDialogVar`/`setDialogVars` — variáveis `{chave}`; `{player}` é definida automaticamente.
  - Pausas, todas com `await`: `next()`, `close()` (o script continua depois, como `close2;`), `select('A', 'B')` (índice a partir de 0, `''` esconde) e `response(...)` com `op(text, keyOrLines, lines)` / `opif(active, ...)`, que devolvem uma `Option` (`addons/gdMana/option.gd`: `text`, `active`, `key`, `lines`). `response` executa só a opção escolhida e devolve o retorno do `Callable` (se não for null), senão a chave customizada, senão o índice original (contando as escondidas).
  - `debug/gdscript/warnings/missing_await` está como **Error** no `project.godot`: chamar corrotina sem `await` não compila. Para disparar sem esperar, use `@warning_ignore("missing_await")`. Chamadas dinâmicas (`Callable.call()`, variáveis sem tipo, `_onTalk()` sobrescrito) não são checadas.
- **Erros:** em `addons/gdMana/`, use `error(msg)` (no `ScriptRes`) ou `ScriptRes.scriptLocation()` em vez de `push_error` puro, para a mensagem apontar a linha do script do NPC (primeiro quadro de `get_stack()` fora da pasta do gdMana, que o `scriptFrame` descobre sozinho). `questStateError(quest)` faz o mesmo para estado de quest inválido (no Evol, dois `mesc` vermelhos escritos à mão). Listagens: `map.listNpcs()`, `db.listItems()`, `player.listQuests()`, `player.listItems()` (`PLANEJAMENTO.md` 1.5).
- **Quests:** `getQuest/setQuest/hasQuest/delQuest` (equivalentes a `getq/setq` do eAthena) delegam para `PlayerServer.quests`, indexado pelo **nome** do enum `Quest`. Quest fora do enum é erro (com a linha do NPC).
- **Inventário:** `PlayerServer.items` (`Dictionary[int, int]`, id → quantidade, só > 0; começa vazio) com `countItem`, `hasItem(x, qtd := 1)` (atalho nosso para `countitem(x) >= qtd`), `addItem`, `delItem`, `delItemAll` (atalho nosso para `delitem(x, countitem(x))`), `changeItems(take, give := {})` (troca atômica: tira `take` e dá `give`, ou nada; ex.: `changeItems({Item.croconut: 1}, {Item.halfCroconut: 2})`) e `checkItems(take, give := {})` (os mesmos argumentos, só confere). As quantidades são sempre positivas (o sentido vem do parâmetro, como em `addItem`/`delItem`): zero ou negativa é erro, para uma variável não inverter a troca. No `NpcBase`, esses dois recebem `Dictionary[Item, int]`: uma chave `Quest` dá erro de compilação, e o dicionário guardado numa variável precisa ser tipado. `delItem` sem itens suficientes não tira nada e devolve `false`. O `ScriptRes` tem atalhos com os mesmos nomes (como `getQuest`) e `getItemName(item)` (nome traduzido, `getitemname` do eAthena).
- **Flags são bits de quest** (não há sistema de flags separado): `getQuestBit(quest, bit)` e `setQuestBit(quest, bit, on := true)`, com `bit` de 0 a 63, sem mexer nos outros bits. Os bits são números soltos; o script do NPC cria um enum próprio se quiser nomes.
- `addons/gdMana/npc.txt` é a classe `Npc` antiga (usa `TItem`/`TFlag`, que não existem mais). Está como `.txt` de propósito para não compilar. Inventário e flags já foram portados; sobram stubs de comandos (`warp`, `savepoint`, `npcTalk3`...) como referência.

## Convenções

- **Porte de scripts:** mantenha o `.txt` original ao lado do `.gd`. Cabeçalho com autores originais e `Description`/`Descrição`. Textos em inglês dentro de `tr()`, com a tradução pt-BR comentada acima do primeiro bloco. Comandos ainda sem equivalente ficam comentados (`#warp(...)`, `#savepoint(...)`, `#setcamnpc()`); stubs ficam sob o comentário `# descobrir o comportamento destas funções` ou `##fixme`.
- **Idioma:** a API do **gdMana** (`addons/gdMana/`: classes, funções, variáveis, sinais) é em **inglês**, porque pode ser compartilhada; os **comentários** continuam em pt-BR. O código do jogo (`npcs/`, `testes/`) é em português, fora a API do eAthena que os scripts chamam. Comando com equivalente no eAthena/Evol leva o nome dele em camelCase (`countitem` → `countItem`, `getitemname` → `getItemName`); sem equivalente, um nome descritivo em inglês (`checkItems`, `getQuestBit`, `questStateError`). Não invente nomes que pareçam do eAthena. Mensagens de erro e textos de log do módulo também ficam em pt-BR (ex.: `'a conversa não começou'`, `[cancelado]`).
- **Nomes:** funções e variáveis em camelCase (`talkNpc`, `setDialogVar`), não snake_case. **Parâmetro só leva `_` se não for usado** (na Godot, o `_` silencia o `UNUSED_PARAMETER`; ex.: `_delta`, ou os métodos vazios do `DialogChannel`). Se o nome sombrear um membro, escolha outro (`converse(withPlayer)` com o membro `player`) ou, em construtor, use `@warning_ignore("shadowed_variable")` com `self.x = x` (como no `Option._init`). Locais ainda costumam ter `_`. Classes de NPC: `NPC_Nome`; de item: `ITEM_Nome`.
- Indentação com **tabs**; comentários e mensagens de commit em pt-BR, curtos.
- Texturas usam filtro *nearest* por padrão (pixel art). No `perspectiva/`, `pixel_size = 0.0313` e câmera a `z = 7.331` dão escala exata de 3x.

## Receitas

**Novo item:** adicionar uma linha em `db/items.tsv` (no editor, aba TSV → **Linha**; o id vem preenchido) com `key` (nome no enum), `name` e o resto (se o item se usa, `useScript` = nome do `ScriptNode` com o script `ITEM_*`) → salvar. A reimportação regera `npcs/itemIds.gd`, e `Item.<key>` passa a existir. Fora do editor, rode `godot --headless --path . --import`. Depois regere o POT e atualize o `.po`. Tabela com erro não é importada (o recurso e o enum ficam como estavam), e os erros saem no Output com `items.tsv:linha`. O `itemParser` só existe dentro do editor (classe de editor): não dá para instanciá-lo em `--script`.

**Novo campo de item:** `@export var` no `ItemRes` (int, float, bool, String ou enum) + coluna com o mesmo nome no `items.tsv`. Enum se escreve pelo nome, sem diferenciar caixa (`usable`). Coluna que o `ItemRes` não tem é erro. Ao mudar o formato do recurso importado, suba `_get_format_version()` no `importer.gd`.

**Novo NPC:** criar `npcs/<nome>.gd` com `class_name NPC_<Nome> extends NpcBase`, criar um nó `ScriptNode` na cena e, no `npc` dele, um recurso **embutido** com esse script (é o padrão: não há mais `.tres` de NPC em `db/`). Se usar `tr()`, **adicione o arquivo a `internationalization/locale/translations_pot_files` no `project.godot`**, senão as strings não entram no POT.

## Cuidados

- `npcs/itemIds.gd` é gerado: não edite, mude o `db/items.tsv`. Ele fica no git para o projeto compilar num clone novo antes da primeira importação.
- Não edite `.godot/`, `*.import`, `*.res` binários nem os `.glb`. Mantenha os arquivos `.uid` junto dos scripts ao mover/renomear (prefira mover pelo editor).
- `.tscn`/`.tres` podem ser editados como texto, mas preserve `uid`, `ExtResource` ids e `load_steps`. Algumas cenas têm scripts embutidos (`sub_resource type="GDScript"`).
- Pendências conhecidas: no `croconut.gd`, 3 das 5 armas (`piouSlayer`, `woodenSword`, `artisBacksword`) estão comentadas até existirem em `Enums.Item`.
