# Cenas de teste

Cada cena roda sozinha (F6 no editor; não há `run/main_scene`). Os comandos gerais do headless estão no `CLAUDE.md`, "Executando".

## `testes/testeGodette.tscn`: sistema de NPCs

O script embutido (estende `Map`) roda **cenários de simulação** nomeados (`cenarios()`) e termina com um resumo `N cenário(s) ok` ou a lista das falhas. `SO` filtra pelo nome; cenários com player ou NPC invisível são pulados. Use `--quit-after 3000` (o Godette espera um timer de 1 s). Sai **sem** `ObjectDB instances leaked` nem `resources still in use at exit` (ver `CLAUDE.md`).

## `testes/testeDialogo.tscn`: caixa de diálogo

Botão por NPC, uso do Croconut e cancelamento. Para testá-la no headless, rode um `--script` que chame `Registry.setup(...)`, instancie a cena e acione `box._onAdvanceInput()`/`box._onOptionPressed(i)`.

## `testes/testeVilaPescadores.tscn`: NPCs do TMW-BR com interface

Instancia o mapa `vilaPescadores.tscn` com o jogador `p1` dentro dele, um botão por NPC, botões para dar GP/itens de quest, pular as esperas e zerar o jogador, e o inventário e as quests à direita. Os itens aparecem como no cliente, com o ícone e o nome do `items.xml` e a descrição na dica. Sem mapa para andar, o botão de cada NPC põe o `p1` no tile dele antes de falar (senão o `talkNpc` recusa por estar longe).

## `testes/testeRede.tscn`: rede

Servidor e cliente ENet em `127.0.0.1:6901`, a mesma cena nos dois lados, porque as RPCs precisam do mesmo `NodePath`.

- O papel vem dos argumentos depois de `--`: `--servidor` (instancia o `testeRedeMapa.tscn` com os NPCs; `--sair-vazio` fecha quando o último jogador sai), `--cliente` ou `--porta=N`. Sem argumento, a cena mostra botões (headless = servidor).
- No editor: *Depurar > Personalizar Instâncias de Execução*, 2 instâncias.
- No WSL: `godot --headless --path . res://testes/testeRede.tscn -- --servidor --sair-vazio &` e um cliente `--script` que instancia a cena (com `-- --cliente`), espera o `ready` e dirige a `DialogBox` como no `testeDialogo`.
- Rode os dois no mesmo lado (Windows ou WSL): o WSL2 não repassa UDP do `localhost`.

## `testes/testeMobs.tscn`: monstros dos scripts

Carrega o 007 (`praiaPorto.tscn`) com dois jogadores sem cliente e confere, sem tela: o evento de morte do `Mob007` (pontos, contagem, o bilhete do Verme guloso, as abelhas de cada colmeia), o `monster`/`areaMonster`/`killMonster`/`mobCount` (`docs/combate.md`, "Monstros nos scripts") e as cartolas do Miraj (sem caixa, as falas do `npcTalk`, o coelho e o rato que pulam e o prêmio). Rode com `godot --headless --path . res://testes/testeMobs.tscn`: leva uns 5 s (a espera da cartola) e sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1). Os dois `ERROR` do lambda e da classe inexistente são esperados.

## `testes/testeCliente.tscn`: o cliente jogado por um roteiro

Abre a `testePraiaPorto` num `SubViewport` e joga com eventos de mouse e de teclado (`push_input`): andar, conversar, mira, ataque, automático, itens no chão, inventário, avisos, morte, reviver e warp. Rode com `godot --headless --path . res://testes/testeCliente.tscn`: leva uns 50 s e sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1). Rode depois de mexer no cliente ou no que ele recebe do servidor.

- **Não chama as funções da cena:** confere o `p1` e o que está na tela. Os textos são conferidos em português (ela troca o idioma para `pt_BR`). Da cena, só usa `mapa`, `jogador` e os nós pelo nome (`Barras`, `Inventario`, `AvisoMorte`, `Selecionado`). Assim, ela continua valendo quando o código muda de lugar.
- **Por que o `SubViewport`:** nele, a posição do mouse é a do último evento empurrado, então o clique e o picking funcionam no headless (com `notify_mouse_entered()`). Para o botão segurado, o evento vai também para o `Input` (`parse_input_event` e `flush_buffered_events`).
- Os monstros do mapa ficam parados, e os do `CAMPO` saem, para um não se meter na vez do outro.

