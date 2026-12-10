# Mana GlaDe (`addons/manaGlade/`)

O código fica em `addons/manaGlade/` e os dados em `client-data/`.

- **Onde estão os dados:** `TmwData.path('items.xml')` dá o caminho de um arquivo, a partir do `TmwData.root`, que começa com a configuração `managlade/data/root` do `project.godot`. Nenhum script da biblioteca cita a pasta dos dados direto.
- **Dados de fora do projeto:** o `root` pode ser qualquer pasta do disco (`user://...`, caminho absoluto), com os arquivos como no TMW, sem importar (o `tmwdata` original abre direto). Troque-o antes de carregar qualquer coisa: o que já foi lido fica guardado.
- **Só dados:** toda imagem vem do `TmwData.texture(caminho)`, que usa o `load()` em `res://` e, fora, só lê como imagem. As cenas montadas (`.scn`) só valem em `res://` (`TmwData.hasScene`), porque podem trazer código: fora, o mapa é montado na hora (~30 ms a mais no 007). Não use `load()` num caminho dos dados.
- O `bakeTmx.gd` salva as paredes do servidor na pasta da configuração `managlade/bake/grids`.

Mapas do TMW-BR (`tmwdata` de 2013): `maps/007.tmx` (Praia do Porto), `maps/007-4.tmx` (Vila dos Pescadores) e os tilesets em `graphics/tiles/`, na mesma estrutura do original (o `.tmx` abre no Tiled). Onde cada regra está no ManaVerse: `docs/ref-manaverse.md`.

## `TmxMap` (`tmxMap.gd`)

- Lê o `.tmx` em tempo de execução e cria uma `TileMapLayer` por camada (tiles altos alinhados como no Tiled, animações do ManaVerse).
- Como no ManaVerse, a camada `collision*` vira física (tile 1 = parede) e a `fringe*` tem Y-sort: os seres entram nela com `map.addBeing(no)`. A fringe tem `y_sort_origin` = -meio tile: o ser fica na frente dos tiles da fileira do tile em que ele está e atrás dos da de baixo (ver "Ordem na fringe", abaixo).
- Os objetos (warps) ficam só como dados em `objects` (quem leva é o servidor, pelos `WarpNode`).
- `findPath(de, para)` dá os tiles do caminho desviando das paredes (o `AStarGrid2D` da Godot, 8 direções, só corta na diagonal com os dois vizinhos livres, como o `can_move` do tmwa; parede ou lugar sem acesso = até o tile mais perto). Quem calcula é o `MapGrid` do gdMana (`grid()`, montado da camada de colisão na primeira vez de cada mapa), o mesmo que o servidor usa: as paredes e o caminho saem iguais nos dois lados.
- O `loadTmx` troca o mapa carregado, e os seres da fringe saem junto: tire antes os que ficam (o jogador).
- **Cena assada:** o `bakeTmx.gd` (`godot --headless --path . --script res://addons/manaGlade/bakeTmx.gd -- 007 007-4`; sem argumentos, todos) monta a cena de cada mapa (`maps/<id>.scn`, binária porque as células são dados binários; o `TmxMap` com as camadas e o TileSet, os dados do mapa em `@export_storage`), e o `loadScene(path)` a carrega no lugar do `loadTmx`. Salva também as paredes para o servidor (`server-data/maps/<id>_grid.res`, o `MapGrid`; `docs/gdmana.md`, "Paredes"), mantendo o uid do arquivo que já existia. Rode de novo quando o `.tmx` mudar.
- A cena fica guardada em `_scenes`, e é isso que segura as texturas dela na memória (a Godot só mantém um recurso enquanto há referência), para voltar a um mapa não ler do disco de novo (~400 ms no 007). Não guarde as texturas à parte.
- O `bakeTmx.gd` salva as cenas comprimidas (`ResourceSaver.FLAG_COMPRESS`, como o editor): sem isso, o `007.scn` vai de ~100 KB para ~660 KB.

### Ordem na fringe (decisão)

