# Planejamento: sistema de NPCs em GDScript

Objetivo: escrever NPCs em GDScript **com a mesma cara de um script eAthena** (diálogo linear, `next`, `select`, quests), mas **sem as dores do eAthena** (rótulos e `goto`, variáveis soltas, reiniciar o servidor para testar, erros sem pista de onde vieram).

**Decisão de arquitetura:** _escrever_ como eAthena, _executar_ como Godot. A API imita o eAthena e o `await` faz o papel da corrotina. O NPC só conversa com um **canal de diálogo**: **o script roda no servidor e o cliente só mostra**.

Versão: **Godot 4.7.2**.

---

## 1. Como funciona hoje

### 1.1 As peças

| Arquivo | Papel |
|---|---|
| `addons/gdMana/server/scriptRes.gd` | `ScriptRes`, base de todo NPC e uso de item: diálogo, pausas, quests, itens, erros. |
| `addons/gdMana/shared/registry.gd` | `Registry`: o gdMana só vê ids; o jogo entrega enums e tabela com `Registry.setup()` (autoload `db`). |
| `addons/gdMana/*/*Channel.gd` | Contrato com quem mostra a conversa (`shared/DialogChannel`) e as implementações `server/ConsoleChannel`, `server/SimulatedChannel` e `client/UiChannel`. |
| `addons/gdMana/client/dialogBox.*` | `DialogBox`: a caixa de diálogo do cliente (paginação, máquina de escrever, botões). |
| `addons/gdMana/server/scriptNode.gd`, `map.gd` | Nó que põe um NPC no mapa (recurso embutido) e o mapa que os registra pelo nome do nó. |
| `addons/gdMana/server/scriptLang.gd` | `ScriptLang`: tradução do `l()`/`lg()` pelo idioma do jogador (`server/locale/*.po`) e geração do `.pot`. |
| `addons/gdMana/server/playerServer.gd` | Quests, inventário, `channel`, cópias dos NPCs, `simulate()`/`simulateItem()`. |
| `server/npcs/` | O jogo: `Enums`, `NpcBase`, `ItemDb` e os NPCs portados. |
| `shared/db/items.tsv` | Tabela de itens (aba TSV), importada como `ItemTableRes` (`ItemTable`); gera `shared/db/itemIds.gd`. |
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
- Erros saem com `em res://server/npcs/<npc>.gd:<linha>`. Em `addons/gdMana/`, use `error(msg)` ou `ScriptRes.scriptLocation()`.
- A `testeGodette.tscn` deve sair sem `ObjectDB instances leaked`. Se voltar, `--verbose` ou ObjectDB Profiler (*Inbound References* mostra quem segura a cópia).

---

## 2. O que falta fazer

### Fase 4: dados do jogador (próxima)

- [ ] **Salvar e carregar** quests e itens (pelo nome do enum). ⚠️ O JSON da Godot lê números como `float`: bits 53 a 63 perdem precisão. Use `ConfigFile`/`var_to_str` ou grave as quests como texto.
- [ ] Limite de itens no inventário.

### Fase 3: conforto ao escrever NPC

- [x] **Funções e lambdas no `op()`** (`op(tr("Yes."), func(): dialog(...))`): o `menu()` chama a função com `await`, então ela pode pausar (`await next()`) e abrir outro `menu()`/`select()`. O retorno é ignorado (o `menu()` devolve só o índice). Cancelar no meio da função não roda o resto nem vaza. Exemplo: `funcPausa()` da Godette.
- [ ] **Comandos de eAthena que faltam**, conforme os portes pedirem (primeiro como stubs): `warp`, `savepoint`, `setcamnpc`/`restorecam`, `addtimer`/`deltimer`, `isLegacyAccount`, `displayBottom`, `npcTalk3`. Referência em `addons/gdMana/server/npc.txt`.
- [x] Croconut: descomentar `piouSlayer`, `woodenSword` e `artisBacksword` quando existirem no `items.tsv`.

### Ferramentas (opcionais)

