# Planejamento: sistema de NPCs em GDScript

Objetivo: escrever NPCs em GDScript **com a mesma cara de um script eAthena** (diálogo linear, `next`, `select`, quests), mas **sem as dores do eAthena** (rótulos e `goto`, variáveis soltas, reiniciar o servidor para testar, erros sem pista de onde vieram).

**Decisão de arquitetura:** _escrever_ como eAthena, _executar_ como Godot. A API imita o eAthena e o `await` faz o papel da corrotina. O NPC só conversa com um **canal de diálogo**: **o script roda no servidor e o cliente só mostra**.

Versão: **Godot 4.7.2**. O que já está feito fica no CLAUDE.md e no histórico do git; aqui fica o que falta.

---

## 1. Regras que não mudam

### 1.1 Onde está cada coisa

Na tabela "Estrutura" do CLAUDE.md.

### 1.2 Cópias por jogador

- **Cada jogador conversa com uma cópia** do NPC (= `.@vars`); `original` é o recurso compartilhado (= `.vars`).
- **Quem guarda as cópias é o jogador**, e nenhum Resource guarda `self` (`original` é getter): senão forma ciclo e vaza. Ao trocar de mapa, o `player.warp` esquece as cópias, menos a da conversa atual (o script segue depois do warp).

### 1.3 Pausar não é paginar

- **Paginar** é papel do canal (só o `UiChannel`, no cliente).
- **Pausar** (`next`/`close`) segura o script antes de um efeito: item, quest, câmera, warp, timer. Ao portar, descarte os `next;` que só separam falas.
- `missing_await = Error` só pega quando a Godot sabe o tipo (não pega `Callable.call()`, variáveis sem tipo, `_onTalk()` sobrescrito).

### 1.4 Cancelamento (não mexer sem reler)