- **No ManaVerse**, o ser anda de tile em tile, sem colisor: parado, ele fica sempre no centro de um tile, com o pé na borda de baixo. A regra (`MapLayer::drawFringe`) é pelo pé: o ser fica na frente dos tiles da fileira em que o pé entrou, e 1 pixel basta. Andando para baixo, a troca é no começo do passo (o `mY` já é o tile de destino). Isso só funciona porque o pé nunca entra na fileira de uma parede (o tronco da palmeira, a árvore, a banca): o mapa foi feito para essa regra.
- **Aqui**, o movimento é livre, e o colisor do jogador é um círculo de raio 8 na origem (o centro do tile), meio tile acima do pé. Chegando por cima numa parede, o círculo para a 8 px dela, e o pé desenhado entra 8 px na fileira da parede. Com a regra do pé (`y_sort_origin` = -31), o jogador ficava na frente da palmeira inteira; por isso ela foi descartada.
- **A regra daqui** (`y_sort_origin` = -16) é pela origem: o ser fica na frente dos tiles da fileira do tile em que ele está (o `cellAt`). O colisor nunca deixa a origem entrar no tile de uma parede, então ninguém fica na frente da palmeira vindo de cima. O preço: andando para baixo, a troca com a fileira seguinte é no meio do passo, e não no começo (por meio passo, o pé fica atrás de um tile da fileira em que já entrou).
- **Para ter a regra do ManaVerse**, o pé não pode entrar na fileira de uma parede: andar de tile em tile (ou terminar o passo no centro do tile ao soltar o direcional) e um colisor que pare como lá.
- **Decisão:** o movimento fica livre, com a regra daqui; o passo de tile em tile é só segurando o Alt (ver "Jogador", "Na grade").

## `TmxMap3D` (`tmxMap3d.gd`)

- O mapa (um `TmxMap` carregado) em 3D, para uma câmera a 45 graus: as camadas antes da fringe deitadas no chão (transparentes, na ordem das camadas pelo `render_priority`, cada uma `ENTRE_CAMADAS` acima), a fringe de pé com *alpha scissor* (a profundidade faz o papel do Y-sort), e as de depois (Top, Top2) de pé, sem teste de profundidade, sempre por cima. A colisão e as camadas invisíveis no Tiled não entram.
- Uma `MeshInstance3D` por camada, com uma superfície por fonte do TileSet. Os tiles animados usam um shader (criado no código) que anda o UV de quadro em quadro. Os espelhamentos do Tiled vão no UV (a Godot transpõe e depois espelha).
- Unidades: 1 = um tile de largura; o pixel (x, y) do mapa fica em `(x, 0, y) / tileSize.x` (`toLocal3d`/`toMap`).
- De pé, o tile é esticado no Y por √2 (`ESTICA`): visto a 45 graus, ele volta a ter um pixel da tela por pixel (vezes o zoom). `esticarChao` estica o nó no Z por √2 (a escala dele: o que fica de pé não muda), e o mapa fica igual ao 2D; sem ele, o chão fica com 70% da altura, e os tiles de pé de linhas vizinhas podem se cobrir.
- **Cena assada:** o `bakeTmx.gd` salva também `maps/<id>_3d.scn` (`scenePathOf`), e o `TmxMap3D.forMap(mapa)` a carrega (guardada em `_scenes`), ou monta na hora (`build`) se ela não existe.

## `TmwSprite` (`tmwSprite.gd`)

- Desenha um sprite pelo XML original do TMW (`graphics/sprites/`). A origem é a posição do ser (o centro do tile, o `cellCenter`, onde ele anda e colide), e o pé (a base do quadro) fica `TmwSprite.FOOT_Y` (16 px, meio tile) abaixo dela, na borda de baixo do tile, como no ManaVerse (lá, a posição do ser em pixels já é essa borda). O que acompanha o pé usa a mesma constante: a marca de seleção e o nome (`TmwBeing.foot()`), a flecha, o número de dano e o espelho 3D.
- Cada XML é lido uma vez por variante e guardado em `TmwSprite._parsed`, compartilhado pelos sprites iguais: não mude o `_actions` nem o `_dyeSlots`.
- O `<include>` dos XML é relativo à `graphics/sprites/`, como no ManaVerse (a calça comprida inclui o `player_male_base.xml`).
- **Pastas** de `graphics/sprites/`: na raiz, só o corpo (`player_*_base`); `equipment/<posição>/` (`chest`, `feet`, `hands`, `head`, `leg`, `shield`, `weapon`), `hairstyles/`, `monsters/`, `npcs/` e `acessorios/` (os enfeites dos monstros). Os nomes mantêm o prefixo do TMW (`equipment/chest/chest-robe-male.xml`).
- Os caminhos são exatos, como no ManaVerse: o `src` do imageset é relativo à raiz dos dados (`graphics/sprites/monsters/monster-slime.png`) e o `<sprite>` do `items.xml`/`monsters.xml`/`npcs.xml` e o `<include>` à `graphics/sprites/`. Ao mover um sprite, corrija o `src` dele, os `<include>` que o citam e as linhas desses três XML. As entradas do `items.xml`/`monsters.xml` de sprites que ainda não estão no projeto continuam com o caminho do original (muitas na raiz).
- **Tinta** pelo `dye.gdshader` (os canais R, G, Y, B, M, C e W do ManaVerse; `dye` = o texto depois do `|` no `hair.xml`/`monsters.xml`, ex.: `"#8c4b41,da9041,ffffff"`, com as paletas indo, na ordem, para os canais que o `src` do imageset pede, como `monster-flower.png|R`). Para usar a tinta fora de um `TmwSprite` (ex.: um ícone num controle), `TmwSprite.dyeImage(imagem, "G:#22ff22")` pinta uma cópia da imagem com a mesma regra do shader.
- O quadro atual: `frameTexture()`, `frameRegion()` (a região dele na textura) e `frameRect()` (onde ele fica, em volta da origem). É o que o `_draw` usa, e o que o `testes/espelho3d.gd` copia para um `Sprite3D`. A tinta em 3D é o `dye3d.gdshader` (a mesma regra, lendo a textura crua e passando só a cor final para o linear).
- `play(acao, direcao, restart, length)` estica ou aperta a animação para durar `length` segundos (`speedScale`; `duration()`, `durationOf(acao)`, `delaysOf(acao)` e `frameCountOf(acao)` dão o tempo e os quadros do XML). `syncTo` sincroniza o quadro com outro sprite. `showFrame(acao, direcao, indice)` mostra um quadro e para nele, para quem anima quadro a quadro (o golpe do jogador); o `play` com outra ação volta a animar.

