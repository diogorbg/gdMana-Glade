# CLAUDE.md

Guia para agentes trabalhando neste repositório. Comunique-se em **pt-BR**.

## Visão geral

Duas bibliotecas para **The Mana World (TMW)** na **Godot 4.7** (renderer Forward Plus, GDScript) e um jogo que as usa. Nasceu como cópia do `tmw-godot`, onde ficaram os experimentos 2.5D antigos.

1. **gdMana** (`addons/gdMana/`): a biblioteca do servidor e dos scripts, porte do eAthena/Hercules (Evol Online / Moubootaur Legends e TMW-BR) para GDScript, com caixa de diálogo, rede local, monstros e combate.
2. **Mana Glade** (`addons/manaGlade/`): a biblioteca do cliente do usuário final. Hoje, um cliente pronto (`tmwClient.tscn`) com mapas, sprites, seres, jogador, controle e a interface básica. Vai conectar nos servidores atuais do TMW e no servidor gdMana.
3. **O jogo** (`server-data/`, `client-data/`): os dados de um jogo, ou do que poderia ser um. Hoje, mapas, NPCs e sprites do TMW-BR.

Não há cena principal (`run/main_scene`) configurada: cada cena de teste é executada individualmente (F6 no editor).

## Documentação (leia só a do assunto)

| Arquivo | Quando ler |
|---|---|
| `docs/comandos.md` | Todos os comandos dos scripts, com o equivalente no eAthena ("gdMana × eAthena" e "Exclusivos do gdMana") |
| `docs/gdmana.md` | NPCs e o módulo: mapa, warp, toque, canal e caixa de diálogo, páginas em Markdown, API de diálogo e menus, quests, tradução, inventário, equipamento, status, uso de item |
| `docs/cenas-de-teste.md` | O que cada cena de teste faz e como dirigi-la no headless (`testePraiaPorto`, `testeRede`, `testeDialogo`...) |
| `docs/cliente-tmwBr.md` | Mana Glade (`addons/manaGlade/`): o genérico (`core/`) e a interface de conteúdo (`GladeContent`), `TmwData`, `TmxMap`, `TmwSprite` e a tinta, `TmwBeing`/`TmwMob`/`TmwNpc`/`TmwOtherPlayer`, `TmwPlayer` e o visual dele (`TmwAvatar`), `TmwItems`, o `TmwWorld` (o mundo na tela), o `TmwControl` (os comandos do jogador), o `TmwParticles` (os efeitos de partículas), o `TmwClient` (a cena que junta tudo), a interface (`ui/`), o fade e os textos no mapa |
| `docs/combate.md` | Monstros e combate do gdMana (`Mob`, `MobSpawnNode`, `MobStatus`, `MobRes`, `Battle`, `PlayerCombat`) |
| `docs/dados.md` | `items.tsv`, `skills.tsv`, `skillCasts.tsv` e `mobs.tsv`: colunas, novo item, novo campo de item, nova skill; NPCs do TMW-BR |
| `docs/ferramentas.md` | Plugins de editor: `tsvEditor` (aba TSV, tipos das colunas) e `gdManaTools` (importador de itens, POT) |
| `docs/ref-eathena-tmwbr.md` | **Antes de abrir o código C do eAthena/tmwa:** cada coisa portada → arquivo:linha do original |
| `docs/ref-manaverse.md` | **Antes de abrir o código do ManaVerse:** cada regra copiada → arquivo:linha |
| `docs/COMANDOS_HERCULES.md` | Comandos do Hercules/Evol/ML, para portar scripts e ter ideias para a API |
| `docs/TMW-BR.md` | Os repositórios antigos do TMW-BR em `~/.local/src/` |
| `docs/tmw-mcp.md` | O protocolo do tmwAthena visto pelo cliente: pacotes, login, dados baixados, e a ligação com a `PlayerSession`, o `WorldChannel` e o `DialogChannel`. **Antes de conectar o Mana Glade num servidor do TMW** |
| `docs/sourceofmana.md` | Como o Source of Mana (MMORPG na Godot) resolve rede, área de interesse, mapas vazios, banco de dados, exportação e interface, e o que aproveitar em cada fase |
| `docs/SEGURANCA.local.md` | Segurança do login no ecossistema TMW/ML. **Local, fora do git** (`*.local.md` no `.gitignore`): não publicar |
| `docs/planejamento.md` | O que falta fazer, começando pelo que o gdMana precisa para ser funcional (o feito fica nos outros docs e no git) |
| `docs/rede.md` | O plano da rede por módulos |
| `README.md` / `README.en.md` | A apresentação, em português e em inglês. Ao mudar um, mude o outro |