- [ ] Testes automáticos (GUT/gdUnit4) comparando `sim.transcript` com o esperado.
- [ ] Botão "Testar conversa" no inspetor do `ScriptNode` (`@export_tool_button`, exige `@tool`).
- [ ] Contagem de objetos (`Performance.OBJECT_COUNT`) antes/depois dos cenários.
- [ ] Verificador de `await` esquecido em chamadas dinâmicas (só se causar bug real).

### Fase 6: tradução

- [x] **Traduzir pelo idioma do jogador**: `l()`, `lg()` e `await requestLang()` no `ScriptRes`, no lugar do `tr()` nos NPCs, e `player.lang` (o `Lang` do Evol). O `tr()` usa o idioma do processo, e no servidor cada jogador tem o seu; ele fica para o cliente (`DialogBox`, interface).
  - Quem traduz é o **`ScriptLang`** (`addons/gdMana/server/scriptLang.gd`), um gerenciador próprio: lê os `.po` com o `load()` da Godot (que entende `msgctxt`; o `OptimizedTranslation` do importador CSV não entenderia) e escolhe o idioma mais parecido (`compare_locales`). Não usa o `TranslationServer`, então o `.po` dos NPCs não precisa ir para o cliente. O `setup()` de novo relê os arquivos.
  - `lg` com um texto (o inglês igual, a tradução pelo gênero) ou dois (feminino primeiro). Os contextos são `female`/`male`, no lugar das chaves `texto#0`/`texto#1` do Evol.
  - `requestLang` como o do Evol: devolve o idioma (o Evol devolve o índice) e não muda o `player.lang`. O `DialogChannel` ganhou `requestLang()`/`askLang()`/`answerLang()`. O `sailors.gd` usa, como o original.
  - **POT do servidor:** `ScriptLang.exportPot()` (pelo menu do `gdManaTools` ou pela linha de comando, `exportPot.gd`) lê as pastas inteiras (`server/` e `addons/gdMana/server/`), sem depender do editor nem de `translations_pot_files`. É um leitor simples da GDScript, que pula comentários e textos. As traduções foram levadas do `locale/pt_BR.po` para o `server/locale/pt_BR.po` com `msgmerge`.
  - Testes: NPC `npcIdioma` e os cenários "Idioma" do `testeGodette` (inglês → português pelo `requestLang`, os dois gêneros).
- [x] **Limpar o POT da Godot** (`locale/pot.pot`, `locale/pt_BR.po`): regerado no editor, só com `items.tsv` e `dialogBox.tscn`, e o `.po` atualizado (`msgmerge` + `msgattrib --no-obsolete`). As falas dos NPCs ficaram só no `server/locale/`.
- [ ] `ln(singular, plural, n)`: plural (nome nosso; o Evol não tem). O `.po` já aceita (`get_plural_message`). Falta o `exportPot` gerar o `msgid_plural`.
- [x] Botão no editor para gerar o POT do servidor: **Projeto > Ferramentas > Gerar POT do servidor**, no plugin `gdManaTools` (o `itemImporter` renomeado, porque o gdMana não tem `plugin.cfg`). O `.pot` e as pastas ficam nas configurações `gdmana/translation/server_pot` e `server_pot_sources`, que o `exportPot.gd` sem argumentos também usa.
- [ ] Separar os dados de cliente do item (`icon`/`visual`) quando houver cliente (ver "Itens em público e privado" na Fase 8).
- [ ] Decidir junto com o `NetChannel` (Fase 8): hoje o servidor manda o texto já traduzido (como no Evol, e o `formatText()` fica onde está). O nome dos itens vem do `.po` da Godot, que o servidor também carrega.

### Fase 7: interface de diálogo