## Seres

- **`TmwBeing`** (`tmwBeing.gd`, `@abstract`): a base do `TmwNpc`, do `TmwMob` e do `TmwFloorItem`, com o `displayName`, o `highlighted`, o `selected` (nome à mostra e uma elipse embaixo do pé, na cor `markColor`) e a área do mouse (Area2D na camada de física 32 + `physics_object_picking`), que só diz se o mouse está em cima (`hovered`): quem decide o clique é a cena. `say(texto)` mostra uma fala sobre a cabeça (o `npcTalk`), pelo tempo do ManaVerse (`docs/ref-manaverse.md`). A subclasse cria os sprites no `_ready` e chama `_setupBeing(rect)`.
- **`TmwMob`** (`tmwMob.gd`): o visual de um monstro pela classe do mob_db (`monster`, ex.: 1002) no `monsters.xml` (com o `offset`; `mobId` é o id dele no servidor), que anda pelo caminho que recebe em `walk(pontos)` (sinal `arrived`; `stopAtNextTile()` termina o passo e para, `destination()` é o fim do caminho, `corpse()` dá o corpo morto e `corpseTime(msPorTile)` o tempo dele na tela). `attack(ponto, intervalo)` mostra o golpe (a ação `attack` no tempo do XML, como o ManaVerse, apertada só se não cabe no `intervalo`, o `adelay`; sem ela, a `stand`), e andar o interrompe. O quadro do impacto do monstro ainda não acerta com o servidor, como o do jogador. Não decide para onde ir.
- **`TmwNpc`** (`tmwNpc.gd`, um `TmwBeing`): o visual de um NPC pela aparência do `npcs.xml` (com `variant`). Não conhece o servidor.
- **`TmwMissile`** (`tmwMissile.gd`): o projétil do golpe (o `Being::fireMissile` do ManaVerse). `TmwMissile.fire(atirador, alvo, efeito, z, speed, dieDistance, lifetime)` (os `missile-*` do `TmwItems.Info`) cria a flecha no mesmo pai do atirador (a fringe, com a ordem por Y; ela é desenhada `z` pixels acima do pé dos seres) e devolve o nó (null se o efeito não serve); o sinal `finished` avisa quando ela acaba. Anda em passos de 10 ms: a cada um, `speed` pixels rumo ao alvo (que pode andar; se ele some, vai até o último ponto), e some a `dieDistance` dele ou no fim do `lifetime` (em passos). Do XML do efeito (`graphics/particles/`), só a partícula `<rotation>`: o quadro do imageset sai da direção do voo (o primeiro para baixo, girando para a direita). No projeto, só a `arrow.particle.xml` (as flechas e os arcos); os monstros com `missile-particle` no `monsters.xml` ainda não atiram.
- **`TmwFloorItem`** (`tmwFloorItem.gd`, um `TmwBeing`): um item no chão (o `FloorItem` do ManaVerse), com o ícone do `TmwItems` (sem ícone, um quadrado amarelo) e o nome com a quantidade. `place(mapa, tile, sub)` põe no tile com o deslocamento do servidor (o `subx`/`suby` - 8, como o ManaVerse com o tmwAthena) e guarda o `cell`. O ícone fica onde o ManaVerse o desenha (o canto de cima no canto do tile + o deslocamento). A origem fica no alto do tile (o ícone, `ICON_Y` abaixo): na ordem por Y, o item fica atrás dos seres do mesmo tile e na frente dos tiles da fileira de cima. Lá, com o `sub` 3 ou 6, o item fica atrás dos seres e dos tiles da fileira de cima, onde eles se encostam (até 5 px): o `ICON_Y` 31 (o `mYDiff`) acertaria isso só com a ordem pelo pé ("Ordem na fringe"). O `foot()` dele é a base do ícone (o nome fica ali, e o espelho 3D o põe de pé ali). Quem cria e tira é o `TmwWorld`, pelos avisos do servidor (`docs/gdmana.md`, "Itens no chão"); o `floorId` é o id do item lá.