Ao mudar um comportamento, atualize o arquivo de `docs/` do assunto, e não este. Aqui ficam só as regras que valem sempre.

**Documentação resumida e modular:** cada detalhe (regra, número, lista de sinais) fica escrito num lugar só, o doc do assunto. Os outros (outros docs, o README, cabeçalhos de cena) só citam o nome e apontam para lá (ex.: "ver `docs/gdmana.md`, Itens no chão"). Assim, uma mudança se corrige num lugar só. O README leva só a linha curta da tabela de comandos. As tabelas `docs/ref-*.md` são a exceção: o papel delas é ligar cada coisa ao original.

## Executando

- O editor roda no Windows, mas há um binário Linux **4.7.2 headless** no WSL (`godot` → `~/.local/opt/godot-4.7.2/`). Há também 4.6.1 (`~/.local/opt/godot/`), 4.6.3 e 4.8-beta4 em `~/.local/opt/godot-<versão>/`, só para comparar comportamento numa **cópia** do projeto. Use-o para validar código; o visual (renderização 2.5D, shaders) só o usuário consegue conferir no editor.
  - Rodar a cena de NPCs: `godot --headless --path . res://testes/testeGodette.tscn` (a saída do `print_rich` vem com códigos ANSI). Ela roda os cenários de simulação (`cenarios()`, `SO` filtra pelo nome) e termina com `N cenário(s) ok` ou a lista das falhas.
  - Checar um script: `godot --headless --path . --check-only --script res://<arquivo>.gd`.
  - A `testeGodette.tscn` sai **sem** `ObjectDB instances leaked` nem `resources still in use at exit`. Se voltarem a aparecer, é um ciclo de referências novo: rode com `--verbose` para ver os objetos, ou use o ObjectDB Profiler (*Inbound References* mostra quem segura a cópia).
  - Depois de criar um script com `class_name`, rode `godot --headless --path . --import` para registrar a classe (e gerar o `.uid`), senão ela não é encontrada.
  - Em `--script`/`--check-only` o autoload `db` não existe na compilação: scripts que o usam (ex.: `croconut.gd`) dão `Identifier not found: db` ali, mas funcionam rodando a cena. Em testes avulsos, carregue esses scripts com `load()` em tempo de execução.
  - Mantenha exatamente a mesma versão do editor (4.7.2, `ed1daf0bf`), senão os assets são reimportados. Confira o `git status` depois de rodar.
- **Referência da Godot 4.7.2** (fora do repo, só leitura; consulte antes de responder de memória sobre a API/engine):
  - Código-fonte na tag `4.7.2-stable`: `~/.local/src/godot-4.7.2/`. A referência de classes fica em `doc/classes/*.xml` (e `modules/*/doc_classes/`), e o GDScript em `modules/gdscript/`.
  - Documentação (branch `4.7`): `~/.local/src/godot-docs-4.7/` (`.rst`). Tutoriais em `tutorials/`, guia do GDScript em `tutorials/scripting/gdscript/`.
- **Originais** (só leitura, em `~/.local/src/`): eAthena do TMW-BR (`tmw-br-dev/`), dados do TMW-BR (`themanaworld-br/`), `tmwa/` (o servidor do TMW), os dados atuais do TMW (`tmw-serverdata/`, `tmw-clientdata/`, clones rasos de `git.themanaworld.org/legacy/`), `manaverse/`, `hercules/`, `hercules-ml/`, `evol-hercules/`, e os dados do Moubootaur Legends (`ml-serverdata/`, `ml-clientdata/`, clones rasos de `git.themanaworld.org/ml/`). Consulte primeiro as tabelas `docs/ref-*.md`.
- **Outros projetos, para consulta** (só leitura, em `~/.local/src/`):
  - `tmw-mcp/`: cliente do TMW sem tela, em Python (MIT). Referência curta do protocolo do tmwAthena: `docs/tmw-mcp.md`.
  - `kenney/board-game-icons/`: o pacote de ícones (CC0) de onde saem os de `addons/manaGlade/core/ui/icons/` (`docs/cliente-tmwBr.md`, "Interface").
  - `sourceofmana/`: MMORPG com cliente e servidor na Godot 4.7.1 (código MIT; a arte tem licença à parte): `docs/sourceofmana.md`. Não abra no editor: ele reimportaria os assets do clone.
