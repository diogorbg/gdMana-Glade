# Repositórios antigos do TMW-BR

Análise dos três repositórios do TMW-BR clonados em `~/.local/src/` (só para leitura, como referência para o porte). Feita em 2026-11-27.

| Repositório | Período | Commits | O que é |
|---|---|---|---|
| `themanaworld-br/` | 2010-04 a 2013-09 | 2003 | O jogo do TMW-BR inteiro: os scripts do servidor (`eathena-data/`) e os dados do cliente (`tmwdata/`). Todo em português |
| `tmwa-server-data/` | até 2014-09 | 2610 (15 do TMW-BR) | Cópia do servidor oficial do TMW (TMWA) com a tradução para pt-BR dos NPCs de Tulimshar |
| `tmw-br-dev/` | 2011-03 a 2012-02 | 121 | O código C do servidor eAthena modificado pelo TMW-BR, plugins do GIMP e ferramentas de log |

O mais útil para o tmw-godot é o `themanaworld-br/eathena-data/npc/`: são os NPCs, quests e eventos originais do TMW-BR, já em português. O que aconteceu com o projeto depois (servidor atual, cópias, arte reaproveitada) está na seção 5.

---

## 1. `themanaworld-br`

Autores (por número de commits): diogorbg (952), rui.gravata (663), alasmirt (203), pedrogiroto4 (97), guilhermegg11 (41), danilom.junior (21), catchup.leonardo (20). Quase todo o trabalho é de 2010 e 2011, diminui em 2012 e para em 2013.

### 1.1 `eathena-data/`: o servidor

Segue a estrutura do eAthena do TMW da época.

| Pasta | Conteúdo |
|---|---|
| `npc/` | Os scripts: 332 `.conf` e 304 `.txt`, umas 52 mil linhas. Uma pasta por mapa e pastas de eventos (ver abaixo) |
| `db/` | `item_db.txt` (~1500 linhas), `mob_db.txt` (~140 monstros), `exp.txt`, `skill_db.txt`, `const.txt`, caixas de presente (`item_giftbox`, `item_bluebox`...) |
| `conf/` | Configuração do eAthena e o `magic.conf` (868 linhas): as magias, na linguagem de magias do TMW, com as classes do TMW-BR |
| `data/` | Os `.wlk` (por onde se pode andar em cada mapa) |
| `tools/` | `parserTMW-BR` (conversor em Java de `.tmx` para scripts), `Purger.java`, `showmagicspells.py`, `showvars.py`, `tmwcon` |
| `save/`, `login-server/`, `char-server/`, `map-server/` | Arquivos de execução do servidor |

**Mapas e pastas de NPCs.** O nome da pasta é o número do mapa mais um nome descritivo, por exemplo:

- `001_vilaPescadores`, `001-1_casas`, `001-2_grutaEscura`, `001-3_caverna`, `001b_ilhaBhramir`
- `002_fortaleza` e as salas `002-01` a `002-07`
- `005_Fortaleza` (Quartel General, Pensão Bhramir, Igreja)
- `007_PraiaPorto`, `008_IlhaFortaleza` (cavernas, minas de areia, arena, calabouço de Bhramir), `009_IlhaFortaleza` (Reino Lilit, casa da fada)
- `010_PoloNorte`, `011_submundo`, `012_floresta`, `013_florestaNegra` (caverna de Halloween, casa da Morgana)
- Os reinos `froz*`, `hali*`/`halicarnazo`, e `navio*`, `prisao`, `calabouco`, `coliseu001`, `aeros`
- `org0xx_*`: mapas trazidos do TMW oficial (pântano, cemitério, terras desconhecidas)

Cada pasta de mapa tem:

- `_import.txt`: a lista de arquivos do mapa. **É gerado** pelo TMW-Maker 2 a partir do `.tmx` (ver 1.3).
- `_mobs.txt`, `_warps.txt`, `_shops.txt`, `_scripts.txt`: monstros, portais, lojas e scripts simples (placas), **gerados** pelo conversor a partir dos objetos do `.tmx`.
- Um `.conf` por NPC, escrito à mão (`angela.conf`, `garca.conf`...).

**Funções compartilhadas** (`npc/functions/`): `npc_funcoes.conf` (cogumelo que teletransporta, armadilha...), `mob_funcoes`/`mob_contagem`/`mob_exterminio`/`mob_points` (quests de matar monstros), `banker`, `barber`, `inn`, `storager`, `slot_machine`, `tabelaxp`, `punicao_morte`, `getNomeReino`, `time`, `getConvertRealTime`, `clear_vars`/`limpar`.