- [x] **`UiChannel`** com `RichTextLabel` (BBCode no lugar do `mesc`), paginação no cliente, máquina de escrever (`visible_ratio` + `Tween`), botões de opção. A caixa é a `DialogBox` (`addons/gdMana/client/dialogBox.tscn`), que não conhece o canal: o `NetChannel` do cliente pode usar a mesma. Teste: `testes/testeDialogo.tscn`.
- [x] Paginar fala longa que não cabe na caixa: a `DialogBox` divide a fala pelas linhas que cabem (`scroll_to_line` + `visible_characters`, sem barra de rolagem) e refaz a página se a caixa mudar de tamanho. Avisa quando pagina (`warnOverflow`); o corte manual é `[page]` (`DialogChannel.PAGE_BREAK`), feito pelo `ScriptRes.splitPages()`, que também serve nas traduções.
- [x] Escapar o BBCode das variáveis das falas (`{player}` com `[` virava tag): o `setTextVars` escapa (`DialogChannel.escapeBBCode`, `[` → `[lb]`), e só o `setTextVarsBBCode` aceita BBCode. O `formatText()` troca as `{chaves}` numa passada só (um valor `{x}` não vira outra variável), e o `dialog()` separa o falante antes, então um `: ` no valor não muda quem fala.
- [ ] Tag `[item=13.croconut]` (`db.getItemTag`) como link clicável (`[url]` + `meta_clicked`).
- [ ] `Tween.tween_await()` (4.7) para cutscenes esperando o jogador.

### Fase 8: servidor e rede

**Separar cliente e servidor antes da rede.** Hoje tudo roda junto: o cliente levaria os scripts dos NPCs, e o servidor, texturas e modelos sem uso. Um projeto só, com dois presets de exportação. O que é privado **não vai no PCK do cliente**: criptografar o PCK ou exportar o GDScript em tokens binários só atrasa (a chave fica no executável, e os tokens se descompilam).

- [x] **Pastas por destino.** Nada em `client/` ou `shared/` cita `server/`, e nada em `shared/` cita `client/`. O gdMana tem as mesmas três subpastas, para continuar um módulo só (copiar a pasta inteira para outro projeto) e ter os mesmos filtros de exportação:

  | Pasta | Vai para | Conteúdo |
  |---|---|---|
  | `addons/gdMana/shared/` | os dois | `DialogChannel`, `Registry`, `ItemRes`, `ItemTableRes` |
  | `addons/gdMana/server/` | servidor | `ScriptRes`, `ScriptNode`, `Option`, `Map`, `PlayerServer`, `Server`, `ConsoleChannel`, `SimulatedChannel` |
  | `addons/gdMana/client/` | cliente | `DialogBox`, `UiChannel` |
  | `shared/db/` | os dois | `items.tsv`, `itemIds.gd` (gerado), `ItemTable`. Depois: dados públicos dos itens e geometria dos mapas (colisão, navmesh, marcadores) |
  | `server/` | servidor | `npcs/` (`NpcBase`, `Enums` com o `Quest`, `ItemDb`, os NPCs e `items/`) e `server.tscn` (autoload `server`). Depois: dados privados dos itens |
  | `client/` | cliente | ainda vazia (ver o item abaixo) |

  - O `ScriptRes`, que o plano punha em `shared/`, é do servidor: ele usa `PlayerServer` e `Map`, e o cliente não roda script de NPC. O `Option` vai junto, porque só o `ScriptRes` o usa.
  - O `scriptFrame` agora pula a pasta **acima** da do `scriptRes.gd` (a raiz do gdMana, com `shared/` e `client/`).
  - Movido com `git mv` (com os `.uid`), trocando os `path=` nas cenas, no `project.godot`, no `items.tsv.import` (`source_file` e `enum_script`) e no padrão do importador. O POT foi regerado depois, e o `pt_BR.po` acompanhou.
  - Os testes (`testeGodette`, `testeDialogo`) ficam em `testes/`, fora das pastas de destino: são o modo "tudo junto" e podem citar qualquer pasta.
  - Conferido: `--check-only` de cada `.gd` do gdMana copiado para projetos vazios (só `shared/`, `shared/` + `server/`, `shared/` + `client/` e tudo), os 15 cenários do `testeGodette` sem vazamento, o `testeDialogo` carregando e os erros ainda apontando a linha do script.