- POT das falas dos NPCs (o gerador da Godot não conhece o `l()`): `godot --headless --path . --script res://addons/gdMana/server/exportPot.gd` (no editor, **Projeto > Ferramentas > Gerar POT do servidor**). Os dois leem o `.pot` e as pastas das configurações `gdmana/translation/server_pot` e `server_pot_sources` do `project.godot` (`ScriptLang.SETTING_POT`/`SETTING_SOURCES`); o comando também aceita `-- <arquivo.pot> <pastas>...`. Depois, `msgmerge -U --backup=off --no-wrap server-data/locale/pt_BR.po server-data/locale/server.pot` (ou o Poedit do usuário) e traduzir as entradas novas.
- O SQLite (`godot-sqlite`) fica fora do git: instale uma vez por clone com `godot --headless --path . --script res://addons/gdManaTools/installSqlite.gd` (`docs/ferramentas.md`). Sem ele, tudo compila e só o `SqlitePlayerStore` fica sem uso.
- Mapas assados do TMW-BR: `godot --headless --path . --script res://addons/manaGlade/bakeTmx.gd -- 007 007-4` (sem argumentos, todos). Rode de novo quando o `.tmx` mudar.
- O cliente: `godot --headless --path . res://testes/testeCliente.tscn` joga a `testePraiaPorto` por um roteiro (uns 50 s) e termina com `N verificação(ões) ok`. Rode depois de mexer no cliente, e também a `testeSemServidor.tscn` (o cliente com uma sessão de mentira).
- As outras cenas de teste e como dirigi-las no headless: `docs/cenas-de-teste.md`. Para rodar todas as automáticas em paralelo (ou só algumas, pelo nome): `bash testes/rodarTodos.sh` (mesmo doc).

## Estrutura

**Pastas por destino** (para os presets de exportação, `docs/planejamento.md`): `server-data/` vai só para o servidor e `client-data/` só para o cliente, e nenhuma das duas cita a outra nos dados (o que as liga são os ids). No gdMana, as subpastas são `shared/` (os dois lados), `server/` e `client/`: nada em `shared/` cita as outras, e nada em `client/` cita `server/`. As pastas da raiz que não são de destino (`testes/`, `locale/`, `docs/`) podem citar qualquer uma.