- `functions/events/`: scripts chamados pelo servidor em eventos do jogador: `onLogin`, `onLogout`, `onDie`, `onRestart`, `onGainExp`, `onLvlUp`, `onMobKill`, `onPCKill`, `onPCKilled`. Esses eventos **não existem no eAthena**: foram criados no `tmw-br-dev` (ver 3.1).
- `functions/items/`: uso de itens (cristal e gema de teletransporte, gemas e ovos de buff, presente surpresa, fragmento do menir).
- `functions/livros/`: livros de história (Crônica dos Seis Mestres, Bhramir, Froz, Halicarnazo, Lilit, Grimórios, Crafting).

**Eventos sazonais:** `natal/2010`, `natal/2011`, `halloween/2010`, `halloween/2011` (Drácula, lobisomem, múmia, Morgana, Jack Miserável, cavaleiro amaldiçoado), `pascoa/2010`, `pascoa/2011` (coelho, Lilica, ovos escondidos) e `evento/2010-12` (alquimista, Kamaitachi). Cada um tem baú de prêmios, lojas, timer e NPCs de informação.

**Maiores NPCs** (em linhas): `010_PoloNorte/fortiun.conf` (6612: refinamento de equipamentos, uma opção por item, marcado como incompleto), `005-3_Estabelecimento/-kfahr.conf` (1491), `009-4_casaFada/ninfa_ivanize.conf` (674), `010-2_Estabelecimento/agostine.conf` (670), `010_PoloNorte/raquel.conf` (667), `pascoa/2011/coelho.conf` (664), `007_PraiaPorto/magico.conf` (492).

### 1.2 O mundo e as regras do TMW-BR

- **Reinos:** Bhramir (o início), Halicarnazo e Froz. O `getNomeReino` põe o jogador sem reino no **reino mais fraco** (as variáveis globais `$PoderHalicarnazo`/`$PoderFroz` somam o nível de quem entra) e muda o ponto de retorno (`savepoint`). A variável do jogador é `Reino` (0 = nenhum, 1 = Bhramir, 2 = Halicarnazo, 3 = Froz).
- **Classes** (`magic.conf`): Bruxaria, Cavaleiro, Druida, Mago, Ninja, Paladino e Necromante. O `skill_db.txt` ainda traz as escolas de magia do TMW (340 a 345), herdadas e nunca usadas; o 404 aparece ali como `Clerigo`, mas os scripts e o `skills.xml` o chamam de Paladino/Sacerdotisa.
- **História:** a Crônica dos Seis Mestres (Ninja Karu, Necromante Hadet, Druida Larne, Feiticeira Mari, Cavaleiro Victor, Sacerdotisa Sanctinia, o reino inimigo Hades).
- **Quests:** variáveis permanentes do jogador, quase todas com prefixo, uma por quest: `QUEST_*` (`QUEST_MASK1`, `QUEST_praia`, `QUEST_trasgo`, `QUEST_Classe`, `QUEST_juliana`...), `PASCOA2_*`, `NATAL2_*`, `HLW2011_*`, e os capítulos `NinfaIvanize_capitulo` e `Gismo_capitulo` (uma história que passa por vários NPCs: `gismo`, `oraculo`, `ninfa_ivanize`, `mob_fada_traidora`). Há também `ZONA_SEGURA`, `Katze` e tempos guardados à parte (`TICK_fragmentoMenir`, `QUEST_praiaTime`).

### 1.3 `tmwdata/`: o cliente

- `maps/`: 77 mapas `.tmx` (Tiled, tiles de 32×32). Cada mapa tem a propriedade `folder` (a pasta de NPCs do mapa) e objetos de warp, monstro e partícula. É daí que o **TMW-Maker 2** gerava os `_import.txt`, `_mobs.txt` e `_warps.txt`.
- `graphics/`: 41 MB: `sprites` (914 arquivos), `items` (569), `tiles` (176, com tilesets próprios: neve, cemitério, vila, árvores, trono, arena), `particles` (212), `minimaps` (52), `images` (36).
- `items.xml` (~1590 itens), `monsters.xml` (137), `npcs.xml` (300 aparências de NPC), `skills.xml`, `emotes.xml`, `hair.xml`, `effects.xml`, `status-effects.xml`.
- `music/`: só duas músicas (as outras eram baixadas do servidor de atualização), `sfx/`: sons de monstros e armas.
- Licença: GPL 2 (`COPYING`), como o TMW.