## O mundo na tela (`TmwWorld`, `tmwWorld.gd`)

Um nó da cena do cliente que mostra o que o servidor mandou: liga o `WorldView` e a `PlayerSession` (`docs/gdmana.md`, "O que o cliente vê" e "A sessão do jogador") aos seres do `map` e ao `player`. Não decide nada: o que o clique faz é do `TmwControl`, e a troca de mapa, do `TmwClient`.

- **Uso:** `setup(session, view)` uma vez, antes do `session.enter(...)`. Na troca de mapa, `clear()`, depois o `map.loadTmx`/`loadScene`, e `build()`, que cria os seres do mapa em que o jogador está. O `mapId` é o do mapa que está na tela. No fade da troca, o `WorldView` já é o do mapa novo, e os avisos dele são ignorados até o `build()`, que o lê inteiro.
- **Seres:** `npcs`, `mobs` e `floorItems`, pelo id do servidor. Os de sprite que o cliente não conhece ficam de fora.
- **Consultas:** `isPresent(ser)` (visível e vivo), `beingUnderMouse()`, `floorItemAt(tile)`, `cellOf(ser)`, e as da mira: `hasHitPlayer(mob, ms)` (o servidor não conta quem o monstro persegue), `isAggressive(mob)` e `isServant(mob)` (o servo de um jogador; `docs/combate.md`, "Servos"); as duas últimas, só o servidor do gdMana diz.
- **Golpes:** o do jogador mostra a animação (`TmwPlayer.attack`), e o número pula do monstro quando o golpe acerta (com o arco, quando a flecha chega). O dos outros jogadores, só o número. O golpe no jogador mostra a animação do monstro e o número em cima do jogador, e o do servo em outro monstro (`mobHitMob`), a animação do servo e o número em cima do alvo.
- **Morte do monstro:** ele sai do jogo na hora (o sinal `beingGone`; o `isPresent` já é falso), mas só cai quando o dano que o matou aparece: com a flecha do jogador voando, quando ela chega (no máximo `DEATH_WAIT`, 2 s). Cair é tirar o nó e pôr o `TmwMob.corpse()` no chão pelo `corpseTime`, como o ManaVerse. O `mobSpawned` do mesmo id cria outro nó.
- **`beingGone(ser)`** sai também quando um item deixa o chão: quem o tinha como alvo o esquece.
- **O jogador:** o gênero e o equipamento, a morte e a volta, e os avisos de cima da cabeça dele: o nível novo, o item pego e o item que é de outro sobem, um de cada vez (uma fila com 0,3 s entre eles e até 20 esperando, como a do ManaVerse); o `message` do servidor fica parado, em branco (o novo substitui o anterior; no ManaVerse, iria para o chat).

## O controle (`TmwControl`, `tmwControl.gd`)

O nó que transforma o mouse, o teclado e o controle em pedidos à `PlayerSession`, perguntando ao `TmwWorld` quem está onde. `setup(session)` uma vez, antes do `session.enter(...)`. Na cena, fica antes da interface, que assim recebe a entrada primeiro.

As ações que o projeto precisa ter (a seção `[input]` do `project.godot` daqui): `move_*` (setas, WASD, direcional e analógico), `move_grid` (Alt; abaixo, "Na grade"), `interact` (Enter, Espaço, A), `attack` (Ctrl, X) e `pickup` (Z, A). A `ui_accept` está sobrescrita com o A do controle, porque a padrão da 4.7.2 não tem botão de controle. O ManaVerse só anda pelas setas; o WASD é nosso.

### Comandos

