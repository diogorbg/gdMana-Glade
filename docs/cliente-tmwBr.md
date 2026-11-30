# Cliente do TMW-BR (`client/tmwBr/`)

Mapas do TMW-BR (`tmwdata` de 2013): `maps/007.tmx` (Praia do Porto), `maps/007-4.tmx` (Vila dos Pescadores) e os tilesets em `graphics/tiles/`, na mesma estrutura do original (o `.tmx` abre no Tiled). Onde cada regra está no ManaVerse: `docs/ref-manaverse.md`.

## `TmxMap` (`tmxMap.gd`)

- Lê o `.tmx` em tempo de execução e cria uma `TileMapLayer` por camada (tiles altos alinhados como no Tiled, animações do ManaVerse).
- Como no ManaVerse, a camada `collision*` vira física (tile 1 = parede) e a `fringe*` tem Y-sort: os seres entram nela com `map.addBeing(no)`.
- Os objetos (warps) ficam só como dados em `objects` (quem leva é o servidor, pelos `WarpNode`).
- `findPath(de, para)` dá os tiles do caminho desviando das paredes (o `AStarGrid2D` da Godot, 8 direções, só corta na diagonal com os dois vizinhos livres, como o `can_move` do tmwa; parede ou lugar sem acesso = até o tile mais perto). A grade é montada na primeira busca de cada mapa.
- O `loadTmx` troca o mapa carregado, e os seres da fringe saem junto: tire antes os que ficam (o jogador).
- **Cena assada:** o `bakeTmx.gd` (`godot --headless --path . --script res://client/tmwBr/bakeTmx.gd -- 007 007-4`; sem argumentos, todos) monta a cena de cada mapa (`maps/<id>.scn`, binária porque as células são dados binários; o `TmxMap` com as camadas e o TileSet, os dados do mapa em `@export_storage`), e o `loadScene(path)` a carrega no lugar do `loadTmx`. Rode de novo quando o `.tmx` mudar.
- A cena fica guardada em `_scenes`, e é isso que segura as texturas dela na memória (a Godot só mantém um recurso enquanto há referência), para voltar a um mapa não ler do disco de novo (~400 ms no 007). Não guarde as texturas à parte.
- O `bakeTmx.gd` salva as cenas comprimidas (`ResourceSaver.FLAG_COMPRESS`, como o editor): sem isso, o `007.scn` vai de ~100 KB para ~660 KB.

## `TmxMap3D` (`tmxMap3d.gd`)

- O mapa (um `TmxMap` carregado) em 3D, para uma câmera a 45 graus: as camadas antes da fringe deitadas no chão (transparentes, na ordem das camadas pelo `render_priority`, cada uma `ENTRE_CAMADAS` acima), a fringe de pé com *alpha scissor* (a profundidade faz o papel do Y-sort), e as de depois (Top, Top2) de pé, sem teste de profundidade, sempre por cima. A colisão e as camadas invisíveis no Tiled não entram.
- Uma `MeshInstance3D` por camada, com uma superfície por fonte do TileSet. Os tiles animados usam um shader (criado no código) que anda o UV de quadro em quadro. Os espelhamentos do Tiled vão no UV (a Godot transpõe e depois espelha).
- Unidades: 1 = um tile de largura; o pixel (x, y) do mapa fica em `(x, 0, y) / tileSize.x` (`toLocal3d`/`toMap`).
- De pé, o tile é esticado no Y por √2 (`ESTICA`): visto a 45 graus, ele volta a ter um pixel da tela por pixel (vezes o zoom). `esticarChao` estica o nó no Z por √2 (a escala dele: o que fica de pé não muda), e o mapa fica igual ao 2D; sem ele, o chão fica com 70% da altura, e os tiles de pé de linhas vizinhas podem se cobrir.
- **Cena assada:** o `bakeTmx.gd` salva também `maps/<id>_3d.scn` (`scenePathOf`), e o `TmxMap3D.forMap(mapa)` a carrega (guardada em `_scenes`), ou monta na hora (`build`) se ela não existe.

## `TmwSprite` (`tmwSprite.gd`)