- [ ] **Mover os experimentos 2.5D para `client/`, pelo editor** (`perspectiva/`, `teste_3d/`, `teste_depth/`, `sprites/`, `iso_map/` e os shaders e cenas de shader de `testes/`). Pelo editor porque os `.glb.import` guardam os caminhos dos sub-recursos extraídos (`sprites/*.res`, `teste_3d/assets/*.res`, os materiais de `teste_3d/`), e o `git mv` não os acompanha. Depois, conferir no `git status` se só mudaram caminhos e abrir as cenas 3D.

- [ ] **Mapa em duas camadas.** Hoje o `ScriptNode` embute o NPC na cena do mapa, o que amarra o script à cena do cliente. Separar em `mapa.tscn` (compartilhado) e `mapa_npcs.tscn` (só servidor, com os `ScriptNode`, instanciado por cima). No cliente, o NPC é só aparência (sprite, nome, posição), criada pelo `MultiplayerSpawner` com dados do servidor.
- [ ] **Itens em público e privado:** `name`, `desc`, ícone e tipo de um lado; `useScript`, efeitos e drops do outro. Duas tabelas `.tsv` ou o importador gerando dois recursos de uma tabela.
- [x] **Tradução das falas no servidor.** Os NPCs usam `l()`/`lg()`, e o `ScriptLang` traduz pelo idioma de cada jogador com o `server/locale/*.po`, que fica no servidor (ver Fase 6). O `.po` do cliente fica só com a interface e os itens, depois de regerado.
- [ ] **Autoloads:** os dois (`db` e `server`) estão em `server/`, então o preset do cliente quebra enquanto não forem separados. O `db` chama `Registry.setup` com `Quest`, que não existe no cliente (lá, setup só com os itens, ou as quests vindas do servidor se houver log de quests). A parte dos itens (`getItem`, `getItemTag`, `listItems`) pode ir para `shared/`. Ver também o `server` abaixo.
- [ ] **Presets de exportação:**
  - Cliente: *Resources → Exclude filter* `server/*, addons/gdMana/server/*` (só funciona se nenhuma cena do cliente carregar algo dali).
  - Servidor: *Export as dedicated server* (feature `dedicated_server`, `--headless` forçado), **Strip Visuals** no geral e **Remove** em `client/` e `addons/gdMana/client/`.
  - Cena inicial por feature tag (`application/run/main_scene.dedicated_server`) ou cena de boot com `OS.has_feature("dedicated_server")`.
  - Conferir exportando com *Export PCK/ZIP* em `.zip`.
- [ ] **Modo "tudo junto"** continua: um processo servidor + cliente (listen server), com o `UiChannel` local no lugar do `NetChannel`. Opcional: um terceiro preset "completo" para jogar com amigos.

Ordem: pastas → mapa em camadas → itens público/privado → presets e conferência dos `.zip` → `NetChannel` e transporte.