### 1.4 Estilo dos scripts

O eAthena da época, com `mes`, `next`, `menu` com rótulos, `goto` e `set`. Os comandos mais usados, em ordem: `mes`, `if`, `next`, `set`, `close`, `delitem`, `menu`, `goto`, `getitem`, `callfunc`, `getinventorylist`, `sc_start`, `callsub`, `killmonster`, `warp`.

Coisas que aparecem muito e que pedem atenção no porte:

- O gênero é tratado com `if (Sex == 0)` / `if (Sex == 1)`, repetindo o `menu` inteiro (ex.: `angela.conf`). No gdMana isso vira `g(fem, masc)` ou `lg()`.
- Itens pelo número (`delitem 3379, 1`) ou numa variável temporária (`set @fragmentoMenir, 3379`). No gdMana vira `Item.x`.
- `next` depois de quase toda fala: no gdMana a maioria deve ser descartada (pausar não é paginar).
- `mes "[Nome]"` numa linha e as falas entre aspas (`"\"texto\""`) nas seguintes: vira `dialog("Nome: texto")`. As falas sem aspas são narração: `narrator()`.
- NPCs incompletos, marcados com `// continuar` ou `NPC IMCOMPLETO`.

---

## 2. `tmwa-server-data`

É o `server-data` oficial do TMW (servidor TMWA), copiado em 2014-09-07 (último commit de wushin). Os submódulos `client-data` e `tools` estão vazios no clone. Tem 932 scripts de NPC em `world/map/npc/`, com a sintaxe do TMWA (campos separados por `|`).

O trabalho do TMW-BR são **15 commits de 2014-09-15 a 2014-09-17**: tradução das falas para pt-BR, direto nos scripts (no lugar do inglês, sem arquivo de tradução), nos mapas `001-1`, `001-2` (cassino), `001-3`, `002-1` a `002-4`, 31 arquivos. Cada arquivo traduzido ganhou um comentário com o crédito: Ernando Quirino (16), Italo Luna (5), os dois juntos (1) e Diogo_RBG (1).

Uso para o tmw-godot: as traduções servem de base para o `.po` se algum NPC de Tulimshar for portado. Para ver só o que mudou: `git diff 15ca5f58 HEAD` dentro do repositório.

---

## 3. `tmw-br-dev`

Todos os 121 commits são do diogorbg.

### 3.1 `eathena/`: o servidor modificado

Cópia do eAthena do TMW (2011-03-14, "Fork do eAthena"), com o código próprio em `src/map/tmwbr.c`, `src/login/tmwbr.c` e `src/char/tmwbr.c` (~550 linhas). As mudanças:

- **Eventos de script** (dez/2011): o servidor chama `OnLoginEvent`, `OnLogoutEvent`, `OnDieEvent`, `OnRestartEvent`, `OnGainExpEvent` (só ao matar monstros), `OnLvlUpEvent`, `OnMobKillEvent`, `OnPCKillEvent`, `OnPCKilledEvent`. São os scripts de `functions/events/` do `themanaworld-br`.
- **Comandos de script novos:** `switch` (pula para um rótulo pelo valor), `getx`/`gety` (posição do jogador), `addtimer2` (só cria o timer se ele ainda não existe), `areawarpdest` (`areawarp` que só leva quem tem um certo `PC_DEST`), `getmap` (marcado como não terminado) e o item pelo nome entre colchetes: `getitem [biscoitoGengibre], 1;`, conferido quando o servidor inicia.
- **Magias:** `toint()`, `getvar`/`setvar` (ler e mudar variáveis de script dentro de uma magia), `map_flag` e a flag de mapa `magic` (mapas onde não se usa magia), o estado `SC_BR_HIDE` (esconder).
- **Lojas que cobram em item** ("mercadoria de troca", biscoitos) no lugar de dinheiro.
- **Detecção de AFK**, item equipável que não cai mais de monstro (só por troca), poção que deixa passar por mapas perigosos, correção do personagem que ficava parado depois de morrer.
- **Segurança:** senha forte obrigatória ao trocar, espera de 5 s entre tentativas de login por IP, bloqueio por IP.
- **Logs** (em `,`, um arquivo por mês): trocas entre jogadores, banco, depósito, mapa, login/logout com IP e criação/remoção de personagem (com cópia do personagem removido). Mensagens do servidor traduzidas e fuso horário local.
- Compilação no Cygwin e no FreeBSD.

### 3.2 Outras pastas