- Desenha um sprite pelo XML original do TMW (`graphics/sprites/`), com a origem no pé.
- Cada XML é lido uma vez por variante e guardado em `TmwSprite._parsed`, compartilhado pelos sprites iguais: não mude o `_actions` nem o `_dyeSlots`.
- O `<include>` dos XML é relativo à `graphics/sprites/`, como no ManaVerse (a calça comprida inclui o `player_male_base.xml`).
- **Pastas** de `graphics/sprites/`: na raiz, só o corpo (`player_*_base`); `equipment/<posição>/` (`chest`, `feet`, `hands`, `head`, `leg`, `shield`, `weapon`), `hairstyles/`, `monsters/`, `npcs/` e `acessorios/` (os enfeites dos monstros). Os nomes mantêm o prefixo do TMW (`equipment/chest/chest-robe-male.xml`).
- Os caminhos são exatos, como no ManaVerse: o `src` do imageset é relativo à raiz dos dados (`graphics/sprites/monsters/monster-slime.png`) e o `<sprite>` do `items.xml`/`monsters.xml`/`npcs.xml` e o `<include>` à `graphics/sprites/`. Ao mover um sprite, corrija o `src` dele, os `<include>` que o citam, as linhas desses três XML e o `xmlPath` das cenas (`jogador.tscn`). As entradas do `items.xml`/`monsters.xml` de sprites que ainda não estão no projeto continuam com o caminho do original (muitas na raiz).
- **Tinta** pelo `dye.gdshader` (os canais R, G, Y, B, M, C e W do ManaVerse; `dye` = o texto depois do `|` no `hair.xml`/`monsters.xml`, ex.: `"#8c4b41,da9041,ffffff"`, com as paletas indo, na ordem, para os canais que o `src` do imageset pede, como `monster-flower.png|R`). Para usar a tinta fora de um `TmwSprite` (ex.: um ícone num controle), `TmwSprite.dyeImage(imagem, "G:#22ff22")` pinta uma cópia da imagem com a mesma regra do shader.
- O quadro atual: `frameTexture()`, `frameRegion()` (a região dele na textura) e `frameRect()` (onde ele fica, em volta da origem). É o que o `_draw` usa, e o que o `testes/espelho3d.gd` copia para um `Sprite3D`. A tinta em 3D é o `dye3d.gdshader` (a mesma regra, lendo a textura crua e passando só a cor final para o linear).
- `play(acao, direcao, restart, length)` estica ou aperta a animação para durar `length` segundos (`speedScale`; `duration()` e `frameCountOf(acao)` dão o tempo e os quadros do XML). `syncTo` sincroniza o quadro com outro sprite.

## Seres