## `testes/testePraiaPorto.tscn`: mapa do TMW-BR

Mapa 007 com o jogador e os NPCs, e o 007-4 pelos warps. O combate e os monstros estão em `docs/combate.md`; as classes do cliente (`TmxMap`, `TmwSprite`, `jogador.tscn`...), em `docs/cliente-tmwBr.md`.

- **Dados de outra pasta:** `-- --dados=<pasta>` troca o `TmwData.root` (vale também na `testePraiaPorto3d`). Ex.: `godot --path . res://testes/testePraiaPorto.tscn -- --dados=$HOME/.local/src/themanaworld-br/tmwdata`. No editor, em *Depurar > Personalizar Instâncias de Execução*.

### Controles

- As ações `move_*` andam, a roda dá zoom (com Alt, mais depressa; o Ctrl é o ataque), F11 = tela cheia com zoom 3x. As ações `move_*` cancelam o caminho, o alvo e o automático (`jogador.interrompido`).
- **Segurar e prender:** segurar o botão ou a tecla repete o comando (o destino segue o mouse, a mira passa ao próximo monstro, a `pickup` pega o que fica perto). O **Shift** "prende" o comando, ligando o automático (`auto`, `Auto.ATACAR`/`PEGAR`, `_seguirAuto`): sem objetivo, o jogador vai sozinho ao próximo monstro (pela `_prioridade`, o mais perto dele) ou item no chão (o mais perto dele) a até `RAIO_AUTO` (9) tiles do ponto do clique (`_centroAuto`, fixo, para ele não ir vagando pelo mapa), e desliga quando não há mais nenhum ("automático: nada mais em volta" no console). O que não deu para alcançar e o item já pedido ao servidor (que pode não dar) entram nos `_pulados` (que o comando repetido e o automático pulam; esvazia a cada comando novo). O automático aparece embaixo da seleção e desliga com um clique sem Shift, o Esc, as `move_*`, a morte e o warp.
- **Clique:** anda até o tile pelo `mapa.findPath` (segurando, o destino segue o mouse, também quando a câmera anda). O clique num NPC vai até ele e conversa a até `ALCANCE` (2) tiles (perto, conversa na hora; arrastar mais de `ARRASTAR` vira o clique segurado). As distâncias são em tiles, no quadrado em volta (`_distancia`, como o eAthena conta).
- **NPC fora de alcance** (atrás de um balcão, ou noutra parte do mapa): parado no fim do caminho, se o tile já é o mais perto a que se chega (o fim de um `findPath` novo dali), o jogador fala dali, a até `AREA_NPC` (15) tiles (o `npc_checknear` do eAthena; `_falarDaqui`). No 007, o Operário (162, 65) e a Espada (180, 44) ficam na parte leste, que daqui só se alcança pelas cavernas: do mais perto (154, 69), o Operário está a 8 tiles e conversa; a Espada, a 26, não ("não dá para chegar"). No 007-4, a Camélia fica a 2 tiles na diagonal (o antigo `ALCANCE` de 64 pixels não a pegava).
- **Botão direito:** faz de um monstro com o corpo (`TmwBeing.bodyCenter()`) até `RAIO_MIRA` tiles (2,0) do mouse o alvo, marcado em vermelho (sem monstro no círculo, nada muda). A preferência (`_prioridade`, menor ganha): o já marcado (o alvo, ou o do Shift + clique), quem golpeou o jogador há até `GOLPE_RECENTE` (5 s; o servidor não conta quem o monstro persegue), o agressivo e os outros; no mesmo nível, o mais perto do mouse. Mirar no alvo atual não pede o ataque de novo. **Segurando** o botão (`_segurandoDireito`, `_mirarSegurando`), sem alvo (ele morreu, ou o clique não pegou ninguém), mira de novo no mouse a cada quadro, pulando os monstros até onde não deu para chegar (`_pulados`). **Shift + direito** liga o ataque automático (o monstro do mouse, depois os seguintes em volta do clique). A ação **`attack`** (Ctrl, o `keyTargetAttack` do ManaVerse, e o X do controle; `_mirarPerto`) mira em volta do jogador, até `RAIO_AUTO`, com a mesma preferência (o já marcado primeiro), e segurada passa ao próximo (`_atacarSegurando`). O clique esquerdo, as ações `move_*`, a morte e o warp soltam a mira. O círculo só aparece, enquanto segura, com *Depurar > Formas de Colisão Visíveis* (`get_tree().debug_collisions_hint`; no terminal, `--debug-collisions`). O jogador vai até o alvo e o segue, e no alcance da arma (o `ATTACK_RANGE`) a cena pede o ataque ao servidor (`sessao.attack`; o `_esquecerObjetivo` chama o `sessao.stopAttack`).
- **O que aparece no mapa** (NPCs, monstros, itens, golpes, mortes e os avisos em cima do jogador) é do nó `Seres`, o `TmwWorld` (`docs/cliente-tmwBr.md`, "O mundo na tela"). A cena pergunta a ele quem está onde, e no `beingGone` (morreu, ou saiu do chão) tira o ser da seleção e do objetivo.
- **Interface** (o nó `Interface`): as barras, o inventário e o aviso de morte são do Mana GlaDe (`docs/cliente-tmwBr.md`, "Interface"), e a cena só lhes dá a `sessao`.
- **Morte:** no `sessao.died`, a cena esquece o objetivo. Morto, não anda nem clica (`_livre`). O botão Reviver do aviso pede o `sessao.respawn()`, e o warp para o hospital (`saveMap` `007-4`) troca o mapa com o fade.
- **Shift + clique** esquerdo (fora de um item) só seleciona (o `infoSelecionado` mostra o `_descrever(mob)`, os números do `Mob` do servidor, com o alvo; no vazio ou com Esc, tira a seleção).
- **Item no chão** (as regras: `docs/gdmana.md`, "Itens no chão"): o clique vai até ele (`Acao.PEGAR`) e pede `sessao.takeItem(item.floorId)`. **Shift + clique** no item liga o automático de pegar (todos em volta do clique). A ação **`pickup`** (o Z do ManaVerse e o A do controle) pega o item do tile do jogador ou, sem ele, um em volta (o `pickUpItems` do ManaVerse); segurada, continua pegando o que vai ficando perto (`_pegarSegurando`). O A também está na `interact`, que vem antes: perto de um NPC, ele fala.
- A cena consome os cliques dos botões esquerdo e direito no `_unhandled_input` (o picking de física não os recebe) e pergunta quem está embaixo do mouse (`seres.beingUnderMouse()`).
- **Sem mouse:** a ação `interact` do projeto (A do controle, Enter, Espaço) fala com o NPC destacado (o mais perto da frente do jogador, até `ALCANCE` tiles). As ações do projeto: `move_*` (setas, WASD, direcional e analógico), `move_grid` (Alt: vira e anda de tile em tile; `docs/cliente-tmwBr.md`, "Na grade"), `interact`, `attack` (Ctrl, X) e `pickup` (Z, A). O ManaVerse só anda pelas setas; o WASD é nosso. Na conversa, o direcional escolhe a opção (as `ui_up/down` padrão já têm o controle) e o A avança: a `ui_accept` está sobrescrita no `project.godot` com o A, porque a padrão da 4.7.2 não tem botão de controle.
- **Inventário** (tecla I): o `p1` começa com os `ITENS_INICIAIS` (roupas de cada posição, a Setzer e o Escudo de Aço da espada da rocha, que pedem o nível 50, o do `p1`, a saia, que o `p1` masculino não veste, e o Arco da Floresta com flechas e flechas de ferro).