- `gimp-plugins/`: `gen-sprite-base` (em C: gera as animações em várias direções a partir de um sprite base), e em Python `tmwbr-alinhar-camadas`, `tmwbr-recortar-sprite`, `tmwbr-renomear-camadas` e `dr-gerar-coordenadas` (acha retângulos nas camadas e gera um vetor `x, y, w, h` em C).
- `parseLogs/`: programa em Java que lê os logs do servidor (`TradeDecoder`, `MapDecoder`, `CountUsers`), com logs de exemplo.
- `exemplos/`: exemplos de SQLite em C (`adminSqlite`, com histórico de cargos; `agendaSqlite`).

---

## 4. O que isso muda no tmw-godot

**Material para portar.** Os NPCs do `themanaworld-br` são o candidato natural: já estão em português, são do próprio TMW-BR e usam quase só comandos que o gdMana já tem (`mes`, `menu`, `next`, item, quest, `heal`/`percentheal`, `rand`). Os que dependem de `warp`, `sc_start`, monstros, timers de NPC e `fakenpcname` ficam com os comandos comentados, como manda a convenção.

**Equivalências:**

| TMW-BR | tmw-godot |
|---|---|
| Pasta `npc/<mapa>/` + `_import.txt` | Cena do mapa (`Map`) com um `ScriptNode` por NPC |
| `_warps.txt`/`_mobs.txt` gerados do `.tmx` pelo TMW-Maker | Ainda não existe (seria a cena do mapa no editor) |
| Variáveis `QUEST_*`, `NATAL2_*`, `*_capitulo` | Enum `Quest` (`server-data/db/enums.gd`) |
| Tempos à parte (`TICK_*`, `QUEST_praiaTime`) | `getQuestTime`/`setQuestTime` |
| `db/item_db.txt` + `tmwdata/items.xml` | `server-data/db/items.tsv` |
| `functions/items/*.conf` | `server-data/npcs/items/` (`ITEM_*`, ligados aos itens no `useScripts` do `server-data/db/gameDb.gd`) |
| `if (Sex == 0) ... if (Sex == 1)` | `g(fem, masc)` / `lg()` |
| `getitem [biscoitoGengibre], 1` (tmw-br-dev) | `addItem(Item.biscoitoGengibre)`: a mesma ideia, conferida pelo compilador |
| `switch` (tmw-br-dev) | `match` com o índice do `select`/`menu` |
| Variáveis `@x` | `player.temp` |
| Eventos `OnLoginEvent`, `OnDieEvent`... | Não existem ainda: seriam sinais do `PlayerServer` |
| Variáveis globais `$x` (`$PoderFroz`) | Não existem ainda: estado do `original` do NPC ou do servidor |

**Decisões em aberto:**

1. **Idioma do texto original.** A convenção do projeto é escrever as falas em inglês no `l()` e pôr o pt-BR no `.po`. Os scripts do TMW-BR já estão em português. Ou se traduz para o inglês ao portar (o pt-BR original vai para o `.po` e para o comentário), ou se abre exceção para o pt-BR como texto original desses NPCs.
2. **Gráficos e mapas.** Os tilesets, sprites e os 77 `.tmx` são GPL 2 e 2D (tiles de 32×32). Servem de referência para os mapas 2.5D, mas não entram direto.
3. **Por onde começar.** Um mapa pequeno e completo, como `001-2_grutaEscura` ou `001b_ilhaBhramir`, testa o porte de um mapa inteiro. A história da Ninfa Ivanize e do Gismo (vários NPCs e capítulos) testa quests que passam por vários NPCs. Evite o `fortiun.conf` (incompleto e longo) e os NPCs marcados com `// continuar`.

---

## 5. O que veio depois

Pesquisa feita na internet em 2026-11-27. Não há nenhum jogo novo que tenha saído do TMW-BR e seguido sozinho. Sobraram um servidor com o mesmo nome, cópias de arquivo no GitHub e arte reaproveitada em outros jogos.

### 5.1 O TMW-BR de hoje: [tmw-br.scall.org](https://tmw-br.scall.org/)