- **Andar:** o clique leva até o tile pelo `map.findPath`. Segurando, o destino segue o mouse, também quando a câmera anda.
- **As ações `move_*`** cancelam tudo na hora (`cancel()`): o caminho, o alvo, o ataque (mesmo sem sair do alcance), os botões segurados e o automático.
- **Segurar e prender:** segurar o botão ou a tecla repete o comando (a mira passa ao próximo monstro, a `pickup` pega o que vai ficando perto). O **Shift** "prende" o comando, ligando o **automático** (`auto`: `Auto.ATTACK`/`TAKE`): sem alvo, o jogador vai sozinho ao próximo monstro (pela `_priority`, o mais perto dele) ou item (o mais perto dele) a até `AUTO_RADIUS` (9) tiles do ponto do clique (fixo, para ele não ir vagando pelo mapa), e desliga quando não há mais nenhum. Desliga também com um clique sem Shift, o Esc, as `move_*`, a morte e o warp.
- **Os pulados** (`_skipped`): o que não deu para alcançar e o item já pedido (que o servidor pode não dar) ficam de fora do comando repetido e do automático, até o próximo comando.
- **Conversar:** o clique num NPC vai até ele e conversa a até `TALK_RANGE` (2) tiles, contados no quadrado em volta (`MapGrid.distance`, como o eAthena). Perto, conversa na hora; arrastar mais de `DRAG` pixels vira o clique segurado no chão. Sem mouse, a `interact` fala com o NPC destacado (`highlighted`): o mais perto da frente do jogador, no mesmo alcance.
- **NPC fora de alcance** (atrás de um balcão, ou noutra parte do mapa): parado no fim do caminho, se o tile já é o mais perto a que se chega (o fim de um `findPath` novo dali), o jogador fala dali, a até `TALK_AREA` (15) tiles (o `npc_checknear` do eAthena; `_canTalkFrom`). No 007, o Operário (162, 65) e a Espada (180, 44) ficam na parte leste, que daqui só se alcança pelas cavernas: do mais perto (154, 69), o Operário está a 8 tiles e conversa; a Espada, a 26, não (sinal `unreachable`).
- **Atacar:** o botão direito faz de um monstro com o corpo (`TmwBeing.bodyCenter()`) até `AIM_RADIUS` (2) tiles do mouse o alvo, marcado em vermelho; sem monstro no círculo, nada muda. A preferência (`_priority`, a menor ganha): o já marcado, quem golpeou o jogador há até `RECENT_HIT` (5 s), o agressivo e os outros; no mesmo nível, o mais perto do mouse. Os servos ficam de fora. O jogador vai até o alvo e o segue, e no alcance da arma (o `ATTACK_RANGE`) pede o ataque ao servidor, uma vez só. Trocar de alvo, ou ir falar ou pegar, para o ataque.
- **A ação `attack`** (o `keyTargetAttack` do ManaVerse) faz o mesmo em volta do jogador, até `AUTO_RADIUS`. Segurada andando pelas `move_*`, só ataca quando ele para.
- **Shift + direito** liga o ataque automático: o monstro do mouse, depois os seguintes em volta do clique.
- **Pegar:** o clique num item vai até ele e o pede (as regras: `docs/gdmana.md`, "Itens no chão"). **Shift + clique** pega todos em volta do clique. A ação `pickup` pega o item do tile do jogador ou, sem ele, um em volta (o `pickUpItems` do ManaVerse). O A do controle está também na `interact`, que vem antes: perto de um NPC, ele fala.
- **Selecionar:** Shift + clique esquerdo (fora de um item) só marca o ser (`selected`); no vazio, tira a marca.
- **O círculo da mira** só aparece, enquanto segura, com *Depurar > Formas de Colisão Visíveis* (no terminal, `--debug-collisions`).

### Para quem usa

- **Pelo código:** `walkTo(tile)`, `goTo(ser, Action.TALK/ATTACK/TAKE)`, `aimAt(centro, raio)`, `startAuto(modo, centro)`, `stopAuto()`, `select(ser)` e `cancel()`. O `clear()` é da troca de mapa.
- **`isFree()`** diz se ele pode receber um comando: num mapa, vivo, sem conversa (nem a `dialogBox` aberta) e sem trocar de mapa (`changingMap`). Só então ele avisa o servidor a cada tile (`moveTo`).
- **Sinais:** `selectionChanged` (o `selected` ou o `auto`) e `unreachable(ser)`.
- O clique é consumido no `_unhandled_input` (o picking de física não o recebe), e quem está embaixo do mouse vem do `world.beingUnderMouse()`.

## O cliente (`TmwClient`, `tmwClient.tscn`)

A cena que junta tudo: `Map`, `Player`, `World`, `Control`, `Interface` (as barras, o inventário, os atributos, a loja, a conversa, a página, o aviso de morte e o botão de tela cheia) e `Fade`. Ponha-a na cena e chame `enter(session)`, uma vez. Ela só conhece a `PlayerSession`: o exemplo com o servidor junto é a `testePraiaPorto`, e o com uma sessão de mentira, a `testeSemServidor` (`docs/cenas-de-teste.md`).