### Servidor e mapas

- O servidor é o nó `Servidor`, com os mapas `007` (`praiaPorto.tscn` do `server-data/npcsTmwBr`, com o `p1`) e `007-4` (`vilaPescadores.tscn`). O que a cena sabe do jogador vem da `sessao`, uma `LocalSession` (`docs/gdmana.md`, "A sessão do jogador"), e o que sabe do mapa, do `mundo`, o `WorldView` que ela entrega no `sessao.enter` (lá, "O que o cliente vê"). O `p1` só serve ao teste: os `ITENS_INICIAIS` e o `_descrever`, que lê o `Mob` direto.
- A cada tile novo do jogador, a cena chama `sessao.moveTo(tile)`. No `mundo.mapEntered` (o primeiro mapa também), troca o `.tmx` (`client-data/maps/<id do mapa>.tmx`), entre o `clear()` e o `build()` do `Seres`. Usa a cena assada do mapa se ela existe (`usarCena`).
- A troca de mapa é feita com a tela escura, pelo nó `Fade` (o `TmwFade`; `docs/cliente-tmwBr.md`, "Fade"). Enquanto escurece, o `_livre()` é falso: o jogador continua andando no mapa antigo (pelo teclado ou pelo caminho do clique), mas não avisa o servidor nem clica. Logo depois da troca, ele já anda no mapa novo, enquanto a tela clareia. Se vier outro warp enquanto escurece, a troca vai para o destino mais novo (e recarrega mesmo se ele voltou ao mapa da tela, porque os avisos dele no meio se perderam); enquanto clareia, o fade novo substitui o que estava em andamento. O warp dentro do mesmo mapa não tem fade.
- `medirTroca` (export, ligado): mostra no console o tempo do `_carregar`, por partes (mapa, seres), e o tempo até o fim do primeiro quadro desenhado com o mapa novo (`RenderingServer.frame_post_draw`; no headless, sem renderização, essa linha não aparece).