- [ ] **`NetChannel`** nos Nodes (`PlayerServer`, mesmo `NodePath` no cliente e no servidor), só com textos e números. Para isso o `PlayerServer` (hoje em `addons/gdMana/server/`) se divide: o nó e as RPCs em `shared/`, a lógica (quests, inventário, cópias) no servidor.

  | servidor → cliente | cliente → servidor |
  |---|---|
  | `showLines`, `showNext`, `showOptions`, `end` | `advance()`, `choose(index)` (servidor confere o índice) |

  - [x] **Primeira versão, só local** (`testes/testeRede.tscn`, ENet em `127.0.0.1:6901`): `NetDialog` (`shared/`, um nó com as RPCs dos dois sentidos, no mesmo `NodePath` nos dois lados), `NetChannel` (`server/`, o `DialogChannel` que manda pelo `NetDialog`) e `NetDialogClient` (`client/`, liga o `NetDialog` à `DialogBox`). Sem dividir o `PlayerServer`: **um `NetDialog` para todos**, que entrega cada resposta ao canal do remetente (`get_remote_sender_id()`). Falar com o NPC, usar o Croconut e cancelar são RPCs da cena de teste. Conferido no headless (servidor + cliente automático): falas, `next`/`close`, `menu`/`select`, `menuArray`, `requestLang`, uso de item, cancelar no meio e o cliente saindo no meio da conversa, sem erros e com o servidor saindo limpo.
  - [ ] **Rede por módulos: agrupar por quadro, isolar falhas e aceitar versões diferentes** (a opção "D", ampliada).

    **Por quê.** Hoje cada `rpc_id` vira um pacote UDP na hora (o `put_packet` do ENet sempre chama `flush()`). O MD5 do `@rpc` (só os **nomes** das funções) recusa cliente e servidor com funções diferentes, mas não pega argumentos mudados. O tmwa agrupa de graça (o `mes` só escreve no buffer da sessão, e o laço principal manda tudo num `send()`), mas vai tudo num TCP só: um pacote perdido trava o jogo inteiro.

    **Cada módulo tem uma fila e uma "via".** Os módulos são conversa, chat, estado, movimento etc. (tabela abaixo). A fila é do módulo, por peer, e sai no fim do quadro (`call_deferred`). Fim do quadro, e não "até o `await`": senão uma fala antes de um `sleep()` só sairia depois dele. A via é por onde a fila sai: um canal do ENet, uma conexão WebSocket própria ou um processo separado. O módulo não sabe qual é, como o NPC não sabe qual `DialogChannel` usa. Começa com tudo em canais do ENet; depois dá para tirar o chat para um processo próprio sem mexer no resto.

    **Três tipos de falha, três isolamentos:**
    - **Ordem** (um pacote `reliable` perdido segura os seguintes): os **canais do ENet** isolam, porque a ordem e o reenvio valem por canal. São até 255 canais, e a Godot reserva 2. Os nossos vão no `create_server(porta, maxClients, maxChannels)`/`create_client` e no `@rpc(..., canal)`.
    - **Banda** (um módulo enche a conexão): os canais **não** isolam, porque o controle de envio do ENet (`packetThrottle`, `windowSize`) é da conexão. Isola a aplicação: orçamento de bytes por tick e por módulo, prioridade (movimento e conversa antes do chat), tamanho máximo na entrada, anti-flood por jogador (antes de virar uma cópia para cada jogador) e descarte das mais velhas onde perder é aceitável (chat global sim, fala de NPC nunca).
    - **Lógica** (CPU, bug, o módulo caiu): só com conexão ou processo separado, como o tmwa (login, personagens e mapa são servidores diferentes). Na Godot, `SceneTree.set_multiplayer(api, caminho)` dá a um ramo da árvore uma conexão própria (ex.: um nó `chat` ligado a um processo de chat).

    | Módulo | Entrega | Canal | Proteção |
    |---|---|---|---|
    | Sistema (entrada, versão, ping, avisos) | reliable | 1 | pequeno e raro, sempre primeiro |
    | Conversa com NPC | reliable | 2 | sem descarte (já é pouco tráfego) |
    | Estado (itens, quests, vida, exp) | reliable | 3 | junta as mudanças do mesmo quadro |
    | Chat | reliable | 4 | tamanho máximo, anti-flood, descarte do global, prioridade baixa |
    | Efeitos (dano na tela, emotes) | unreliable | 5 | perder não importa: a vida de verdade vem pelo estado |
    | Movimento | unreliable_ordered | 6 | uma foto por tick, só de quem está perto (área de interesse, Fase 9); pode ser o `MultiplayerSynchronizer` |
    | Arquivos grandes (mapas, sprites, atualizações) | HTTP | fora do jogo | como a URL de updates do `0x0063` do tmwa |

    **Mensagens e versão:**
    - Uma RPC por sentido e por via: `_fromServer(messages)` e `_fromClient(messages)`, com `messages = [[tipo, dados...], ...]`. Com as RPCs fixas, o MD5 não muda, e a conferência passa a ser nossa.
    - **Tabela de tipos nossa**, como os números de pacote do tmwa. Na conversa: `LINES`, `NEXT`, `CLOSE`, `OPTIONS`, `END`, `ASK_LANG` e, do cliente, `ADVANCE`, `CHOOSE`, `LANG`. Tipo desconhecido é ignorado (cada mensagem já vem separada), e os dados podem ser `Dictionary` com campos opcionais.
    - **`PROTOCOL_VERSION`** no `_entrar` (como o `0x7530`/`0x7531` do tmwa): o servidor recusa ("atualize o cliente") ou desliga recursos.

    **Primeiro passo:** o `NetDialog` vira a fila e a via da conversa (canal 2), com a tabela de tipos e a versão. O `NetChannel` e a `DialogBox` mudam pouco. Os outros módulos seguem o mesmo molde quando existirem. Isso substitui a ideia de RPCs no nó de cada jogador (item abaixo), que fica só se o `MultiplayerSpawner` pedir.

    **Protocolos** (conferido na 4.7.2):

    | | Vantagem | Limitação |
    |---|---|---|
    | ENet (UDP, o atual) | canais, reliable e unreliable, nativo | não funciona no navegador |
    | WebSocket (TCP) | navegador, atravessa firewall | um fluxo só, tudo reliable e em ordem; dá para usar várias conexões (uma por módulo) |
    | WebRTC | canais reliable e unreliable no navegador | no desktop precisa do plugin `webrtc-native` (GDExtension) e de um servidor de sinalização |
    | TCP puro | é o que o cliente oficial fala (Fase 10) | um fluxo só por conexão |
    | HTTP | o que não é tempo real (atualizações, conta, histórico de chat) | não serve para o jogo em si |

    O QUIC/WebTransport (fluxos independentes numa conexão só) resolveria ordem e via de uma vez, mas a Godot 4.7.2 não tem nenhum dos dois.

    **`TmwaChannel`** (Fase 10): não depende disto. Ele terá a própria sessão, com buffer de bytes enviado no fim do quadro e `no_delay` ligado (o `StreamPeerTCP` manda na hora no `put_data`, e o Nagle, ligado por padrão, pode segurar dezenas de ms). Como no tmwa, tudo vai num TCP só, sem a separação por canal. Os canais de diálogo só traduzem; quem junta e envia é a sessão.
  - [ ] Levar as RPCs para o nó de cada jogador (o plano acima), quando houver `MultiplayerSpawner`.
  - [ ] Autenticação: hoje o jogador é o id do peer, e o idioma vem do cliente (`ScriptLang.findLang` limpa).