- **O projeto** precisa do `addons/manaGlade`, do `shared/` e do `client/` do gdMana, das ações de entrada (acima), da pasta dos dados (`managlade/data/root`) e, para o português, do `locale/pt_BR.po`.
- **Mapa:** no `view.mapEntered` (o primeiro mapa também), carrega o `maps/<id do mapa>.tmx` dos dados, ou a cena montada dele, se existe (`useScenes`), entre o `clear()` e o `build()` do `TmwWorld`, e avisa pelo `mapLoaded`. O `loadTime` é quanto isso levou.
- **Troca de mapa:** com a tela escura, pelo `TmwFade`. Enquanto escurece (`control.changingMap`), o jogador continua andando no mapa antigo, mas não avisa o servidor nem clica. Logo depois da troca, ele já anda no novo, enquanto a tela clareia. Se vier outro warp enquanto escurece, a troca vai para o destino mais novo (e recarrega mesmo se ele voltou ao mapa da tela, porque os avisos dele no meio se perderam). O warp dentro do mesmo mapa não tem fade.
- **Teclas:** a roda dá zoom (com Alt, mais depressa; o Ctrl é o ataque), + e - também, mas só nos zooms de pixel exato (`ZOOM_PIXEL`: 1/8, 1/4, 1/2, 1x a 8x; fora deles, vão ao próximo), 0 volta ao zoom padrão (2x), I mostra e esconde o inventário, F2 os atributos (começam escondidos), F11 liga a tela cheia com zoom 2x (ao sair, volta o da janela), e o Esc fecha a loja, sai da tela cheia ou tira a seleção e desliga o automático.

## Jogador (`TmwPlayer`, `tmwPlayer.tscn`)

- O corpo e o cabelo são itens de id negativo do `items.xml`: o corpo é o `BODY` (fixo), e o cabelo, o item -`hairStyle` (0 = sem cabelo), com a tinta da cor `hairColor` do `hair.xml` (`TmwHairColors`, abaixo). Os dois vêm da sessão: o `TmwWorld` os põe no `entered` e liga o `lookChanged` ao `setLook(tipo, valor)`.
- `CharacterBody2D` com corpo, cabelo e câmera, andando pelas ações `move_left/right/up/down` do projeto (teclado e controle), ou sozinho pelos pontos de `walk(path)` (sinal `arrived`; `stop()`, `isFollowingPath()`, `destination()`).
- As ações têm a preferência e cancelam o caminho (`isWalkingByInput()` diz se elas mandam nele agora), e preso numa parede por `STUCK_TIME` segundos ele desiste (e avisa o `arrived`).
- **Na grade:** o movimento é livre, mas segurando a ação `move_grid` (Alt) ele anda de tile em tile, de centro a centro, em 8 direções (`_gridVelocity`). A direção nova primeiro só vira o jogador (o Alt do ManaVerse só vira); segurada por `TURN_TIME` (0,12 s), ou já virado para ela, ele anda. O passo começado vai até o centro do tile, mesmo soltando o Alt, e os passos na mesma direção emendam. A parede é conferida antes (`test_move`): na diagonal, o círculo encosta na quina e só passa com os dois vizinhos livres, como no tmwa. O passo começa no centro do tile em que ele está (fora do centro, o primeiro passo é mais curto ou mais longo). `tileSize` (32) é o tamanho do passo.
- `attack(target, interval, onHit)` é a deixa do golpe do servidor no `target` (um `Node2D`; até o que errou): a ação de golpe da arma equipada em todas as camadas (o `attack-action` do `items.xml`, `TmwItems.Info.attackAction`: `attack_bow` nos arcos; sem arma ou sem ele, `attack`; a arma só aparece nela). A arma com `missile-particle` no `items.xml` (o arco) atira o projétil (`TmwMissile`) no quadro do impacto.
- **O golpe acerta o servidor** (o ManaVerse não faz isso: lá, a animação começa na deixa, e o impacto aparece 225 a 300 ms depois do dano). O jogador anima quadro a quadro (`TmwSprite.showFrame`), no tempo do XML:
  - `IMPACT_FRAME`: o quadro do impacto de cada ação (`attack` 3, o soco esticado; `attack_bow` 4, a flecha solta; fora da tabela, o último). Os de antes são a preparação.
  - **Primeiro golpe** (o que não deu para prever): só os últimos `SHORT_WINDUP_FRAMES` (2) quadros da preparação, em `SHORT_WINDUP` (60 ms). O impacto fica `IMPACT_HOLD` (150 ms) na tela, e depois a `stand`.
  - **Ataque contínuo:** o próximo golpe do servidor vem `interval` segundos depois (o `adelay`). A preparação inteira começa antes, para o impacto cair na hora prevista. Golpe adiantado pula para o impacto; atrasado, espera no fim da preparação até `SWING_WAIT` (200 ms); se não vem (o alvo morreu, parede no meio, saiu do alcance), desiste e para de prever.
  - **A flecha é o aviso do golpe:** só sai no golpe confirmado (nunca voa sem dano), e o dano espera ela chegar (abaixo).
  - A preparação e o impacto são apertados se não cabem no `interval` (a agilidade alta).
  - `onHit` (um `Callable`) mostra o dano (e, no `TmwWorld`, a morte): sem projétil, na hora; com ele, quando a flecha chega (~100 a 200 ms depois do golpe do servidor, pelo voo).
  - Andar tira o golpe da tela; a flecha do golpe confirmado que ainda não saiu sai na hora. Por isso, no automático, o golpe que mata pode quase não aparecer: o próximo alvo já é escolhido, e o jogador anda no quadro seguinte (o servidor não segura quem golpeia). `stopAttack()` (o fim do ataque: trocou de alvo, o alvo morreu) para a previsão e tira o previsto que ainda não aconteceu, mas deixa o confirmado ir até o fim (o golpe que mata, com a flecha).