### Vazamento na saída (bug da Godot)

Uma cena pode sair com centenas de `ObjectDB instances leaked` e `resources still in use` sem nenhum ciclo de referências nosso. Vazam os scripts do gdMana e os dados presos nos `static var` deles; nenhum nó vaza.

- **Causa:** a limpeza da saída (`GDScriptLanguage::finish`, `modules/gdscript/gdscript.cpp:2228` da 4.7.2) percorre a lista dos scripts, guardando só o atual. Se soltar um deles libera a classe base, e ela é a próxima da lista, a varredura para ali e o resto vaza. Aqui, era a `TmwBeing` logo depois de uma filha (`TmwMob`, `TmwNpc`), o que depende da ordem em que os tipos aparecem no script da cena.
- **Reprodução mínima:** uma cena com um `Node` e o script `extends Node`, `var b: TmwBeing`, `var c: TmwMob` (com as linhas trocadas, não vaza).
- **Contorno:** a `TmwBeing` cita uma filha (`var _leakGuard: TmwMob`, nunca usada). O ciclo a mantém viva até a vez dela na lista, quando a própria Godot o desfaz. Um `static var` que guarda a própria classe também resolve, mas deixa ela mesma vazar.
- **Se voltar:** procure outra classe base que só as filhas seguram, e faça o mesmo.

### Testar no headless

- Chame `_andarAte(tile)`, `_irAte(ser, Acao.FALAR/ATACAR)`, `_mirarEm(centroGlobal, raio)` e `_ligarAuto(Auto.ATACAR/PEGAR, centroGlobal)` (o mouse do headless não anda) e espere. Para as ações segurando, `Input.action_press('attack')`/`action_release`.
- Para o monstro atacar: chame `p1.endInvincible()` (o `p1` nasce invencível por 5 s), ponha o jogador perto de um `Mob` (`jogador.position` e `p1.moveTo(tile)`) e marque `mob.attackedBy = p1` (o revide), ou use um agressivo (o Limo Vermelho, 1008, no 007). Para atacar como o clique: `_irAte(seres.mobs[mob.id], Acao.ATACAR)`. O Verme é lento (2 s por tile e um golpe a cada 1,9 s): espere com prazo. Para morrer e reviver: `p1.takeDamage(99999)` e `sessao.respawn()`.
- Para os drops: troque o `Registry.getMob(classe).drops` (ex.: `[[Item.flecha, 10000]]`, 100%; vale para a classe toda), mate com `mob.takeDamage(p1, 999999)` e espere 0,6 s; os itens ficam no `floorItems` do `Map` do `p1` e, na tela, no `seres.floorItems`. Sem monstro: o `makeItem(...)` dele. Para a vida que volta, desligue os monstros (`set_process(false)` em cada `Mob`), baixe o `p1.hp` e espere 6 s parado.
- Para o warp, mude a `position` do `Jogador` para o centro do tile do warp e espere uns quadros de física. O nó do jogador fica na fringe do mapa: pegue pela variável `jogador` da cena, e não por `$Jogador`.
- Eventos simulados com `Input.parse_input_event` (teclas, `InputEventJoypadMotion`, mouse) chegam às ações e ao picking de física.
- No WSL dá para renderizar de verdade pelo WSLg (`godot --path . --rendering-driver opengl3 --script <captura.gd>` salvando `root.get_texture().get_image()`).