| Pasta | Conteúdo |
|---|---|
| `addons/gdMana/` | Módulo **gdMana** (sem `plugin.cfg`: é só código de runtime). **Não depende do jogo**: nada ali cita `Enums`, `ItemTable`, `NpcBase` nem o autoload `db`. Para conferir, copie só a pasta para um projeto vazio e rode `--check-only` em cada `.gd` (também com só `shared/`, `shared/` + `server/` e `shared/` + `client/`) |
| `addons/gdMana/shared/` | `DialogChannel`, `WorldChannel` (o que o jogador vê do mapa), `PlayerSession` (o jogador como o cliente o vê, e os pedidos dele), `NetModule` (base dos módulos de rede: a fila e as mensagens; `docs/rede.md`), `NetSystem` (o módulo da entrada, avisos e ping), `NetDialog` (o da conversa), `NetState` (o do estado do jogador e dos pedidos dele), `NetWorld` e `NetWorldChannel` (o do mapa e do movimento), `NetChat` (o do chat), `Registry`, `ItemRes`, `ItemTableRes`, `MobRes`, `SpellInfo` (a magia como o cliente a vê), `MapGrid` (as paredes do mapa), `NumberText` (a separação de milhar), `ManaLog` (os erros e avisos) |
| `addons/gdMana/server/` | `ScriptRes`, `ScriptNode`, `WarpNode`, `Option`, `Map`, `MapInstance` (as instâncias), `MapArea` (quem vê quem no mapa), `PlayerServer` (em camadas: `PlayerBase` → `PlayerStatus` → `PlayerItems` → `PlayerLife` → `PlayerCombat` → `PlayerServer`; `docs/gdmana.md`, "Personagem"), os monstros e o combate (`Mob`, `MobSpawnNode`, `MobStatus`, `Battle`; `docs/combate.md`), `Server`, `LocalSession` (a `PlayerSession` no mesmo processo), `PlayerStore` (onde os jogadores são salvos), `TextPlayerStore` e `SqlitePlayerStore`, `ConsoleChannel`, `SimulatedChannel`, `NetChannel`, `ScriptLang` (tradução por jogador e o `.pot`), `ScriptPage` (os textos do `page()`) e `MarkdownText` (as partes montadas pelo script), `ItemUse` (uso de item), `Spell` (as magias; `docs/gdmana.md`, "Magias"), `Shop` (as lojas de NPC; "Lojas"), `exportPot.gd` e o `npc.txt` antigo |
| `addons/gdMana/client/` | `DialogBox` (`.gd` + `.tscn`), `PageBox` (a janela de página) e o `Markdown` dela, `UiChannel`, `NetDialogClient`, `NetSession` (a `PlayerSession` pela rede), `WorldView` e `ContentScale` (o tamanho das letras e dos ícones) |
| `addons/manaGlade/` | Biblioteca **Mana Glade** (sem `plugin.cfg`): mapas, sprites, seres, jogador, itens, o mundo na tela (`TmwWorld`), o controle (`TmwControl`), a interface (`ui/`) e a cena do cliente (`TmwClient`), e o `bakeTmx.gd` (`docs/cliente-tmwBr.md`). **Não depende do jogo** e, do gdMana, só usa o `shared/` e o `client/`, nunca o `server/`: os dados são achados pelo `TmwData` (configuração `managlade/data/root`), nunca por um caminho fixo. Para conferir, copie a pasta, o `addons/gdMana/shared/` e o `client/` para um projeto vazio e rode `--check-only` em cada `.gd` (para jogar sem o servidor, a `testeSemServidor`, `docs/cenas-de-teste.md`) |
| `addons/manaGlade/core/` | A parte **genérica** do Mana Glade (classes `Glade*`), para servir também a outros jogos: não cita o resto da pasta nem o formato TMW (`TmwData`, XML, `.tmx`), e não supõe 2D. O resto da pasta (`Tmw*`) é do formato TMW e vai sendo separado (`docs/cliente-tmwBr.md`, "Genérico e TMW"). Para conferir, o mesmo teste acima, só com o `core/` |
| `addons/tsvEditor/`, `addons/gdManaTools/` | Plugins de editor (`docs/ferramentas.md`) |
| `server-data/db/` | As tabelas do jogo e quem as carrega: `GameDb` (autoload `db`: entrega tudo ao `Registry`), `Enums` (enum `Quest`; o `Item` e o `Skill` vêm do `itemIds.gd` e do `skillIds.gd`), `items.tsv` (a tabela de itens, do `item_db.txt` do TMW-BR; `docs/dados.md`), `itemIds.gd` (enum `Item`, **gerado**), `ItemTable`, `Revanche` (o que a morte custa; `docs/combate.md`, "A revanche"), `skills.tsv` (as skills, do `skill_db.txt`), `skillIds.gd` (enum `Skill`, **gerado**), `skillCasts.tsv` (as magias, do `magic.conf`), `mobs.tsv` (os monstros), `mobsQuest.tsv` (as contagens das quests de caça), `mobsDruida.tsv` (os ovos dos companheiros e como evoluem), `shops.tsv` (as lojas dos NPCs) e `exp.txt`/`statpoint.txt` (as tabelas de nível) |
| `server-data/maps/` | `<id>_grid.res`: as paredes de cada mapa (`MapGrid`), **geradas** pelo `bakeTmx.gd` e citadas pela cena do `Map` |
| `server-data/npcs/` | `NpcBase` e os NPCs portados (`.gd` + `.txt` original); `items/`: scripts de uso de item (`ITEM_*`) |
| `server-data/npcsTmwBr/` | NPCs do TMW-BR (mapas 007 e 007-4, `.conf` original ao lado), uma cena `Map` por pasta |
| `server-data/locale/` | Tradução das falas dos NPCs: `server.pot` (**gerado** pelo `exportPot.gd`, não edite) e `pt_BR.po` |
| `server-data/pages/` | As páginas do `page()` em Markdown, `<id>.<idioma>.md` (`docs/gdmana.md`, "Páginas") |
| `server-data/server.tscn` | Autoload `server` (`Server` + jogadores de teste) |
| `client-data/` | Os dados do cliente (client data), **sem código**: `graphics/`, `maps/` e os XML, na estrutura do `tmwdata`, e as cenas de mapa **geradas** pelo `bakeTmx.gd` (`maps/*.scn`) |
| `locale/` | `pt_BR.po` e `pot.pot` da Godot (`tr()`): interface do cliente e itens |
| `testes/` | Cenas de teste (`docs/cenas-de-teste.md`) |
| `docs/` | A documentação por assunto (tabela acima) |