- [ ] Desconexão/saída do mapa → `cancelTalk()`; tempo limite para diálogo aberto (AFK).
- [ ] *(Depois)* Cada conversa como `RefCounted` próprio em vez de `duplicate()` do Resource.
- [ ] Transporte (ENet/WebSocket/WebRTC), `MultiplayerSpawner`/`Synchronizer`, servidor headless. Limite: uma `SceneTree` por processo.
- [ ] Rever o autoload `server` (`server/server.tscn`), carregado em todas as cenas, inclusive as 3D.

### Fase 9: desempenho (opcional, só quando o profiler pedir)

Na escala do TMW (até ~250 jogadores), um servidor Godot headless em GDScript cabe numa VPS de 1 GB. As medidas na 4.7.2 headless: ~92 MB de processo vazio, ~2,3 KB por `Node3D` com script, ~1,4 KB por `Resource` e ~130 ns por chamada de método GDScript tipado. O que pesa é a CPU da lógica quente (IA, visibilidade, combate), não o diálogo.

**O núcleo de diálogo fica em GDScript.** `ScriptRes`, canais, `menu` e `select` passam o tempo esperando o jogador. Reescrever em outra linguagem não ganha nada e perde o `await`, a recarga a quente e os erros com a linha do NPC (o Hercules faz o mesmo: motor em C, NPCs em script).

Antes de sair do GDScript, nesta ordem:

- [ ] **Medir:** profiler, monitores de `Performance` e um benchmark com N monstros e N jogadores.
- [ ] **Mapa do servidor como grade**, não física 3D: células andáveis num `PackedByteArray` (O(1)) e caminho pelo `AStarGrid2D` (C++ na engine). NavMesh e colisão 3D só no cliente. É o maior ganho, e é como o Hercules faz.
- [ ] **Monstro não é nó no servidor:** um gerenciador por mapa com arrays (`PackedVector2Array` de posição, `PackedInt32Array` de hp e estado). Os nós visuais ficam no cliente.
- [ ] **IA em 10 Hz** (os 100 ms do Hercules), distribuída entre frames, e servidor com `Engine.max_fps`/`physics_ticks_per_second` baixos.
- [ ] **Mapa sem jogador dorme:** monstros param, como as cópias dos NPCs que são descartadas quando o jogador sai.
- [ ] **Área de interesse:** grade de setores para mandar atualizações só a quem está perto (em MMO, a rede pesa mais que a CPU).
- [ ] **Fachada fina em GDScript** para monstros e combate (`map.spawnMonster(...)`, `player.attack(...)`), como as funções do personagem que ficam no `PlayerServer`. Assim a implementação pode trocar depois sem mexer nos NPCs.

Se ainda assim o tick do mundo dominar o frame:

- [ ] **Simulação do mundo em GDExtension** (Rust com godot-rust/gdext ou C++ com godot-cpp): grade, pathfinding, monstros, combate e visibilidade. **API grossa:** `world.tick(delta)` processa tudo e devolve eventos (`mob 12 morreu, matador = player 3`), e o GDScript reage (quest, drop, fala). Uma chamada por monstro por frame anula o ganho. Ganho esperado: 20 a 100x em laço numérico apertado; quase nada sobre o que já é C++ na engine.

  | | Prós | Contras |
  |---|---|---|
  | **Rust** (gdext) | segurança de memória, cargo, biblioteca reutilizável em outros jogos | bindings ainda sem 1.0, API muda entre versões, um build por plataforma |
  | **C++** (godot-cpp) | oficial, mesma linguagem da engine, pode virar módulo da engine | mais fácil errar com memória, build mais chato |
  | **C#** | o mais fácil, várias vezes mais rápido que GDScript | GC, limitações em algumas plataformas (web), segunda linguagem de script |

### Fase 10: cliente oficial do TMW (protocolo tmwAthena)

Objetivo: o jogador conecta no servidor gdMana com o cliente oficial (Mana 0.8, ManaPlus ou ManaVerse) sem perceber a diferença. O cliente só conhece **o protocolo** (os pacotes) e **os dados do cliente** (mapas, sprites, itens), que baixa do servidor de updates. É como funcionam os servidores alternativos (o TMW-BR, que se dividiu em vários).