- `die()` (a deixa é o `PlayerServer.died`) deita o jogador na ação `dead` e esquece o caminho; com `dead`, ele não anda até o `revive()` (o `PlayerServer.respawned`).
- **Equipamento** em camadas (um `TmwSprite` por posição, criados no `_ready`), na ordem de desenho do ManaVerse com o tmwa: corpo, pés, pernas, torso, acessórios, cabelo, cabeça, capa, luvas, arma e escudo. `equip(item, pos, equipped)` põe na camada o sprite do `items.xml` do `gender` (`"male"`/`"female"`, que troca também o corpo) e sincroniza o quadro com o corpo (`TmwSprite.syncTo`). Os sprites de equipamento no projeto são só os dos itens do `items.tsv` (copiados do `tmwdata`).
- **Forma de monstro:** `setForm(classe)` (0 = a do jogador; a deixa é o `PlayerSession.transformChanged`, que o `TmwWorld` liga, e o `transformMob` no `entered`) troca os sprites na tela pelos do monstro no `monsters.xml` (os do `TmwMob.infoOf`) e esconde o corpo, o cabelo e o equipamento, que continuam mudando por baixo e voltam no fim. Andar, morrer e golpear usam os sprites do monstro: o golpe é o `attack` dele, sem a arma nem a flecha, nos quadros e tempos do primeiro sprite. O monstro sem sprite deixa o jogador com a forma dele, com aviso.

## Itens (`TmwItems`, `tmwItems.gd`)

Só `static`. Lê o `items.xml` (cópia do tmwdata, mais as entradas dos ids ≤ 25, com os números do `items.tsv`; `docs/dados.md`) na primeira consulta e dá a parte do item que não vem do servidor: `infoOf(id)` (`TmwItems.Info`: `name`, `description`, `effect`, `type`, `weight`, `weaponType`, `attackAction` (o `attack-action`, ou `attack`), `image`, `imageDye`, `sprites` `[[xml, tinta, gênero], ...]` e o projétil: `missile`, o caminho do `missile-particle` ou `''`, e `missileZ`/`missileSpeed`/`missileDieDistance`/`missileLifetime`, com os padrões do ManaVerse 32/7/8/500), `nameOf`, `descriptionOf`, `displayNameOf(id)` (o nome já pelo `tr()`; sem ele no XML, o do servidor, pelo `Registry`), `isEquipment(id)` (o `type` `equip-*`) e `iconOf(id)` (o ícone de `graphics/items/`, já com a tinta do `image`, guardado; null sem ícone). O `pageImage('item:<id>')` é o mesmo ícone para as páginas (`docs/gdmana.md`, "Páginas"). Os textos vêm crus (quem mostra passa pelo `tr()`). Só estão no projeto os ícones dos itens do `items.tsv`.

## Skills (`TmwSkills`, `tmwSkills.gd`)

Só `static`. Lê o `skills.xml` dos dados (o formato do ManaVerse: `<set name>` com `<skill id name icon>`; hoje, todas as do `skills.tsv`: as do `ea-skills.xml` do TMW-BR, com os ícones de `graphics/skills/` e, nas classes, os dos grimórios, e as do druida, com ícones de magia) na primeira consulta: `infoOf(id)` (`TmwSkills.Info`: `name`, `group`, o `name` do `set`, e `icon`, o caminho) e `iconOf(id)` (guardado; null sem ícone). O `pageImage('skill:<id>')` é o ícone para as páginas. O `TmwClient.pageImage` junta este e o do `TmwItems`: é o `imageOf` da página do cliente.

## Cores do cabelo (`TmwHairColors`, `tmwHairColors.gd`)

Só `static`, como o `ColorDB` do ManaVerse. Lê o `hair.xml` (cópia do `tmwdata` do TMW-BR) na primeira consulta: `dyeOf(id)` (a tinta, no formato do `TmwSprite.dye`) e `nameOf(id)` (o nome da cor, como está no XML), `''` com o id que não existe (o cabelo fica sem tinta).