## Regras do gdMana que valem sempre

Os detalhes estão em `docs/gdmana.md`.

- **Hierarquia:** `ScriptRes` (gdMana) → `NpcBase` (jogo, com `const Item = Enums.Item`, `const Quest = Enums.Quest` e `const Skill = Enums.Skill`) → `NPC_*` / `ITEM_*`. O `NpcBase` sobrescreve os atalhos de quest, skill e item com os tipos do jogo e repassa com `super`: se o gdMana mudar uma assinatura, acompanhe no `NpcBase`.
- Para o gdMana, quests e itens são só **ids (`int`)**: o jogo os entrega pelo `Registry.setup(...)` no autoload `db`.
- **Sem ciclos de referência:** quem guarda as cópias dos NPCs é o jogador (Node), nunca o Resource original, e nenhum Resource guarda `self` numa variável.
- **Pausar não é paginar:** `dialog()` e `narrator()` não pausam; paginar é papel do canal. `await next()` só antes de um efeito que deve esperar a leitura. Ao portar, descarte os `next;` que só separam falas.
- `debug/gdscript/warnings/missing_await` é **Error**: corrotina sem `await` não compila (para disparar sem esperar, `@warning_ignore("missing_await")`).
- **Erros** em `addons/gdMana/`: `ManaLog.error`/`warning`, nunca `push_error`/`push_warning` puro (os testes recolhem os esperados); no script do NPC, `error(msg)` ou `ScriptRes.scriptLocation()`, para apontar a linha dele.
- **Funções do personagem** (vida, nível, exp...) ficam só no `PlayerServer` (`player.heal(...)`). Os atalhos do `ScriptRes` são só os de quest, skill e inventário.
- **Tradução:** as falas usam `l()`/`lg()` (idioma por jogador), e não o `tr()`, que fica para o cliente.
- Não volte para a Godot 4.6 (o cancelamento de conversa vazava; corrigido na 4.7).

## Convenções

