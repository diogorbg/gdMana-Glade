# Source of Mana: um MMORPG inteiro na Godot

MMORPG 2D de veteranos do TMW, com cliente e servidor em GDScript no mesmo projeto. Para nós, é o **exemplo mais próximo de um jogo destes publicado na Godot 4.7**: serve para comparar soluções de rede, desempenho, banco de dados, exportação e interface. Ele **não fala o protocolo do tmwAthena** (para isso, `docs/tmw-mcp.md`) e não segue o eAthena.

**Onde está:** `~/.local/src/sourceofmana/` (só leitura, **não abra no editor**: ele reimportaria os assets do clone), commit `6f433d1f` (02/12/2026), versão 0.0.9, Godot 4.7.1, de [github.com/sourceofmana/sourceofmana](https://github.com/sourceofmana/sourceofmana). Os caminhos abaixo são relativos a `sources/`, salvo os que começam por `/` (a raiz do clone). Nada dele foi portado ainda.

**Licenças:** o código é MIT. A arte e o design são CC BY-SA 4.0, com os créditos por arquivo no `/LICENSE.md`: copiar um gráfico exige levar o crédito e a licença.

## O que aproveitar, por fase

As fases são as do `PLANEJAMENTO.md`.

| Para | Veja | Seção |
|---|---|---|
| Fase 4 (salvar) | Migrações numeradas, cópias de segurança | Banco de dados |
| Fase 8 (rede) e `REDE.md` | Conferência de versão antes de aceitar o cliente, agrupamento de mensagens, intervalo mínimo por pedido, vários transportes juntos | Rede |
| Fase 8 (exportação) | Preset do servidor sem os visuais, CI, atualização do cliente, reinício com aviso | Exportação e operação |
| Fase 9 (desempenho) | Área de interesse, mapa vazio que dorme, criação dos seres com limite de tempo por quadro | Mundo |
| Cliente e interface | Janelas, controle e toque, balões que não se cobrem | Interface |
| NPCs | Câmera, destaque da interface, gatilhos | NPCs |
| Magias (Combate) | A skill mandada ao cliente, o nível de skill para usar uma arma | Habilidades |

## Diferenças para o nosso

| Assunto | Source of Mana | Aqui |
|---|---|---|
| Cliente e servidor | Um projeto só; o código do servidor vai também no cliente | `server-data/` e `client-data/` separados; `shared/`, `server/` e `client/` no gdMana |
| Movimento | Livre, em pixels, com `NavigationAgent2D` no servidor | Em tiles, com `MapGrid` |
| Mapas | `.tmx` importado no editor por um plugin | `.tmx` assado pelo `bakeTmx.gd` |
| Conversa | Fila de passos montada de uma vez | Corrotina com `await` |
| Tradução das falas | Não há (textos em inglês) | `l()`/`lg()`, por jogador |
| Dados | Um `.tres` por item, monstro, quest | `items.tsv` e `mobs.tsv` |
| Id | Hash do nome (`"Nome".hash()`) | Número do TMW |
| Nomes no código | Funções em PascalCase | camelCase |

## Pastas

| Pasta | Conteúdo |
|---|---|
| `launcher/` | Autoload `Launcher`: cria os serviços do cliente e do servidor; `FSM` (login → personagens → jogo) e `Updater` |
| `network/` | Autoload `Network` (todas as RPCs), os transportes, `client/` e `server/` |
| `world/` | O servidor do mundo: mapas, instâncias, warp, troca, comandos, desligamento |
| `actor/`, `ai/`, `skill/` | Os seres: `agent/` é o lado do servidor, `entity/` o do cliente |
| `map/` | O mapa no cliente |
| `gui/`, `input/`, `shaders/` | Interface, controles e shaders |
| `db/`, `cell/`, `sql/` | Dados do jogo e o banco |
| `scripts/` | Os scripts dos NPCs |
| `/presets/` | Dados em `.tres` e cenas (`presets/maps/` é gerado e não está no clone) |
| `/data/` | Mapas `.tmx`, gráficos, configuração e migrações do banco |
| `/addons/` | `tiled_importer`, `game_data_manager`, `godot-sqlite`, `webrtc_native`... |
| `/docs/adding-a-quest.md` | O tutorial deles de NPC e quest, com a tabela das propriedades no Tiled |

**Cliente e servidor juntos:** `Launcher.Mode(client, server)` (`launcher/Launcher.gd:31`) cria os serviços de cada lado. O argumento `--server` sobe só o servidor (`:155`), a 30 quadros e 30 ticks por segundo. No editor, o cliente sobe também o servidor no mesmo processo.

## Rede

Leia junto com o `REDE.md`.

**Um ponto de saída.** Todas as `@rpc` ficam no autoload `network/Network.gd`, e toda chamada passa por `CallServer` (`:581`) ou `CallClient` (`:597`), que escolhem o transporte. No mesmo processo, chamam o objeto direto com `callv.call_deferred`: o jogo local percorre o mesmo caminho do remoto. É o papel da nossa `PlayerSession`, resolvido com um nó só em vez de uma interface.

**Canais** (`EChannel`, `:21`): `CONNECT`, `ACTION`, `MAP`, `NAVIGATION`, `ENTITY` e `BULK`, com um canal `_UNRELIABLE` à parte para `MAP`, `NAVIGATION` e `ENTITY`.

**Transportes juntos.** O servidor abre ENet, WebSocket e WebRTC ao mesmo tempo. Cada um é um `NetInterface` com a própria `SceneMultiplayer` e `poll()` manual (`network/Interface.gd`).

- O WebRTC é só para o cliente web. Ele entra por WebSocket, que serve de sinalização, e depois passa para o WebRTC; se este cair, volta para o WebSocket (`network/server/Server.gd:477`-`:527`, `network/client/Client.gd:549`-`:597`).
- A configuração dos canais do WebRTC tem de seguir a ordem do `EChannel` (`network/NetworkCommons.gd:96`).

**Agrupamento.** `Bulk(método, args, peer)` junta as chamadas iguais do quadro. No `_process`, 3 ou mais viram um `BulkCall` só (`network/Interface.gd:24`, `:53`). O `BulkCall` é confiável, então uma atualização não confiável, quando agrupada, chega por outro canal e fora de ordem. O `FrameID` (`NetworkCommons.gd:35`) descarta as velhas.

**Versão.** `ComputeProtocolVersion` (`NetworkCommons.gd:66`) faz o hash dos nomes e da configuração (modo, canal, entrega) de todas as RPCs. O servidor confere no `auth_callback` da `SceneMultiplayer`, antes de aceitar o peer (`Server.gd:587`). Vale copiar a **conferência no `auth_callback`**. O hash não vê os argumentos, então mudar a assinatura de uma função passa despercebido: o nosso `PROTOCOL_VERSION` escrito à mão continua necessário.

**Pedidos demais.** Cada método tem um intervalo mínimo por peer (`Peers.Footprint`, `network/server/Peers.gd:99`): 50 ms por padrão, 1 s no login, nenhum para andar (`NetworkCommons.gd:51`). O pedido adiantado é descartado. É mais simples que o orçamento por módulo do `REDE.md`, mas não limita o total.

## Movimento

1. O cliente manda a direção ou o destino, só quando muda (`input/Action.gd:152`).
2. O servidor anda com `NavigationAgent2D` e manda velocidade e posição (`NotifyPosition`, `actor/agent/BaseAgent.gd:330`): confiável quando o estado muda, não confiável no resto.
3. O cliente anda pela velocidade recebida e absorve a diferença aos poucos. Acima de 64 px, pula para o lugar certo (`actor/entity/Entity.gd:48`, `:134`).

Não há previsão: o próprio jogador só anda quando o servidor responde. A correção gradual serve para nós, mesmo com movimento em tiles.

## Mundo

**Mapa e instância.** `WorldMap` guarda os dados e `WorldInstance` é uma cópia viva: um `SubViewport` com física e navegação próprias. `WarpInstance` (`actor/agent/NpcCommons.gd:157`) cria uma cópia só para o jogador, destruída quando esvazia (`world/WorldAgent.gd:45`).

**Mapa vazio dorme** (`RefreshProcessMode`, `world/WorldInstance.gd:67`). Um tempo depois de sair o último jogador, o mapa vai para `PROCESS_MODE_DISABLED` e os timers da IA param. Se algum script ainda tiver um timer ligado, espera mais. Um ser parado também desliga o próprio `_physics_process` (`BaseAgent.gd:361`).

**Área de interesse.** É um retângulo do tamanho da tela do jogador, que o cliente informa (`SetViewportSize`, `Server.gd:260`), com borda de 64 px e um máximo.

- `NotifyNeighbours` (`Network.gd:523`) manda o estado só a quem vê o ser, o estado completo a quem passou a ver e a remoção a quem deixou de ver.
- `UpdateVisibility` (`actor/agent/variants/PlayerAgent.gd:168`) refaz a lista a cada segundo ou a cada 16 px andados.
- Ao entrar no mapa, o jogador recebe a lista inteira dos seres (`SendArrival`, `world/World.gd:53`), mas o cliente só cria cada um quando ele entra na vista.

**Criação sem engasgo.** O cliente cria os seres novos com um limite de 2 ms por quadro, os mais perto primeiro (`AddPendingEntities`, `map/Map.gd:175`). E carrega em thread os mapas vizinhos, guardando até 10 (`map/MapPool.gd:52`).

**IA** (`ai/AI.gd`, `ai/AICommons.gd`). Uma máquina de estados (parado, andando, atacando, desligado) com comportamentos combináveis: pacífico, agressivo, imóvel, líder, seguidor, ladrão, medroso... Roda por timer, de 1 a 5 s, e não por quadro.

**Troca entre jogadores** (`world/WorldTrade.gd`). Bom modelo para a nossa. Cada mudança na oferta aumenta a `revision` e desfaz o aceite dos dois. O aceite leva o número da revisão que o jogador viu, e um número velho não vale. No fim, o servidor confere tudo de novo antes de mexer nos inventários (`Commit`, `:133`).

## Mapas e dados

**Importador** (`/addons/tiled_importer/`). Cada `.tmx` vira arquivos separados: as camadas para o cliente, os spawns e warps para o servidor, e a navegação. NPCs, monstros e warps são objetos no Tiled, com o script nas propriedades. Aqui eles ficam na cena do `Map`.

**Dados** (`db/DB.gd`). Os `.tres` carregam em threads (`Preload`, `:164`). As entidades têm herança: uma variante só diz o que muda (`GetMergedEntity`, `db/instance/EntityData.gd:51`). `StripUnused` (`:251`) apaga da memória o que o lado não usa, mas os arquivos vão para os dois.

**Aba de edição** (`/addons/game_data_manager/`). Tabelas no editor com edição em massa e um simulador de combate. O simulador é uma boa ideia para o nosso `mobs.tsv`.

## NPCs

Cada NPC tem dois scripts, os dois `NpcScript` (`actor/agent/NpcScript.gd`): o `player_script`, com uma cópia por jogador que conversa, e o `own_script`, um só, do próprio NPC (timers, gatilhos, quem entra e sai da área).

**A conversa é uma fila.** `OnStart()` roda inteiro na hora. `Mes`, `Choice(texto, função)` (`:243`) e `Action` só enfileiram, e `ApplyStep` (`:450`) toca um passo por clique. Duas consequências, que o nosso `await` evita:

- Dar item e mudar quest também entram na fila: a mesma função não consegue ler o que acabou de mudar.
- Fechar a conversa no meio **executa** as ações que sobraram (`FlushRemainingActions`, `:541`). O nosso `cancelTalk` descarta o resto.

**Ideias para a nossa API:**

- `LookAtNpc` (`:207`) e `ResetCamera`: o `setcamnpc` que nos falta.
- `OpenUI` (`:185`) e `HighlightUI`: abrir e destacar uma parte da interface, para tutoriais.
- `Think` e `Narrate`: pensamento e narração, separados da fala.
- `ExchangeItems` (`:367`): tira e dá itens numa operação só, que falha inteira se não couber.
- O gatilho de warp ignora quem já está em warp (`isWarping`, `scripts/generic/WarpGlobal.gd:9`), para não disparar duas vezes.

## Habilidades

Uma habilidade é um `SkillCell` (`cell/SkillCell.gd`), um `.tres` por habilidade em `/presets/cells/skills/`. A categoria pode ser magia (`SPELL`), golpe (`PHYSICAL`) ou habilidade (`ABILITY`), e cada uma tem alcance, alvo, recarga, tempo de conjuração, projétil e modificadores (custo de mana e de fôlego, dano, cura).

- **No jogador:** só o nível, `Progress.skills: Dictionary[int, int]` (`actor/Progress.gd:7`), salvo na tabela `skill (char_id, skill_id, level)` (`sql/SQL.gd:324`). É o mesmo modelo do nosso `PlayerServer.skills` e do Hercules.
- **O nível só libera:** `HasSkill(cell, nível)` (`Progress.gd:55`) e, nas armas, `requiredSkillLevel` (`skill/SkillCommons.gd:156`). Os modificadores são fixos, e o nível não muda nem custo nem efeito. Aqui, o `lv` entra nas fórmulas (`docs/gdmana.md`, "Magias").
- **Quem ensina:** o NPC, pelo `TeachSkill(id, nível)` (`actor/agent/NpcCommons.gd:207`). A mudança vai ao cliente na hora (`Network.UpdateSkill`, `Progress.gd:73`), o que falta aqui.

## Banco de dados

SQLite pelo `godot-sqlite`, em `sql/SQL.gd`.

- **Migrações:** arquivos `.sql` numerados em `/data/conf/migrations/`, aplicados em ordem. A versão atual fica numa tabela (`ApplyMigrations`, `sql/SQL.gd:24`).
- **Uso:** modo WAL e `busy_timeout`. Um banco modelo é copiado na primeira vez.
- **Quando salva:** todos os jogadores a cada 10 minutos (`BackupPlayers`, `world/World.gd:152`), quem sai do jogo (`network/server/Server.gd:211`) e os dois lados logo depois de uma troca.
- **Cópias de segurança:** diária, semanal e mensal, numa thread, com `backup_to`, que copia o banco em uso (`sql/SQLBackups.gd:68`).
- **Tabelas:** conta, personagem, atributos, itens, equipamento, habilidades, quests, bestiário, banimentos. Cada quest é um número só: 0 não começou, 255 completa.

**Não copie** a transação do `RefreshCharacter` (`:139`): ela faz `COMMIT` mesmo quando uma das partes falha, e o personagem pode ficar salvo pela metade. O certo é `ROLLBACK` quando `success` for falso.

## Exportação e operação

**Presets** (`/export_presets.cfg`): Windows, Android, Linux, macOS, iOS, Web e o servidor Linux. O do servidor (`:984`) usa `dedicated_server=true` e `customized_files={"res://": "strip"}`, que troca texturas e outros visuais por substitutos vazios. Os do cliente tiram só os `.tmx`, os docs e os plugins. Os scripts dos NPCs e os spawns vão no cliente; os nossos filtros por pasta precisam fazer mais do que isso.

**Teste e produção.** A feature `production` do preset separa as portas, o banco e as cópias de segurança (`LauncherCommons.IsTesting`, `launcher/LauncherCommons.gd:27`). Uma versão de teste nunca toca nos dados de verdade.

**CI** (`/.github/workflows/`). O `export.yml` exporta todas as plataformas numa matriz, com as versões da Godot e dos plugins lidas de `/versions.cfg`. O `release.yml` junta tudo, com a loja snap e o instalador do Windows.

**Atualização do cliente** (`launcher/Updater.gd`). No Windows, o Velopack baixa o pacote, confere o SHA256 e reinicia. Nas outras plataformas, só avisa da versão nova.

**Reinício do servidor.** Um arquivo-sinal faz o servidor recusar conexões novas, avisar os jogadores, desconectar todos e sair (`world/ShutdownCanary.gd`). O comando `/deploy` chama o script que atualiza (`world/ServerDeploy.gd`, `/tools/deploy/`).

**Comandos de administrador:** `debug/CommandManager.gd` e `world/WorldCommands.gd`, cada um com o nível de permissão exigido.

## Interface

| Arquivo | O que faz |
|---|---|
| `gui/WindowPanel.gd` | Janela que arrasta, redimensiona e gruda na borda |
| `gui/FloatingWindows.gd` | Reposiciona as janelas pela proporção quando a tela muda de tamanho |
| `gui/Dialogue.gd` | Conversa com histórico rolável, texto letra a letra e altura que cresce com o conteúdo. No máximo 4 opções, uma por botão do controle |
| `gui/UIHighlight.gd` | Destaca um pedaço da interface (tutorial) |
| `gui/Sticks.gd` | Direcional na tela, para toque |
| `input/DeviceManager.gd` | Detecta teclado, controle ou toque, e troca cursores e ícones |
| `gui/settings/InputBindings.gd` | Troca de teclas pelo jogador |
| `map/Entities.gd:18` | `RearrangeSpeech`: empilha os balões de fala que se cobrem |
| `shaders/ColorPalette.gdshader` | Troca cores exatas por uma paleta, como a nossa tinta |
| `shaders/EntityOutline.gdshader` | Contorno do ser apontado |
| `shaders/HQ4x.gdshader`, `CRT.gdshader` | Filtros de tela para pixel art |