## `testes/testePraiaPorto3d.tscn`: o testePraiaPorto em 3D

- O jogo 2D inteiro (o `testePraiaPorto.tscn`: servidor, NPCs, monstros, combate, conversa, inventário, warps) roda dentro do SubViewport `Mundo2D`, e a cena só mostra em 3D o mapa e os seres dele. Nada do jogo 2D muda.
- **Mapa:** o `TmxMap3D` do mapa atual (a cena `maps/<id>_3d.scn` do `bakeTmx.gd`; `docs/cliente-tmwBr.md`), trocado quando o `tmxPath` do jogo muda (warp para o 007-4).
- **Seres:** o `testes/espelho3d.gd` copia a cada quadro o que o jogo desenha no mapa (os filhos da fringe, com os números de dano, e os nós 2D soltos na cena): cada `TmwSprite`, `Sprite2D`, `ColorRect` e `Label` vira um `Sprite3D`/`Label3D` de pé no pé do ser (o `TmwBeing.foot()`; o jogador e os corpos, `TmwSprite.FOOT_Y` abaixo da origem; o item no chão, a base do ícone), um fio (0,005 tile) à frente dos tiles de pé da fileira dele, esticado √2, com o mesmo quadro, modulate e tinta (o `dye3d.gdshader`); a seleção vira uma elipse no chão. As camadas de um ser ficam 0,001 tile uma à frente da outra, na ordem da árvore, e o texto fica sempre por cima. Não copia o `_draw` de outros nós (a flecha do `TmwMissile`, o círculo da mira).
- **Mundo 2D escondido:** o nó do jogo fica com `visibility_layer` fora da `canvas_cull_mask` do `Mundo2D` (a máscara corta a subárvore inteira), mas continua visível na árvore (o picking e o `is_visible_in_tree` funcionam). A interface dele (os `CanvasLayer`) aparece por cima, na `Tela2D`, e o `Mundo2D` tem o tamanho da janela.
- **Entrada:** tudo vai para o jogo pelo `push_input`, menos o E (`esticarChao`) e a roda fora da interface (zoom do 3D). O mouse em cima de um controle da interface do jogo vai como está; no mapa, vira o mesmo ponto na tela 2D: em cima de um ser, o ponto do sprite 2D com o mesmo pixel (`pontoNoSer`, o raio no plano de pé do ser), senão o chão embaixo dele. A cada quadro, um movimento do mouse é repetido (o mapa anda embaixo dele). Sem `SubViewportContainer`, a cena avisa o `Mundo2D` da entrada e saída do mouse (`notify_mouse_entered`/`exited`): sem isso, o picking de física descarta os eventos.
- Câmera a 45 graus, perspectiva, `fov` 20, à distância `altura da tela / (2·tan(fov/2)·zoom·32)` (~21,3 com 720 px e zoom 3x). A roda muda o zoom (1 a 8).
- **Ver no WSL:** `godot --path . res://testes/testePraiaPorto3d.tscn --resolution 1280x720 --write-movie <pasta>/f.png --fixed-fps 30 --quit-after 40` grava os quadros em PNG (pelo WSLg, com o llvmpipe). No `--headless` a janela é de 64×64 e a câmera fica perto demais (os seres caem fora do `far`). Para testar o clique, chame o `_unhandled_input` da cena com eventos sintéticos depois dela (`process_priority` > 100) e force `_mouseNaJanela(true)` a cada quadro: o mouse real do WSLg fica fora da janela, que avisa a saída.