- **Porte de scripts:** mantenha o `.txt` original ao lado do `.gd`. Cabeçalho com autores originais e `Description`/`Descrição`. Textos em inglês dentro de `l()` (ou `lg()`), sempre como texto literal (senão não entram no `.pot`), com a tradução pt-BR comentada acima do primeiro bloco. O `tr()` fica para o cliente (interface). Comandos ainda sem equivalente ficam comentados (`#warp(...)`, `#savepoint(...)`, `#setcamnpc()`); stubs ficam sob o comentário `# descobrir o comportamento destas funções` ou `##fixme`. O `select`/`menu` do gdMana devolve o índice **a partir de 0** (o eAthena começa em 1; as escondidas contam nos dois): ao portar, `case N:` vira `N - 1:`, conferindo pelo texto da opção, e não só pelo número. Se der, prefira `menu([op(texto, falas/função), ...])`, que dispensa o número. O menu que volta para ele mesmo (`goto L_Menu` no fim das opções) vira `menuLoop([...])`, com `.exit()` nas opções que saem. O rótulo que recebe `goto` de vários lugares vira um nó do `flow()`: `goto L_X` → `return _x`, nunca `await _x()` (recursão).
- **Idioma:** a API do **gdMana** (`addons/gdMana/`: classes, funções, variáveis, sinais) é em **inglês**, porque pode ser compartilhada; os **comentários** continuam em pt-BR. O código do jogo (`server-data/`, `testes/`) é em português, fora a API do eAthena que os scripts chamam. Comando com equivalente no eAthena/Evol leva o nome dele em camelCase (`countitem` → `countItem`, `getitemname` → `getItemName`); sem equivalente, um nome descritivo em inglês (`checkItems`, `getQuestBit`, `questStateError`). Não invente nomes que pareçam do eAthena. Mensagens de erro e textos de log do módulo também ficam em pt-BR (ex.: `'a conversa não começou'`, `[cancelado]`).
- **Nomes:** funções e variáveis em camelCase (`talkNpc`, `setTextVars`), não snake_case. **Parâmetro só leva `_` se não for usado** (na Godot, o `_` silencia o `UNUSED_PARAMETER`; ex.: `_delta`, ou os métodos vazios do `DialogChannel`). Se o nome sombrear um membro, escolha outro (`converse(withPlayer)` com o membro `player`) ou, em construtor, use `@warning_ignore("shadowed_variable")` com `self.x = x` (como no `Option._init`). Locais ainda costumam ter `_`. Classes de NPC: `NPC_Nome`; de item: `ITEM_Nome`.
- **Comando novo** (no `ScriptRes`, `PlayerServer`, `Map`...) entra também no `docs/comandos.md`: na tabela "gdMana × eAthena" se tem equivalente, senão em "Exclusivos do gdMana".
- **Porte do eAthena ou do ManaVerse:** ao portar uma função nova, acrescente a linha dela em `docs/ref-eathena-tmwbr.md` ou `docs/ref-manaverse.md` (nosso código, arquivo:linha do original, o que foi portado e o que falta).
- Indentação com **tabs**; comentários e mensagens de commit em pt-BR, curtos.
- **Comentários só quando necessários, e resumidos** (vale sobretudo no gdMana): uma linha que diga o porquê ou o que não é óbvio. Não repita o que o código ou o nome já dizem, nem narre o histórico da mudança; a explicação longa vai para `docs/`.
- Texturas usam filtro *nearest* por padrão (pixel art).

## Receitas

**Novo NPC:** criar `server-data/npcs/<nome>.gd` com `class_name NPC_<Nome> extends NpcBase`, criar um nó `ScriptNode` na cena e, no `npc` dele, um recurso **embutido** com esse script (é o padrão: não há `.tres` de NPC). Os textos vão em `l()`/`lg()`. Depois, regere o `server-data/locale/server.pot` (comando em "Executando": ele lê as pastas inteiras, não precisa registrar o arquivo) e atualize o `server-data/locale/pt_BR.po`. Não ponha scripts do servidor em `translations_pot_files`: lá fica só o que usa `tr()` (cliente e itens).

**Portar um NPC** do eAthena/Hercules: a skill `portar-npc` (`.claude/skills/portar-npc/`), que traz também um simulador de conversa pela linha de comando (`simular.tscn`).

**Novo item** e **novo campo de item:** `docs/dados.md`.

## Cuidados

- `server-data/db/itemIds.gd` e `skillIds.gd` são gerados: não edite, mude o `items.tsv` ou o `skills.tsv`. Eles ficam no git para o projeto compilar num clone novo antes da primeira importação.
- Não edite `.godot/`, `*.import`, `*.res` binários nem os `.glb`. Mantenha os arquivos `.uid` junto dos scripts ao mover/renomear (prefira mover pelo editor). Scripts e cenas em texto dá para mover com `git mv` (com o `.uid`), trocando os `path=` e rodando `--import`. Já os `.glb.import` guardam os caminhos dos sub-recursos extraídos (`.res`, materiais): mova os modelos só pelo editor.
- `.tscn`/`.tres` podem ser editados como texto, mas preserve `uid`, `ExtResource` ids e `load_steps`. Algumas cenas têm scripts embutidos (`sub_resource type="GDScript"`).