- Administrado pelo **Scall**, segundo a [lista de servidores da wiki oficial](https://wiki.themanaworld.org/index.php/Servers) (editada em 2026-08), onde aparece entre os servidores alternativos: "servidor com conteúdo novo, NPCs falam português brasileiro". Português recomendado, sem restrição de idioma.
- Servidor tmwAthena, cliente ManaVerse (na lista de servidores: "The Mana World (Brazil)"). O FAQ diz que outros clientes não são suportados. Portas 6901, 6122 e 5122.
- Parece ativo: a [página de desenvolvedores](https://tmw-br.scall.org/developers.html) oferece os dados do jogo (`tmwa-server-data.tlz`) com data de **24/07/2025**, além de um tutorial de pixel art.
- Contato: IRC `#tmw-br` em `irc.oftc.net` e o e-mail de suporte do próprio site. O site não lista nomes de desenvolvedores nem histórico.
- **Origem não confirmada.** O nome do arquivo de dados (`tmwa-server-data`) sugere que ele parte do servidor oficial do TMW, como a tradução de 2014 (seção 2), e não do `themanaworld-br`. Para confirmar, basta baixar o arquivo e comparar.
- Segundo o resumo de uma busca (o fórum oficial bloqueia leitura automática), um post de notícias de 2019 dizia que o TMW-BR "não tem ligação com o TMW, mas ainda está no ar, congelado".

### 5.2 Cópias no GitHub

Todas são cópias do Google Code, sem trabalho novo:

| Repositório | Criado | Conteúdo |
|---|---|---|
| [TMW-forks/themanaworld-br](https://github.com/TMW-forks/themanaworld-br) | 2015-06 | O mesmo `themanaworld-br`, até o último commit (rui.gravata, 2013-09-05) |
| [guilhermegg11/themanaworld-br](https://github.com/guilhermegg11/themanaworld-br) | 2015-03 | Idem, do guilhermegg11 (autor do projeto) |
| [TMW-forks/tmw-maker](https://github.com/TMW-forks/tmw-maker) | 2015-10 | O editor TMW-Maker, ~200 commits do rui.gravata (até 2013-05), em Java |
| [TMW-forks/tmw-alchemist](https://github.com/TMW-forks/tmw-alchemist) | 2015-10 | 26 commits do rui.gravata, parado em 2010-06, com `eathena-data/` e `tmwdata/`: parece um teste ou projeto paralelo |

Nenhum deles tem forks próprios, e os três repositórios do diogorbg também não. A organização `TMW-forks` guarda projetos antigos da comunidade (Land of Fire, The Alternate World, German TMW, Invertika...). O repositório `smithdanielle97/tmwbrr`, que aparece na busca por "tmwbr", é spam.

### 5.3 Arte do TMW-BR em outros jogos

O `license.md` do [cliente oficial do TMW](https://github.com/themanaworld/tmwa-client-data) credita **23 arquivos** ao "TMW-BR Team" (sozinho ou com outros autores), todos GPL 2 (o pato sombrio é CC BY-SA 3.0):

- Equipamentos: boné AFK (`afkcap`), chapéu de presente (`presenthat`), auréola (`aureole`), armadura do cavaleiro vermelho (`redknight`), escudos (`dragon`, `leather`, `steel`, `steel-dyable`), adaga `setzer`, espada `sandcutter`.
- Itens: escamas de dragão (`dragonscales`, com Lunovox), bala de caramelo, biscoito de chocolate (com jesusalva), `sex-candy`, mapa do tesouro (com Diego).
- Monstro: pato sombrio (`darkduck`).
- Tiles: `graphics/tilesets/br/christmastree.png`, `graphics/tilesets/br/snow_x3.png` e `graphics/tiles/ml/cabana_in_fada.png` (parece a casa da fada, `009-4_casaFada`).

O **jesusalva**, brasileiro e criador do **Moubootaur Legends**, aparece junto com o TMW-BR em alguns desses créditos. Ele também comentou no fórum que o TMW-BR "ainda usa essas imagens das ervas". Houve troca de arte, mas o Moubootaur Legends não é derivado do TMW-BR. Não deu para conferir os créditos do próprio Moubootaur Legends (ficam espalhados por pasta e a busca do GitLab pede login).

### 5.4 Pistas não confirmadas

- **The Mana World Chãos:** servidor brasileiro que misturaria arquivos do TMW oficial e do TMW-BR, segundo o resumo de uma busca sobre uma página antiga do [Google Sites do TMW-BR](https://sites.google.com/site/tmwbrasil/). Não achei mais nada, e as páginas do Google Sites pedem login.
- **`server.themanaworld.com.br`:** endereço antigo citado na página [The Mana World Ajuda](https://sites.google.com/site/themanaworldall/).
- Perfis antigos: [@tmw_brasil no X](https://x.com/tmw_brasil) e a [página no Facebook](https://www.facebook.com/TheManaWorldBrasil/), não abertos.