## Interface (`ui/`)

Cenas para pôr num `CanvasLayer` do cliente. Cada uma só conhece a `PlayerSession` (`docs/gdmana.md`, "A sessão do jogador"), dada no `setup(session)` uma vez, antes do `session.enter(...)`: ela se atualiza pelos sinais e faz os pedidos sozinha.

- **`TmwStatusBars`**: o nível, os pontos de atributo (com a dica do F2) e o "invencível", e a vida, a mana e a exp (contra a do próximo nível), com os números por cima. O "invencível" acaba pelo relógio, sem sinal, e é conferido a cada quadro.
- **`TmwInventory`**: um item por linha (ícone, nome, quantidade; a descrição e o efeito na dica), os equipados marcados com `[E]`. O clique equipa, tira ou usa, e o botão direito larga um no chão (com Shift, todos). O `canUse` (um `Callable` que devolve `bool`) diz se o jogador pode usar um item agora (no `TmwClient`, o `control.isFree`). A lista não pega o foco, e as teclas continuam com o jogo.
- **`TmwStats`**: os pontos para gastar e, por atributo, o nome, o valor, o botão + e o custo do próximo +1 ("máx." no máximo), como a janela de status do ManaVerse. O + pede o `statusUp` e fica desligado quando o `canStatusUp` diz que não dá. Diferente do ManaVerse, não desconta antes da resposta: a janela só muda pelo `statusChanged`. Os botões não pegam o foco.
- **`TmwShop`**: a loja de NPC (`docs/gdmana.md`, "Lojas"), no alto, ao centro. Abre no `shopOpened` (a mesma loja de novo, que o servidor manda quando a lista muda, fica na aba e no item) e fecha no `shopClosed`. Duas abas: comprar (o que o NPC vende, com o preço) e vender (o que o jogador tem e a loja compra, com a quantidade sem o item equipado, que não se vende). O clique escolhe o item, o - e o + mudam a quantidade (com o Shift, de 10 em 10), o Máx. vai ao máximo (na compra, o que o dinheiro paga; na venda, o que ele tem fora o equipado), e o botão pede o `buyItems`/`sellItems`. Embaixo, o total, o dinheiro (o nome do item da moeda e quanto ele tem) e a resposta (`shopDone`). O Fechar e o Esc pedem o `closeShop`. Nada pega o foco (a quantidade não se digita: um campo de texto deixaria as setas andarem com o jogador). `choose(item, n)`, `confirm()` e `showSelling(bool)` fazem o mesmo pelo código.
- **`TmwDeathNotice`**: aparece no `died`, com uma frase sorteada e o botão Reviver com o foco (o Enter e o A do controle apertam), e some no `respawned`.

**Textos:** em inglês no código, pelo `tr()` (as cenas, pela tradução automática), com o português no `locale/pt_BR.po`. O arquivo novo com textos entra no `translations_pot_files` do `project.godot`.

## Textos no mapa (`TmwSplashText`, `tmwSplashText.gd`)

O texto em cima de um ser, com a física da partícula do ManaVerse (passos de 10 ms), desbotando no último segundo. Três jeitos:

- `TmwSplashText.new(texto, cor)` pula (o `addTextSplashEffect`): sobe, cai, quica e some em 2 s. `TmwSplashText.ofHit(dano, tipo, onPlayer)` é o de um golpe, que escolhe a cor e o "errou"/"desviou" do dano 0.
- `TmwSplashText.rising(texto, cor)` sobe reto e vai parando (o `addTextRiseFadeOutEffect`): velocidade 0,5, gravidade 0,0015, some em 3 s, uns 58 pixels acima de onde saiu. Os avisos do jogador.
- `TmwSplashText.still(texto, cor)` fica parado e some em 3 s. O `message` do servidor.

 Quem cria (o `TmwWorld`) o põe no mapa, na posição do ser + `OFFSET`. As cores (`COLOR_*`) são as do ManaVerse.

## Fade (`TmwFade`, `tmwFade.gd`)

O preto da troca de mapa, um `CanvasLayer` por cima de tudo: `await fade.close()` escurece e `fade.open()` clareia, em `duration` (0,15 s, linear). Com o `circular` (ligado), um círculo no meio do corpo do `target` (diâmetro = altura da tela, borda suave de 15% do raio) fecha até sumir, enquanto fora dele escurece; na saída, o contrário. Desligado, a tela toda escurece de uma vez. O centro é recalculado a cada passo, porque o jogador continua andando. Um fade novo substitui o que está em andamento, de onde ele estava, e o `await` do substituído não volta. O shader é o `fade.gdshader`.