- **`TmwBeing`** (`tmwBeing.gd`, `@abstract`): a base do `TmwNpc`, do `TmwMob` e do `TmwFloorItem`, com o `displayName`, o `highlighted`, o `selected` (nome à mostra e uma elipse embaixo do pé, na cor `markColor`) e a área do mouse (Area2D na camada de física 32 + `physics_object_picking`), que só diz se o mouse está em cima (`hovered`): quem decide o clique é a cena. A subclasse cria os sprites no `_ready` e chama `_setupBeing(rect)`.
- **`TmwMob`** (`tmwMob.gd`): o visual de um monstro pela classe do mob_db (`monster`, ex.: 1002) no `monsters.xml` (com o `offset`), que anda pelo caminho que recebe em `walk(pontos)` (sinal `arrived`; `stopAtNextTile()` termina o passo e para, `destination()` é o fim do caminho, `corpse()` dá o corpo morto e `corpseTime(msPorTile)` o tempo dele na tela). `attack(ponto, duracao)` mostra o golpe (a ação `attack`, esticada para a `duracao`, o `amotion`; sem ela, a `stand`), e andar o interrompe. Não decide para onde ir.
- **`TmwNpc`** (`tmwNpc.gd`, um `TmwBeing`): o visual de um NPC pela aparência do `npcs.xml` (com `variant`). Não conhece o servidor.
- **`TmwMissile`** (`tmwMissile.gd`): o projétil do golpe (o `Being::fireMissile` do ManaVerse). `TmwMissile.fire(atirador, alvo, efeito, z, speed, dieDistance, lifetime)` (os `missile-*` do `TmwItems.Info`) cria a flecha no mesmo pai do atirador (a fringe, com a ordem por Y; ela é desenhada `z` pixels acima do chão) e devolve o nó (null se o efeito não serve). Anda em passos de 10 ms: a cada um, `speed` pixels rumo ao alvo (que pode andar; se ele some, vai até o último ponto), e some a `dieDistance` dele ou no fim do `lifetime` (em passos). Do XML do efeito (`graphics/particles/`), só a partícula `<rotation>`: o quadro do imageset sai da direção do voo (o primeiro para baixo, girando para a direita). No projeto, só a `arrow.particle.xml` (as flechas e os arcos); os monstros com `missile-particle` no `monsters.xml` ainda não atiram.
- **`TmwFloorItem`** (`tmwFloorItem.gd`, um `TmwBeing`): um item no chão (o `FloorItem` do ManaVerse), com o ícone do `TmwItems` (sem ícone, um quadrado amarelo) e o nome com a quantidade. `place(mapa, tile, sub)` põe no tile com o deslocamento do servidor (o `subx`/`suby` - 8, como o ManaVerse com o tmwAthena) e guarda o `cell`. A origem fica no alto do tile (o ícone, `ICON_Y` abaixo): na ordem por Y, o item fica atrás dos seres do mesmo tile. Quem cria e tira é o servidor (`testes/itensNoChao.gd`, `docs/combate.md`).

## Jogador (`jogador.tscn`)

- `CharacterBody2D` com corpo, cabelo e câmera, andando pelas ações `move_left/right/up/down` do projeto (teclado e controle), ou sozinho pelos pontos de `andarPor(pontos)` (sinal `chegou`; `parar()`, `andandoSozinho()`, `destino()`).
- As ações têm a preferência e cancelam o caminho (sinal `interrompido`), e preso numa parede por `TRAVADO` segundos ele desiste (e avisa o `chegou`).
- `atacar(ponto, duracao, alvo)` mostra um golpe: a ação `attack` de todas as camadas (a arma só aparece nela), esticada para durar a `duracao` (o `amotion`), a não ser que ele ande. Com o `alvo` (um `Node2D`), a arma com `missile-particle` no `items.xml` (o arco) atira o projétil nele (`TmwMissile`).
- `morrer()` (a deixa é o `PlayerServer.died`) deita o jogador na ação `dead` e esquece o caminho; com `morto`, ele não anda até o `reviver()` (o `PlayerServer.respawned`).
- **Equipamento** em camadas (um `TmwSprite` por posição, criados no `_ready`), na ordem de desenho do ManaVerse com o tmwa: corpo, pés, pernas, torso, acessórios, cabelo, cabeça, capa, luvas, arma e escudo. `equipar(item, pos, equipado)` põe na camada o sprite do `items.xml` do `genero` (`"male"`/`"female"`, que troca também o corpo) e sincroniza o quadro com o corpo (`TmwSprite.syncTo`). Os sprites de equipamento no projeto são só os dos itens do `items.tsv` (copiados do `tmwdata`).

## Itens (`TmwItems`, `tmwItems.gd`)

Só `static`. Lê o `items.xml` (cópia do tmwdata, mais as entradas dos ids ≤ 25) na primeira consulta e dá a parte do item que não vem do servidor: `infoOf(id)` (`TmwItems.Info`: `name`, `description`, `effect`, `type`, `weight`, `weaponType`, `image`, `imageDye`, `sprites` `[[xml, tinta, gênero], ...]` e o projétil: `missile`, o caminho do `missile-particle` ou `''`, e `missileZ`/`missileSpeed`/`missileDieDistance`/`missileLifetime`, com os padrões do ManaVerse 32/7/8/500), `nameOf`, `descriptionOf` e `iconOf(id)` (o ícone de `graphics/items/`, já com a tinta do `image`, guardado; null sem ícone). Os textos vêm crus (quem mostra passa pelo `tr()`). Só estão no projeto os ícones dos itens do `items.tsv`.