**Protocolo do tmwAthena, não o do Evol2.** Os três clientes falam o tmwAthena; o Evol2 (Hercules) só o ManaVerse fala, e é o protocolo do Ragnarok inteiro. A referência é o [`tools/protocol.py`](https://github.com/themanaworld/tmwa/blob/master/tools/protocol.py) do tmwa: cada pacote com ID, nome, campos (offset e tipo), tamanho e descrição. O que o cliente espera de cada pacote está no ManaPlus (`src/net/tmwa/`).

- [ ] **Rede só com Godot:** `TCPServer` + `StreamPeerTCP` (funciona em qualquer plataforma, sem extensão), um processo escutando as portas de login, personagens e mapa. Pacotes binários little-endian (`get_u16`, `put_u32`...): 2 bytes de ID e, nos variáveis, 2 bytes de tamanho.
- [ ] **Tabela de pacotes gerada** a partir do `protocol.py` (como o `gdManaTools` gera o enum dos itens), em vez de escrita à mão.
- [ ] **Entrada no jogo** (IDs conferidos no `protocol.py`):
  - login: cliente `0x0064` (conta e senha) → `0x0063` (URL de updates) + `0x0069` (servidores) ou `0x006a` (erro)
  - personagens: cliente `0x0065` → `0x006b` (lista) → cliente `0x0066` (escolhe) → `0x0071` (endereço do mapa)
  - mapa: cliente `0x0072` → `0x0073` → cliente `0x007d` (mapa carregado)
- [ ] **`TmwaChannel`**, mais um `DialogChannel` (sem mexer nos NPCs):

  | `DialogChannel` | Pacote |
  |---|---|
  | `showLines` | `0x00b4` (uma linha de texto) |
  | `showNext` | `0x00b5` |
  | `showClose` | `0x00b6` |
  | `showOptions` | `0x00b7` (opções separadas por `:`) |
  | `advance()` ← | `0x00b9` |
  | `choose(i)` ← | `0x00b8` (a partir de 1; `0xff` = desistiu → `cancelTalk()`) |
  | `talkNpc` ← | `0x0090` (clique no NPC) |

  O BBCode vira os códigos de cor do cliente (`##1`...`##0`, os do `mesc`), e o falante vai como uma linha `[Nome]`. Input de número e de texto existe no protocolo (conferir os IDs).
- [ ] **Dados do cliente:** a URL do `0x0063` é uma pasta HTTP com os arquivos. O servidor e esses dados concordam nos ids: o id no `items.tsv` é o mesmo do `items.xml` do cliente, e os nomes dos mapas também. A colisão vem da camada de colisão dos mapas do Tiled (`.tmx`), lida como grade (a mesma da Fase 9). Os dados do TMW são livres (GPL/CC-BY-SA): dá para reaproveitar com os créditos e com outro nome.
- [ ] **Segurança do login.** Com os clientes oficiais, a proteção da senha no caminho depende do protocolo, não do servidor; só um cliente Godot próprio com TLS resolve. A análise do código (tmwAthena, ManaVerse, Hercules) fica em `SEGURANCA.local.md`, **fora do git** (`*.local.md` no `.git/info/exclude`). O servidor faz o resto direito:
  - Guardar com **PBKDF2-HMAC-SHA256 no formato do evol-hercules do ML**: 64 caracteres hex minúsculos (16 bytes de sal + os 16 primeiros bytes do PBKDF2), 100 mil iterações. Montado sobre o `Crypto.hmac_digest` (a 4.7.2 não tem bcrypt nem argon2), com sal de `generate_random_bytes(16)` e comparação com `constant_time_compare`. Testado em GDScript: bate com o vetor do RFC 7914 e com o PBKDF2 do OpenSSL (o mesmo do ML), ~180 ms por login. Assim, contas de um servidor ML podem ser importadas sem trocar a senha. O código está no `SEGURANCA.local.md`.
  - Toda conta nova nasce em PBKDF2, inclusive a criada pelo login (`nome_M`/`nome_F`).
  - Contas importadas em outros formatos (MD5 com sal do tmwAthena, SHA-256, texto puro): conferir no primeiro login e regravar em PBKDF2, como o plugin do ML faz.
  - Nunca registrar a senha no log, nem a errada.
  - Limitar tentativas por IP e por conta, e avisar o jogador para usar uma senha só deste jogo.
  - Com um cliente Godot próprio, conexão segura pronta (`StreamPeerTLS`, WebSocket `wss://`, ENet com DTLS). O servidor pode aceitar os dois: uma porta clássica para o cliente oficial e uma com TLS para o próprio.
- [ ] **O mundo é 2D em tiles**, como no cliente oficial. Os experimentos 2.5D ficam para um cliente Godot próprio, que pode falar o mesmo protocolo (um servidor, dois clientes).

Ordem mínima:

1. Login, personagem e mapa com uma conta fixa: o jogador aparece parado.
2. Andar (cliente `0x0085` → `0x0087`) e ver os outros jogadores.
3. Chat (cliente `0x008c` → `0x008d`).
4. NPC pelo `TmwaChannel`: o primeiro teste de verdade do gdMana com o cliente oficial.
5. Inventário e itens; warp (`0x0091`).
6. Monstros e combate (a parte maior).

Para validar: rodar o tmwAthena com o serverdata do Legacy localmente, comparar o tráfego (Wireshark) com o do gdMana e testar com o Mana 0.8 e o ManaVerse.

## Ordem sugerida

1. **Fase 4** (salvar e carregar).
2. **Fase 3** e ferramentas, conforme o incômodo aparecer ao portar NPCs.
3. **Fases 6, 7 e 8**, quando o sistema sair do console.
4. **Fase 10** depois da separação cliente/servidor da Fase 8 (o `TmwaChannel` pode ser testado antes, no console).
5. **Fase 9**, só se o profiler mostrar gargalo.
