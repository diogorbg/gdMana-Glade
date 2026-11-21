# CLAUDE.md

Guia para agentes trabalhando neste repositório. Comunique-se em **pt-BR**.

## Visão geral

Protótipo de **The Mana World (TMW)** na **Godot 4.7.2** (renderer Forward Plus, GDScript). O `project.godot` ainda registra `4.6` em `config/features` até ser salvo pelo editor 4.7. É um projeto experimental, com duas frentes independentes:

1. **Sistema de NPCs/scripts** — porte dos scripts eAthena/Hercules do Evol Online / Moubootaur Legends (`.txt`) para GDScript. Roda só no console (saída via `print_rich`), sem UI.
2. **Experimentos de renderização 2.5D** — sprites pixel art (billboard) em câmera perspectiva, mapas 3D pintados, shaders de profundidade/máscara e navegação por NavMesh.

Não há cena principal (`run/main_scene`) configurada: cada cena de teste é executada individualmente (F6 no editor).

## Executando

- A Godot roda no Windows; **não há binário `godot` no PATH do WSL**. Não tente rodar/validar via CLI — peça ao usuário para testar no editor quando necessário.
- Cena de teste do sistema de NPCs: `testes/testeGodette.tscn` (o script embutido, que estende `Map`, dispara as conversas; liga/desliga NPCs e players pela visibilidade dos nós).
- Cenas de renderização: `teste_3d/ilhaPirata_3D.tscn` (mais recente), `perspectiva/perspectiva.tscn`, `teste_depth/teste_depth.tscn`, `testes/viewport_teste.tscn`, `testes/shader_depth.tscn`.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `lib/` | Núcleo: `NpcRes`, `Map`, `NpcMap`, `PlayerServer`, `ItemRes`, `DB_Global`, `Server` |
| `npcs/` | `Const` (enums), `DataBase` (registro de recursos), NPCs portados (`.gd` + `.txt` original) |
| `npcs/items/` | Scripts de uso de item (ex.: `croconut.gd`), que também estendem `NpcRes` |
| `db/` | Recursos `.tres` de itens (`ItemRes`) e NPCs; `gen_items.gd` é **gerado** |
| `locale/` | `pt_BR.po` e `pot.pot` |
| `addons/trGenerator/` | Plugin de editor que gera chaves de tradução dos itens |
| `perspectiva/`, `teste_3d/`, `teste_depth/`, `sprites/` | Experimentos 2.5D, modelos `.glb` e sprites |
| `testes/` | Cenas de teste e uma coleção de shaders experimentais |

## Arquitetura do sistema de NPCs

- **Hierarquia:** `Const` (`@abstract`, `Resource` com os enums `Flag`, `Quest`, `Npc`, `Item`) → `NpcRes` (`@abstract`) → `NPC_*` / `ITEM_*`. `DataBase extends Const` guarda `ItemData`/`NpcData` como `const` com `preload`.
- **Autoloads:** `db` = `lib/dbGlobal.gd` (`DB_Global`: `getItem`, `getItemId`, `getItemTag`, `listItems`) e `server` = `testes/server.tscn`.
- **Mapa:** `Map` (`lib/map.gd`) percorre os filhos `NpcMap` no `_ready`, registra o `NpcRes` de cada um pelo nome do nó e chama `_onInit()` dos visíveis.
- **Instância por jogador:** `NpcRes.getNpc(player.name)` faz `duplicate()` do recurso, então cada player tem seu próprio estado. `npcMap` aponta para o recurso original compartilhado (útil para estado global do NPC).
- **Ciclo de vida:** `_onInit()` (mapa pronto) → `_onStart()` (primeira interação do player) → `_onTalk()` (via `player.talkNpc`) / `_onUse()` (via `player.useItem`). `_onUse` não está declarado na base — só existe nas classes de item.
- **API de diálogo** (em `lib/npcRes.gd`):
  - `dialog("Nome: texto", ...)` — divide em `": "` para extrair o falante; strings passam por `.format(dialogVars)`.
  - `setDialogVar`/`setDialogVars` — variáveis `{chave}`; `{player}` é definida automaticamente.
  - `NEXT` (constante `'[next]'`) dentro de listas de diálogo, `next()`, `close()`.
  - `await response(...)` com `op(texto, chaveOuDialogos, dialogos)` e `opif(condição, ...)`. **Sempre use `await`.** A intenção é retornar o índice da opção, a chave customizada ou o retorno do `Callable`, mas **hoje é uma simulação**: não há escolha do jogador, todas as opções ativas são impressas e todos os `Callable` executados, e o retorno é o do último `Callable` (ou `0`).
  - `next()` e `close()` só imprimem; ainda não pausam nada (o `await` neles retorna na hora). Não existe UI de diálogo.
- **Quests:** `getq/setq/hasq/delq` delegam para `PlayerServer.quest_data`, indexado pelo **nome** do enum `Quest`.
- `lib/npc.txt` é a classe `Npc` antiga (usa `TItem`/`TFlag`, que não existem mais). Está como `.txt` de propósito para não compilar — serve de referência para funções de inventário (`itemAdd`, `itemDel`, `itemChange`...) ainda não portadas.

## Convenções

- **Porte de scripts:** mantenha o `.txt` original ao lado do `.gd`. Cabeçalho com autores originais e `Description`/`Descrição`. Textos em inglês dentro de `tr()`, com a tradução pt-BR comentada acima do primeiro bloco. Comandos ainda sem equivalente ficam comentados (`#warp(...)`, `#savepoint(...)`, `#setcamnpc()`); stubs ficam sob o comentário `# descobrir o comportamento destas funções` ou `##fixme`.
- **Nomes:** funções e variáveis em camelCase (`talkNpc`, `setDialogVar`), não snake_case. Parâmetros/locais costumam ter prefixo `_`. Classes de NPC: `NPC_Nome`; de item: `ITEM_Nome`.
- Indentação com **tabs**; comentários e mensagens de commit em pt-BR, curtos.
- Texturas usam filtro *nearest* por padrão (pixel art). No `perspectiva/`, `pixel_size = 0.0313` e câmera a `z = 7.331` dão escala exata de 3x.

## Receitas

**Novo item:** adicionar ao enum `Const.Item` (`npcs/const.gd`) → criar `.tres` com script `ItemRes` em `db/` → registrar em `DataBase.ItemData` (`npcs/dataBase.gd`) → no editor, *Projeto > Ferramentas > Localization/Gerar Chaves de Item* (regera `db/gen_items.gd`; nunca edite esse arquivo à mão) → atualizar o `.po`.

**Novo NPC:** criar `npcs/<nome>.gd` com `class_name NPC_<Nome> extends NpcRes`, criar o `.tres` (ou recurso embutido) e anexá-lo a um nó `NpcMap` na cena. Se usar `tr()`, **adicione o arquivo a `internationalization/locale/translations_pot_files` no `project.godot`**, senão as strings não entram no POT.

## Cuidados

- Não edite `.godot/`, `*.import`, `*.res` binários nem os `.glb`. Mantenha os arquivos `.uid` junto dos scripts ao mover/renomear (prefira mover pelo editor).
- `.tscn`/`.tres` podem ser editados como texto, mas preserve `uid`, `ExtResource` ids e `load_steps`. Algumas cenas têm scripts embutidos (`sub_resource type="GDScript"`).
- Pendências conhecidas: `croconut.gd` tem stubs (`addItem`, `confirm_useItem`, `hasItem`) e `halfCroconut` não está em `ItemData`; `narrator.gd` chama `travelToArgaes()` de debug após o `match`; `mesqErro` está marcado como bugado.