- `player.cancelTalk()` **descarta a cópia**; a Godot cancela os `await` pendentes dela.
- **Limitação:** se algo segurar a cópia (ex.: lambda guardado), o script fica preso no próximo `next`/`close`/`menu`.
- Na 4.6.x isso vazava (corrigido na 4.7, godotengine/godot#117053). Não voltar para a 4.6.

### 1.5 Vazamentos

A `testeGodette.tscn` deve sair sem `ObjectDB instances leaked`. Se voltar, `--verbose` ou ObjectDB Profiler (*Inbound References* mostra quem segura a cópia).

---

## 2. O que falta fazer

### Fase 4: dados do jogador (próxima)

- [ ] **Salvar e carregar** quests, itens e equipamento (pelo nome do enum). ⚠️ O JSON da Godot lê números como `float`: bits 53 a 63 perdem precisão. Use `ConfigFile`/`var_to_str` ou grave as quests como texto.
- [ ] Limite de itens no inventário.
- [ ] **Equipamento, o que falta** (o `PlayerServer.equip` já equipa, confere o nível e soma o `atk`/`def` no `calcStatus`, e o jogador já veste):
  - O `equipScript` rodando (os bônus de atributo, como o `bonus bStr` do eAthena) e o `mbonus` (a magia).
  - Flechas: o arco (`view` 11) equipa a munição sozinho, e cada tiro gasta uma.
  - Sprite da arma no ataque: no TMW, a maioria das armas só tem a ação `attack` (ex.: a adaga), então só aparece quando o jogador atacar.
  - Equipar pela rede (o pedido do cliente e o `equipChanged` para os outros jogadores), junto com o resto da Fase 8.

### Combate

Já feito: os atributos e o status do jogador (`PlayerServer.calcStatus`) e o estado de combate dos monstros (`testes/statusMonstro.gd`). Começa no `testes/servidorMonstros.gd` e vai para o gdMana quando funcionar (as funções gerais no gdMana, as contas do TMW-BR vindas do jogo, como a "fachada fina" da Fase 9). As fórmulas são as do eAthena do TMW-BR (`battle.c`, `pc.c`, `mob.c`), só o ataque normal, conferidas linha a linha.

- [ ] **O jogador ataca:** ao chegar no alcance (`attackRange`), um golpe a cada `adelay`. Acerto contra esquiva, crítico, esquiva perfeita e dano pelo `battle_calc_pc_weapon_attack` (o `battle_get_critical` tira a sorte do `critical` de novo). No cliente: a ação `attack` (e o sprite da arma), o número do dano e o monstro parado pelo `dmotion`.
- [ ] **O monstro morre:** a ação `dead`, some e renasce pelo `delay1`/`delay2` do `_mobs.txt`. A exp (`baseExp` × `xpBonus` / 1024) e os drops (`dropNPer`), primeiro direto no inventário.
- [ ] **O monstro revida:** quem levou dano persegue e ataca quem bateu, e o agressivo (bit 4 do `mode`) ataca quem chega perto (o `mob_ai_sub_hard`). Dano pelo `battle_calc_mob_weapon_attack`.
- [ ] **O jogador morre:** a ação `dead` e a volta ao hospital (o `#punicaoMorte` do 007-4), com o `savepoint`.
- [ ] **Subir de nível:** a tabela do `exp.txt` do TMW-BR e os pontos de atributo (`statpoint.txt`).
- [ ] **Interface:** barras de vida, mana e exp, e a vida do alvo selecionado.

### Fase 3: conforto ao escrever NPC

- [ ] **Toque ao chegar sem andar:** no eAthena, o `pc_movepos` (empurrão de skill, teleporte de magia no mesmo mapa) também toca a área de chegada. Aqui, só o `moveTo` (o passo) toca; o `warp` não, como no `pc_setpos`.
- [ ] **Warp:** o `"SavePoint"` e o `"Random"` do `warp`, e destino em parede (o eAthena sorteia outro tile; o servidor ainda não tem a colisão do mapa, e o `testePraiaPorto` põe no livre mais perto).
- [ ] **Comandos de eAthena que faltam**, conforme os portes pedirem (primeiro como stubs): `savepoint`, `setcamnpc`/`restorecam`, `addtimer`/`deltimer`, `isLegacyAccount`, `displayBottom`, `npcTalk3`. Referência em `addons/gdMana/server/npc.txt` e `COMANDOS_HERCULES.md`.

### Ferramentas (opcionais)

- [ ] Testes automáticos (GUT/gdUnit4) comparando `sim.transcript` com o esperado.
- [ ] Botão "Testar conversa" no inspetor do `ScriptNode` (`@export_tool_button`, exige `@tool`).
- [ ] Contagem de objetos (`Performance.OBJECT_COUNT`) antes/depois dos cenários.
- [ ] Verificador de `await` esquecido em chamadas dinâmicas (só se causar bug real).

### Fase 6: tradução

- [ ] `ln(singular, plural, n)`: plural (nome nosso; o Evol não tem). O `.po` já aceita (`get_plural_message`). Falta o `exportPot` gerar o `msgid_plural`.
- [ ] `client/tmwBr/items.xml` no POT da Godot: o `name` e o `description` de cada item (o `TmwItems` já entrega crus, e quem mostra passa pelo `tr()`). Hoje só o `name` do `items.tsv` entra, pelo `itemParser`.
  - O `msgid` precisa ser o texto **original em inglês do TMW oficial** (themanaworld.org), e o texto pt-BR do TMW-BR vira a tradução no `locale/pt_BR.po`. O `items.xml` do TMW-BR já está em português: não serve de `msgid`.
  - Consultar o `items.xml` do client-data do TMW oficial (não está na máquina: o `client-data` do `~/.local/src/tmwa-server-data` é um submódulo vazio). Conferir item por item se o id é o mesmo item lá (os do TMW-BR abaixo de 3000 parecem ter vindo do TMW oficial; os acima, como 3022 e 3143, são do TMW-BR e não têm original em inglês: precisam de um texto em inglês novo).
  - Os ids ≤ 25 já estão em inglês (o `pt_BR.po` tem as traduções das descrições, do tempo em que elas ficavam no `items.tsv`).
  - Como: um parser do `items.xml` (no `gdManaTools`, como o `itemParser` do `.tsv`) ou um arquivo de inglês ao lado com `id → name/description`. Decidir o que fazer com o `effect` (também é texto).

### Fase 7: interface de diálogo

- [ ] Tag `[item=13.croconut]` (`db.getItemTag`) como link clicável (`[url]` + `meta_clicked`).
- [ ] `Tween.tween_await()` (4.7) para cutscenes esperando o jogador.

### Fase 8: servidor e rede

**Separar cliente e servidor antes da rede.** Um projeto só, com dois presets de exportação. O que é privado **não vai no PCK do cliente**: criptografar o PCK ou exportar o GDScript em tokens binários só atrasa (a chave fica no executável, e os tokens se descompilam). As pastas por destino já existem (CLAUDE.md, "Estrutura").

Ordem: mover os experimentos → mapa em camadas → itens público/privado → autoloads → presets e conferência dos `.zip` → rede por módulos.

- [ ] **Mover os experimentos 2.5D para `client/`, pelo editor** (`perspectiva/`, `teste_3d/`, `teste_depth/`, `sprites/`, `iso_map/` e os shaders e cenas de shader de `testes/`). Pelo editor porque os `.glb.import` guardam os caminhos dos sub-recursos extraídos, e o `git mv` não os acompanha. Depois, conferir no `git status` se só mudaram caminhos e abrir as cenas 3D.
- [ ] **Mapa em duas camadas.** Hoje o `ScriptNode` embute o NPC na cena do mapa, o que amarra o script à cena do cliente. Separar em `mapa.tscn` (compartilhado) e `mapa_npcs.tscn` (só servidor, com os `ScriptNode`, instanciado por cima). No cliente, o NPC é só aparência (sprite, nome, posição), criada pelo `MultiplayerSpawner` com dados do servidor.
- [ ] **Itens em público e privado:** `name`, `desc`, ícone (`icon`/`visual`) e tipo de um lado; `useScript`, efeitos e drops do outro. Duas tabelas `.tsv` ou o importador gerando dois recursos de uma tabela.
- [ ] **Autoloads:** os dois (`db` e `server`) estão em `server/`, então o preset do cliente quebra enquanto não forem separados. O `db` chama `Registry.setup` com `Quest`, que não existe no cliente (lá, setup só com os itens, ou as quests vindas do servidor se houver log de quests). A parte dos itens (`getItem`, `getItemTag`, `listItems`) pode ir para `shared/`. O `server` é carregado em todas as cenas, inclusive as 3D: rever.
- [ ] **Presets de exportação:**
  - Cliente: *Resources → Exclude filter* `server/*, addons/gdMana/server/*` (só funciona se nenhuma cena do cliente carregar algo dali).
  - Servidor: *Export as dedicated server* (feature `dedicated_server`, `--headless` forçado), **Strip Visuals** no geral e **Remove** em `client/` e `addons/gdMana/client/`.
  - Cena inicial por feature tag (`application/run/main_scene.dedicated_server`) ou cena de boot com `OS.has_feature("dedicated_server")`.
  - Conferir exportando com *Export PCK/ZIP* em `.zip`.
- [ ] **Modo "tudo junto"** continua: um processo servidor + cliente (listen server), com o `UiChannel` local no lugar do `NetChannel`. Opcional: um terceiro preset "completo" para jogar com amigos.
- [ ] **Rede por módulos:** agrupar por quadro, isolar falhas por canal e aceitar versões diferentes (tabela de tipos nossa e `PROTOCOL_VERSION`). O plano inteiro está em [REDE.md](REDE.md). Primeiro passo: o `NetDialog` vira a fila e a via da conversa.
- [ ] Levar as RPCs para o nó de cada jogador, só se o `MultiplayerSpawner` pedir. Para isso o `PlayerServer` se divide: o nó e as RPCs em `shared/`, a lógica (quests, inventário, cópias) no servidor.
- [ ] Autenticação: hoje o jogador é o id do peer, e o idioma vem do cliente (`ScriptLang.findLang` limpa).
- [ ] Saída do mapa → `cancelTalk()` (a desconexão já faz); tempo limite para diálogo aberto (AFK).
- [ ] `MultiplayerSpawner`/`Synchronizer` e servidor headless. Limite: uma `SceneTree` por processo.
- [ ] *(Depois)* Cada conversa como `RefCounted` próprio em vez de `duplicate()` do Resource.
- Decisão em aberto: hoje o servidor manda o texto já traduzido (como no Evol, e o `formatText()` fica onde está). O nome dos itens vem do `.po` da Godot, que o servidor também carrega.

### Fase 9: desempenho (opcional, só quando o profiler pedir)

Na escala do TMW (até ~250 jogadores), um servidor Godot headless em GDScript cabe numa VPS de 1 GB (medido na 4.7.2: ~92 MB de processo vazio, ~2,3 KB por `Node3D` com script, ~1,4 KB por `Resource`, ~130 ns por chamada GDScript tipada). O que pesa é a CPU da lógica quente (IA, visibilidade, combate), não o diálogo.

**O núcleo de diálogo fica em GDScript:** ele passa o tempo esperando o jogador, e outra linguagem perderia o `await`, a recarga a quente e os erros com a linha do NPC (o Hercules faz o mesmo: motor em C, NPCs em script).

Antes de sair do GDScript, nesta ordem:

- [ ] **Medir:** profiler, monitores de `Performance` e um benchmark com N monstros e N jogadores.
- [ ] **Mapa do servidor como grade**, não física 3D: células andáveis num `PackedByteArray` e caminho pelo `AStarGrid2D`. NavMesh e colisão 3D só no cliente. É o maior ganho, e é como o Hercules faz.
- [ ] **Monstro não é nó no servidor:** um gerenciador por mapa com arrays (`PackedVector2Array` de posição, `PackedInt32Array` de hp e estado).
- [ ] **IA em 10 Hz** (os 100 ms do Hercules), distribuída entre frames, e servidor com `Engine.max_fps`/`physics_ticks_per_second` baixos.
- [ ] **Mapa sem jogador dorme:** monstros param.
- [ ] **Área de interesse:** grade de setores para mandar atualizações só a quem está perto.
- [ ] **Fachada fina em GDScript** para monstros e combate (`map.spawnMonster(...)`, `player.attack(...)`), para a implementação poder trocar sem mexer nos NPCs.

Se ainda assim o tick do mundo dominar o frame:

- [ ] **Simulação do mundo em GDExtension** (grade, pathfinding, monstros, combate, visibilidade) com **API grossa**: `world.tick(delta)` processa tudo e devolve eventos (`mob 12 morreu, matador = player 3`), e o GDScript reage. Uma chamada por monstro por frame anula o ganho. Opções: Rust (gdext: segurança de memória, mas sem 1.0), C++ (godot-cpp: oficial, mais fácil errar) ou C# (o mais fácil, mas GC e limitações na web).

### Fase 10: cliente oficial do TMW (protocolo tmwAthena)

Objetivo: o jogador conecta no servidor gdMana com o cliente oficial (Mana 0.8, ManaPlus ou ManaVerse) sem perceber a diferença. O cliente só conhece **o protocolo** e **os dados do cliente** (mapas, sprites, itens), que baixa do servidor de updates.

**Protocolo do tmwAthena, não o do Evol2:** os três clientes falam o tmwAthena. Referência: [`tools/protocol.py`](https://github.com/themanaworld/tmwa/blob/master/tools/protocol.py) do tmwa (ID, campos, tamanho de cada pacote) e o ManaPlus (`src/net/tmwa/`).

- [ ] **Rede só com Godot:** `TCPServer` + `StreamPeerTCP`, um processo escutando as portas de login, personagens e mapa. Pacotes little-endian: 2 bytes de ID e, nos variáveis, 2 bytes de tamanho.
- [ ] **Tabela de pacotes gerada** a partir do `protocol.py` (como o `gdManaTools` gera o enum dos itens).
- [ ] **Entrada no jogo:**
  - login: cliente `0x0064` → `0x0063` (URL de updates) + `0x0069` (servidores) ou `0x006a` (erro)
  - personagens: cliente `0x0065` → `0x006b` (lista) → cliente `0x0066` → `0x0071` (endereço do mapa)
  - mapa: cliente `0x0072` → `0x0073` → cliente `0x007d` (mapa carregado)
- [ ] **`TmwaChannel`**, mais um `DialogChannel` (sem mexer nos NPCs; sessão própria, ver [REDE.md](REDE.md)):

  | `DialogChannel` | Pacote |
  |---|---|
  | `showLines` | `0x00b4` (uma linha de texto) |
  | `showNext` | `0x00b5` |
  | `showClose` | `0x00b6` |
  | `showOptions` | `0x00b7` (opções separadas por `:`) |
  | `advance()` ← | `0x00b9` |
  | `choose(i)` ← | `0x00b8` (a partir de 1; `0xff` = desistiu → `cancelTalk()`) |
  | `talkNpc` ← | `0x0090` (clique no NPC) |

  O BBCode vira os códigos de cor do cliente (`##1`...`##0`), e o falante vai como uma linha `[Nome]`. Input de número e de texto existe no protocolo (conferir os IDs).
- [ ] **Dados do cliente:** a URL do `0x0063` é uma pasta HTTP com os arquivos. Os ids do `items.tsv` são os mesmos do `items.xml` do cliente, e os nomes dos mapas também. A colisão vem da camada de colisão dos `.tmx`, lida como grade (a mesma da Fase 9). Os dados do TMW são livres (GPL/CC-BY-SA): dá para reaproveitar com os créditos e com outro nome.
- [ ] **Segurança do login.** Com os clientes oficiais, a proteção da senha no caminho depende do protocolo; só um cliente Godot próprio com TLS resolve. A análise fica em `SEGURANCA.local.md`, **fora do git**. O servidor faz o resto direito:
  - **PBKDF2-HMAC-SHA256 no formato do evol-hercules do ML** (64 hex: 16 bytes de sal + 16 do PBKDF2, 100 mil iterações), sobre o `Crypto.hmac_digest`, sal de `generate_random_bytes(16)` e `constant_time_compare`. Já testado (RFC 7914 e OpenSSL, ~180 ms por login); o código está no `SEGURANCA.local.md`. Assim, contas do ML entram sem trocar a senha.
  - Toda conta nova nasce em PBKDF2, inclusive a criada pelo login (`nome_M`/`nome_F`). Contas importadas em outros formatos são conferidas no primeiro login e regravadas em PBKDF2.
  - Nunca registrar a senha no log, nem a errada. Limitar tentativas por IP e por conta.
  - Com um cliente próprio: `StreamPeerTLS`, `wss://` ou ENet com DTLS, numa porta separada da clássica.
- [ ] **O mundo é 2D em tiles**, como no cliente oficial. Os experimentos 2.5D ficam para um cliente Godot próprio, que pode falar o mesmo protocolo.

Ordem mínima: (1) login, personagem e mapa com conta fixa, jogador parado; (2) andar (`0x0085` → `0x0087`) e ver os outros; (3) chat (`0x008c` → `0x008d`); (4) NPC pelo `TmwaChannel`; (5) inventário, itens e warp (`0x0091`); (6) monstros e combate.

Para validar: rodar o tmwAthena com o serverdata do Legacy localmente, comparar o tráfego (Wireshark) e testar com o Mana 0.8 e o ManaVerse.

## Ordem sugerida

1. **Fase 4** (salvar e carregar).
2. **Fase 3** e ferramentas, conforme o incômodo aparecer ao portar NPCs.
3. **Fases 6, 7 e 8**, quando o sistema sair do console.
4. **Fase 10** depois da separação cliente/servidor da Fase 8 (o `TmwaChannel` pode ser testado antes, no console).
5. **Fase 9**, só se o profiler mostrar gargalo.
