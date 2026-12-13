# Cenas de teste

Cada cena roda sozinha (F6 no editor; não há `run/main_scene`). Os comandos gerais do headless estão no `CLAUDE.md`, "Executando".

## `testes/rodarTodos.sh`: as automáticas em paralelo

`bash testes/rodarTodos.sh` roda no headless, ao mesmo tempo, as cenas que saem sozinhas (`testeGodette`, `testePagina`, `testeSalvar`, `testeInventario`, `testeLoja`, `testeMagias`, `testeMobs`, `testeChat`, `testeJogadores`, `testeRedeLocal`, `testeSemServidor` e `testeCliente`, esta também com `--rede`) e mostra, por cena, o tempo e o resumo dela, os avisos de vazamento na saída e se o `git status` mudou (reimportação). Leva o tempo da mais lenta, a `testeCliente` (uns 30 s). Com nomes, roda só as que os contêm (`bash testes/rodarTodos.sh godette mobs`, sem diferenciar maiúsculas). `GODOT=<binário>` troca o executável. Os logs ficam numa pasta temporária, cujo caminho aparece no fim. Sai com 1 se alguma cena falhar, terminar sem o resumo ou tiver um `SCRIPT ERROR` na saída, mesmo com o resumo "ok" (o erro corta a função no meio, e as verificações seguintes não rodam); os primeiros aparecem embaixo dela. Cena nova que sai sozinha entra na lista `TODAS` do script (`cena--argumento` roda a cena com o argumento).

## Erros esperados

Os testes que provocam um erro de propósito (o uso errado que o gdMana recusa) o recolhem com o `ErrosEsperados` (`testes/errosEsperados.gd`): entre o `ErrosEsperados.inicio()` e o `fim(['trecho', ...])`, os erros do `ManaLog` (`docs/gdmana.md`, "Erros") não saem no console nem no depurador, e o `fim` confere se vieram só esses, na ordem (se não, imprime os que vieram). O `fimSo('trecho')` aceita quantos vierem com o trecho (os drops sorteados do Jack-O). O `inicio(true)` cala no console também os do motor e das extensões (o `--> SQL error` do godot-sqlite, na `testeSalvar`), que o depurador do editor ainda mostra. Assim, um `ERROR` ou `WARNING` na saída de uma cena automática é sempre um problema.

## `testes/testeGodette.tscn`: sistema de NPCs

O script embutido (estende `Map`) roda **cenários de simulação** nomeados (`cenarios()`) e termina com um resumo `N cenário(s) ok` ou a lista das falhas. `SO` filtra pelo nome; cenários com player ou NPC invisível são pulados. No headless, sai sozinha ao fim dos cenários, em uns 5 s (saída 0, ou 1 com falhas). Sai **sem** `ObjectDB instances leaked` nem `resources still in use at exit` (ver `CLAUDE.md`).

## `testes/testeDialogo.tscn`: caixa de diálogo

Botão por NPC (o Bibliotecário mostra as páginas), uso do Croconut e cancelamento. Para testá-la no headless, rode um `--script` que chame `Registry.setup(...)`, instancie a cena e acione `box._onAdvanceInput()`/`box._onOptionPressed(i)`.

## `testes/testePagina.tscn`: janela de página

A janela sozinha, sem servidor: um botão por texto em português de `server-data/pages/` (livro, tabela de itens, tutorial), com os links entre eles (`docs/gdmana.md`, "Páginas"). `-- <página>` já abre nela. No headless, confere o conversor e a janela e sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1); o aviso `imagem não encontrada: outra:1` é do próprio teste.

## `testes/testeVilaPescadores.tscn`: NPCs do TMW-BR com interface

Instancia o mapa `vilaPescadores.tscn` com o jogador `p1` dentro dele, um botão por NPC, botões para dar GP/itens de quest, pular as esperas e zerar o jogador, e o inventário e as quests à direita. Os itens aparecem como no cliente, com o ícone e o nome do `items.xml` e a descrição na dica. Sem mapa para andar, o botão de cada NPC põe o `p1` no tile dele antes de falar (senão o `talkNpc` recusa por estar longe).

## `testes/testeRede.tscn`: rede

Servidor e cliente ENet em `127.0.0.1:6901`, a mesma cena nos dois lados, porque as RPCs precisam do mesmo `NodePath`.

- O servidor tem o botão "Avisar a todos". O cliente mostra o ping, as barras do jogador e o inventário (o clique equipa ou usa, o botão direito larga).
- O papel vem dos argumentos depois de `--`: `--servidor` (instancia o `testeRedeMapa.tscn` com os NPCs; `--sair-vazio` fecha quando o último jogador sai), `--cliente` ou `--porta=N`. Sem argumento, a cena mostra botões (headless = servidor).
- No editor: *Depurar > Personalizar Instâncias de Execução*, 2 instâncias.
- No WSL: `godot --headless --path . res://testes/testeRede.tscn -- --servidor --sair-vazio &` e um cliente `--script` que instancia a cena (com `-- --cliente`), espera o `ready` e dirige a `DialogBox` como no `testeDialogo`.
- Rode os dois no mesmo lado (Windows ou WSL): o WSL2 não repassa UDP do `localhost`.

## `testes/testeRedePraia.tscn`: jogar pela rede

O servidor tem os mapas 007 e 007-4, e cada cliente é um `TmwClient` completo: dá para andar, conversar, lutar, comprar e ver os outros jogadores. Cada um que entra é um personagem novo de nível 25, na frente do hospital, e nada é salvo.

- Os papéis e as instâncias são como na `testeRede`, na porta 6902. `--endereco=IP` conecta num servidor de outro computador da rede local.
- Para ver os outros, abra 3 instâncias: uma `--servidor` e duas `--cliente`.
- O chat ainda não vai pela rede (`docs/rede.md`).

## `testes/testeRedeLocal.tscn`: a rede num processo só

Instancia a `testeRede` como servidor e como cliente, cada uma com o próprio `SceneMultiplayer` (`SceneTree.set_multiplayer`), na porta 6931. Confere a fila do `NetModule` (uma RPC por quadro, na ordem), as mensagens inválidas e as desconhecidas, uma conversa e uma página pela `DialogBox`, o `NetSystem` (a entrada, o ping, os avisos, as recusas por versão, pelo jogo e por prazo) e a queda do cliente. Do `NetState`, confere que a sessão do cliente fica igual à do servidor depois de cada mudança, a ordem dos avisos, cada pedido, os pedidos sem sentido e a troca de sessão. Do `NetWorld`, confere que o cliente vê o mesmo que outro jogador sem rede no mesmo mapa (o mapa inteiro, a ordem dos avisos e os outros jogadores), a troca de mapa com o cliente ainda andando no antigo, as mensagens malformadas e o mapa que chega antes do estado. Rode com `godot --headless --path . res://testes/testeRedeLocal.tscn`: sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1).

## `testes/testeSalvar.tscn`: salvar e carregar

Salva um jogador pelo `TextPlayerStore` em `user://teste-salvar/`, mostra o arquivo, carrega os dados num jogador novo e compara campo a campo. Antes, confere o `setSkill`/`getSkillLv` e o sinal `skillChanged`, o texto da quest, a aparência e as variáveis do jogador (`setLook`, `setVar` com tipo, limites e escopo, o `varChanged` e o `lookChanged` da `LocalSession`) e os efeitos (`scStart`/`scEnd`, o valor menor recusado, o fim pelo tempo e os sinais); depois, que o efeito volta com o tempo que faltava e que a morte acaba com ele. Confere também a linha do fim e o `.bak` (o `.cfg` que parou no meio carrega dele), o personagem novo, os dois nomes que dão o mesmo arquivo e os dados de uma versão futura (`docs/gdmana.md`, "Salvar e carregar"). Depois, o mesmo jogador no `SqlitePlayerStore` (`user://teste-salvar/players.db`, apagado a cada vez), carregado por outra conexão, e a transação do `saveMany`: um gatilho no banco recusa o jogador `Falha`, e o outro jogador do mesmo `saveMany` não muda. Sem a extensão (`docs/ferramentas.md`, "installSqlite"), essa parte aparece como `pulado`. Rode com `godot --headless --path . res://testes/testeSalvar.tscn`: sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1). O arquivo do jogador fica na pasta para ser aberto.

## `testes/testeInventario.tscn`: limite do inventário

Carrega o 007 (`praiaPorto.tscn`) com dois jogadores sem cliente e confere o limite do inventário (`docs/gdmana.md`, "Limite do inventário"): o máximo da pilha (o padrão e o do gold), os espaços (poucos, mudando a configuração na hora), o gold (moeda) que não ocupa espaço, o `checkItems`/`changeItems`, o inventário além do limite, o item dado que não cabe e cai no chão, o pegar do chão (`INV_FULL` e `DROP_STEAL`) e o que não se larga (a moeda e o `NO_DROP`). Rode com `godot --headless --path . res://testes/testeInventario.tscn`: sai sozinha em menos de 1 s, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1).

## `testes/testeLoja.tscn`: loja de NPC

Carrega o 007 (`praiaPorto.tscn`) com um jogador sem tela, ligado a uma `LocalSession`, e confere a loja do Nestor pela sessão (`docs/gdmana.md`, "Lojas"): abrir (a lista, o preço `-1`, a ordem, o que ela paga), comprar (sem dinheiro, com, o que ela não vende, quantidade 0, tudo ou nada, sem espaço), vender (o que tem, mais do que tem, a moeda, o equipado e o resto da pilha dele, vários, as moedas de cassino, o `NO_SELL`) e fechar (o `closeShop`, andar para longe, o warp, o NPC desligado, a morte). Depois carrega o 007-4 (`vilaPescadores.tscn`) e abre as três lojas dele (Lady, Mina e Ravino), compra um item de cada e confere que todo item à venda tem o que o cliente mostra: a entrada no `items.xml`, o ícone e, no equipamento, o sprite e as imagens dele no `client-data`. Confere também que os números do `items.xml` são os do `items.tsv`, em todos os itens (`docs/dados.md`). Antes do 007-4, soma tabelas de teste ao `shops.tsv` e confere: as linhas com erro (key repetida, `-N` sem taxa), as linhas sem condição e as das condições, o `price` e o `sell` vazios, o `sell` `-N` e `0`, o item repetido (a posição da primeira linha, a última inteira), as condições em função (o `refresh`), a loja em maçãs com taxa (o `-1` convertido, os itens comuns pela taxa) e a sem taxa (não compra), e a moeda de uma tabela, que as outras lojas só compram com o `sell`. No 007-4, abre pela Lady uma loja com a condição numa função e confere que a compra e a venda com a condição mudada são recusadas e a loja nova vai ao cliente. Rode com `godot --headless --path . res://testes/testeLoja.tscn`: sai sozinha em menos de 1 s, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1).

## `testes/testeMagias.tscn`: magias

Confere as magias do `skillCasts.tsv` (`docs/gdmana.md`, "Magias") e o `maxLevel` do `skills.tsv` (o `setSkill` acima dele e a magia que pede mais) o `requires` (o `skillTree`, numa tabela de mentira) e o `stats` (o `readStats` e o `skillStatsAt`, com o nível, o `canLearnSkill` pelo próximo nível, o `dropUnmetSkills` que baixa o nível, o `resetStatus` que desativa as skills e os links Ativar e Subir do Grimorium Verde, pelo `simulateItem`), sem mapa de verdade: as 7 de classe e o `#versi` lidas, o `byWord`/`find`, as fórmulas pelo nível da skill (mana, recarga e alcance), cada motivo do `checkCast` (sem skill, sem os atributos, sem grimório, sem componente, sem mana, preso), o lançamento do `#lum` (pela skill `lum`, os atributos do nível 3, no próprio druida e em outro pelo nome, o alcance, a recarga, o gasto, o morto) e do `#versi` (o `spellFailed`, o monstro pelo nome, o mais perto, pelo id, o morto, o nome de jogador, o alcance pelo nível e o `monTransform` com o tempo e o limite de vida do nível), do `#flame` (no lançador, e o `injure` que ainda não existe), a lista que vai ao cliente (o `spellList` e o `spellsChanged`) e os erros de cada coluna no `read`. Rode com `godot --headless --path . res://testes/testeMagias.tscn`: sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1).

## `testes/testeMobs.tscn`: monstros dos scripts

Carrega o 007 (`praiaPorto.tscn`) com dois jogadores sem cliente e confere, sem tela: o evento de morte do `Mob007` (o bilhete do Verme guloso, as abelhas de cada colmeia), os Pontos de Monstro (o mínimo e o máximo) e as contagens do `mobsQuest.tsv`, o `monster`/`areaMonster`/`killMonster`/`mobCount` (`docs/combate.md`, "Monstros nos scripts"), o Elixir da Sabedoria (a exp em dobro até acabar e o aviso; `docs/combate.md`, "Recompensa"), as cartolas do Miraj (sem caixa, as falas do `npcTalk`, o coelho e o rato que pulam e o prêmio) a Verônica (um prêmio na narração, vários numa página, todos de uma vez) a forma de monstro (`monTransform`: os da mesma classe não procuram, e o limite de vida, o tempo e a morte a acabam) e os servos (`summon`: em volta do dono, o `master` no `mobList`, intocáveis, o alvo do dono e quem o ataca, o golpe em nome do dono, uma luta de verdade com a exp para o dono, a volta para perto dele, o fim pelo tempo e pela morte do dono, o `spawn` do effect e o `summon` do `useScript`, e os ovos de monstro: sem o Vinculum, o companheiro sem tempo, guardar, a troca, dois no Vinculum 2, o warp que leva os servos, o passo do dono, a leitura do `mobsDruida.tsv` (as linhas com erro, a coluna vazia que não evolui), o nível pela exp da espécie (a parte do dano, os 10% do dono, o limite), o status que cresce (a vida, o ataque e a destreza) e a página do Larne com os ovos, que os chama e guarda; `docs/combate.md`, "Servos"). Rode com `godot --headless --path . res://testes/testeMobs.tscn`: leva uns 5 s (a espera da cartola) e sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1).

## `testes/testeCliente.tscn`: o cliente jogado por um roteiro

Abre a `testePraiaPorto` num `SubViewport` e joga com eventos de mouse e de teclado (`push_input`): andar, conversar, mira, ataque, automático, itens no chão, inventário, a loja do Nestor, avisos, atributos, as magias (pelos atalhos, com a forma de monstro na tela e os avisos de quando não saem), a janela de skills (a lista, os números na dica, o clique, arrastar até a barra, o `#versi` no monstro selecionado), a barra de atalhos (as teclas, o direcional e o LT do controle, arrastar, a recarga e o efeito), morte, reviver e warp. Rode com `godot --headless --path . res://testes/testeCliente.tscn`: leva uns 50 s e sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1). Rode depois de mexer no cliente ou no que ele recebe do servidor. Com `-- --rede`, o mesmo roteiro joga pela rede.

- **Não chama as funções da cena:** confere o `p1` e o que está na tela. Os textos são conferidos em português (ela troca o idioma para `pt_BR`). Do cliente, só usa o `map`, o `player` e os nós pelo nome (`StatusBars`, `Inventory`, `Shop`, `Stats`, `DeathNotice`, `MobPanel` e `AutoNotice`). Assim, ela continua valendo quando o código muda de lugar.
- **Por que o `SubViewport`:** nele, a posição do mouse é a do último evento empurrado, então o clique e o picking funcionam no headless (com `notify_mouse_entered()`). Para o botão segurado, o evento vai também para o `Input` (`parse_input_event` e `flush_buffered_events`).
- Os monstros do mapa ficam parados, e os do `CAMPO` saem, para um não se meter na vez do outro.

## `testes/testeChat.tscn`: o chat do servidor

Quatro jogadores em dois mapas: quem lê cada canal, a magia pela palavra, o anti-flood e o que é recusado (`docs/gdmana.md`, "Chat"). Sai sozinha. A janela do chat é conferida na `testeSemServidor`.

## `testes/testeJogadores.tscn`: os outros jogadores

O Ivo, com um `TmwClient`, vê a Bia, que só existe no servidor: entrar, andar, se vestir, sentar, lutar (com a adaga e com o arco), a forma de monstro, morrer, o warp e sair do jogo. Confere também o que a Bia recebe do Ivo. No headless, sai sozinha, em uns 20 s. No editor (F6), depois do roteiro a Bia fica passeando, sentando e trocando de cabelo, e dá para andar com o Ivo ao lado dela.

## `testes/testeSemServidor.tscn`: o cliente sem o servidor

O `TmwClient` com uma `SessaoFalsa`, que faz de servidor: mexe no mini mapa, anda, conversa (com uma página), ataca, ignora um monstro, confere as estimativas do `TmwMobMemory` (salvas em `user://teste-monstros.cfg`, apagado no fim), confere as teclas F e as opções (cada tamanho com tudo na tela, sem uma janela em cima da outra; salvas em `user://teste-opcoes.cfg`, apagado no fim), pega um item, compra e vende numa loja, sobe um atributo, morre, revive, troca de mapa e abre outro cliente, com as janelas lembradas (`user://teste-janelas.cfg`, também apagado). Sai sozinha, com `N verificação(ões) ok` (saída 0) ou as falhas (saída 1), em uns 30 s. É também o exemplo de uma `PlayerSession`.

- **Num projeto só com o cliente** (a prova de que ele não depende do servidor): copie para uma pasta vazia o `addons/manaGlade/`, o `addons/gdMana/shared/` e o `client/`, o `testes/testeSemServidor.*`, o `locale/pt_BR.po` e o `client-data/`; num `project.godot` novo, só as seções `[input]`, `[internationalization]` (com o `.po`) e `[managlade]` (o `data/root`) daqui. Rode `--import` e a cena. O `client-data/` também pode ficar fora do projeto, com o caminho absoluto no `data/root`.

## `testes/testePraiaPorto.tscn`: mapa do TMW-BR

O cliente do Mana GlaDe (o nó `Cliente`; os controles, o mapa e a troca estão em `docs/cliente-tmwBr.md`, "O controle" e "O cliente") com o servidor no mesmo processo. O combate e os monstros estão em `docs/combate.md`.

- **Servidor:** o nó `Servidor`, com os mapas `007` (`praiaPorto.tscn` do `server-data/npcsTmwBr`, com o `p1`) e `007-4` (`vilaPescadores.tscn`), ligados pelos warps. O cliente só recebe a `LocalSession` do `p1` (`docs/gdmana.md`, "A sessão do jogador"). Com `-- --rede`, recebe uma `NetSession`, ligada ao `p1` pela rede dentro do mesmo processo (`testes/redeNoProcesso.gd`). O ponto de retorno do `p1` é o hospital (`saveMap` `007-4`).
- **Personagens:** o `p1` é um dos `PERSONAGENS`, escolhido pelo `personagem` (export) ou por `-- --personagem=noob`, `25` ou `50` (tem a preferência):
  - **Noob** (nível 1): os atributos em 1 e os 48 pontos do nível 1 para gastar (o que leva todos a 5, a soma 30 do personagem novo do TMW-BR), com roupa, adaga e 50 gp.
  - **Aventureiro** (nível 25): força 20, agilidade 20, vitalidade 15 e destreza 15, com 46 pontos sobrando, roupas de algodão e a adaga.
  - **Veterano** (nível 50): força 25, agilidade 40, vitalidade 30, inteligência 20, destreza 45 e sorte 10, com 3 pontos sobrando, e os itens para testar o equipamento: um de cada posição, a Setzer e o Escudo de Aço da espada da rocha (pedem o nível 50), a saia, que o `p1` masculino não veste, e o Arco da Floresta com flechas e flechas de ferro. É druida, com a skill `lum` 3 (e a INT e a VIT que ela pede) e o Grimorium Verde, para o `#lum`. É o da `testeCliente`.

  Os três têm a skill `trades` (sem ela, o jogador está preso e as magias não saem), a do personagem novo (o `start` do `skills.tsv`, `docs/dados.md`), e as outras vêm da cena. O save de antes delas não as tem (use `-- --novo`, ou ponha `2=1` no `[skills]` do save).

  Os atributos partem do `resetStatus` (todos em 1, com os pontos do `statpoint.txt`) e sobem pagando o custo do `statusUp`, e a vida e a mana começam cheias.
- **Caçador de Testes** (`testes/npcTesteCacas.gd`, o nó `testeCacas` no `007`, três tiles à direita do início do `p1`): testa o `mobsQuest.tsv` sem jogar as cadeias das quests. O menu lista cada linha da tabela, com o contador e um `*` se a quest está num dos estados que contam. Escolhida uma linha, ele põe a quest no primeiro estado da coluna `state` e o contador em 0 ou faltando 1 (para ver o aviso do fim), ou tira a quest (estado 0). Ele também registra no Igor, mostra os Pontos de Monstro e zera os atributos (`resetStatus`), dizendo as skills que baixaram ou se desativaram (ex.: o `lum`, que pede INT 10 e VIT 20 no nível 1). Só existe nesta cena, e não no `praiaPorto.tscn`.
- **Larne** (`server-data/npcs/larneSimples.gd`, o nó `larne` no `007`, em (70,24), quatro tiles à esquerda do Caçador): o Mestre dos Druidas do TMW-BR numa versão simples, que dá o Grimorium Verde sem pedir nada, e com ele a classe druida (para os testes). Depois, mostra os ovos de companheiro do jogador (`docs/combate.md`, "Servos"). O livro (`ITEM_GrimoriumVerde`) é uma página (`grimoriumVerde.*.md`) com as skills do druida (`Registry.skillTree`: o ícone, o nível de quem lê, de qual dependem, os atributos que o próximo nível pede e o link para ativar ou subir, que aparece quando o `canLearnSkill` deixa) e todas as magias delas (efeito e, nas que quem lê já lança, mana, alcance e recarga). O sprite é o 322 (o eremita de verde), porque o do original (574) está no `npcs-br2.xml`, que não veio para o `client-data`. Só existe nesta cena.
- **Do teste:** o nome do mapa, o arquivo e se veio da cena montada, na aba Depurador do chat (F12), a cada mapa. Quem não tem atalhos salvos começa com o croconut no 1 e o `#lum` no E (sem o `salvar`, a barra também não é gravada). Para o `#versi`, o Veterano ativa a skill `versipellis` no Grimorium Verde e arrasta a magia da janela de skills (F5) para a barra. Vão para o console o motivo de uma magia não sair (que também aparece na tela), o começo e o fim da forma, em que o jogador aparece como o monstro.
- **Salvar:** cada personagem é salvo pelo `TextPlayerStore` em `user://players/<nome>.cfg` (no WSL, `~/.local/share/godot/app_userdata/gdMana - Mana GlaDe/players/`) ao abrir, a cada 10 s, ao trocar de mapa, ao fim de cada conversa e ao fechar. Com o save, ele volta de onde parou (o mapa, o tile, a vida, os atributos, os itens, as quests), e os itens iniciais não se repetem. `-- --novo` ignora o save do personagem escolhido e começa de novo (o save novo substitui o antigo); apagar o arquivo também. Save que não carrega desliga o salvamento, para não ser apagado. O `salvar` (export) desliga tudo, também os arquivos do cliente: a `testeCliente` desliga, porque o roteiro conta com o Veterano novo (`docs/gdmana.md`, "Salvar e carregar").
- **Dados de outra pasta:** `-- --dados=<pasta>` troca o `TmwData.root` (vale também na `testePraiaPorto3d`). Ex.: `godot --path . res://testes/testePraiaPorto.tscn -- --dados=$HOME/.local/src/themanaworld-br/tmwdata`. No editor, em *Depurar > Personalizar Instâncias de Execução*.
- `medirTroca` (export, ligado): mostra no console o tempo da carga do mapa, por partes (mapa, seres), e o tempo até o fim do primeiro quadro desenhado com o mapa novo (`RenderingServer.frame_post_draw`; no headless, sem renderização, essa linha não aparece). Para comparar com o mapa montado na hora, desligue o `useScenes` do `Cliente`.

### Vazamento na saída (bug da Godot)

Uma cena pode sair com centenas de `ObjectDB instances leaked` e `resources still in use` sem nenhum ciclo de referências nosso. Vazam os scripts do gdMana e os dados presos nos `static var` deles; nenhum nó vaza.

- **Causa:** a limpeza da saída (`GDScriptLanguage::finish`, `modules/gdscript/gdscript.cpp:2228` da 4.7.2) percorre a lista dos scripts, guardando só o atual. Se soltar um deles libera a classe base, e ela é a próxima da lista, a varredura para ali e o resto vaza. Aqui, era a `TmwBeing` logo depois de uma filha (`TmwMob`, `TmwNpc`), o que depende da ordem em que os tipos aparecem no script da cena.
- **Reprodução mínima:** uma cena com um `Node` e o script `extends Node`, `var b: TmwBeing`, `var c: TmwMob` (com as linhas trocadas, não vaza).
- **Contorno:** a `TmwBeing` cita uma filha (`var _leakGuard: TmwMob`, nunca usada). O ciclo a mantém viva até a vez dela na lista, quando a própria Godot o desfaz. Um `static var` que guarda a própria classe também resolve, mas deixa ela mesma vazar.
- **Se voltar:** procure outra classe base que só as filhas seguram, e faça o mesmo.

### Testar no headless

- Chame os comandos do `cliente.control` (`docs/cliente-tmwBr.md`, "Para quem usa"; o mouse do headless não anda) e espere. Para as ações segurando, `Input.action_press('attack')`/`action_release`.
- Para o monstro atacar: chame `p1.endInvincible()` (o `p1` nasce invencível por 5 s), ponha o jogador perto de um `Mob` (`cliente.player.position` e `p1.moveTo(tile)`) e marque `mob.attackedBy = p1` (o revide), ou use um agressivo (o Limo Vermelho, 1008, no 007). Para atacar como o clique: `control.goTo(world.mobs[mob.id], TmwControl.Action.ATTACK)`. O Verme é lento (2 s por tile e um golpe a cada 1,9 s): espere com prazo. Para morrer e reviver: `p1.takeDamage(99999)` e `cliente.session.respawn()`.
- Para os drops: troque o `Registry.getMob(classe).drops` (ex.: `[[Item.flecha, 10000]]`, 100%; vale para a classe toda), mate com `mob.takeDamage(p1, 999999)` e espere 0,6 s; os itens ficam no `floorItems` do `Map` do `p1` e, na tela, no `cliente.world.floorItems`. Sem monstro: o `makeItem(...)` dele. Para a vida que volta, desligue os monstros (`set_process(false)` em cada `Mob`), baixe o `p1.hp` e espere 6 s parado.
- Para o warp, mude a `position` do `cliente.player` para o centro do tile do warp e espere uns quadros de física. O nó do jogador fica na fringe do mapa: pegue pela variável, e não pelo caminho `Player`.
- Eventos simulados com `Input.parse_input_event` (teclas, `InputEventJoypadMotion`, mouse) chegam às ações e ao picking de física.
- No WSL dá para renderizar de verdade pelo WSLg (`godot --path . --rendering-driver opengl3 --script <captura.gd>` salvando `root.get_texture().get_image()`).

## `testes/testePraiaPorto3d.tscn`: o testePraiaPorto em 3D

- O jogo 2D inteiro (o `testePraiaPorto.tscn`: servidor, NPCs, monstros, combate, conversa, inventário, warps) roda dentro do SubViewport `Mundo2D`, e a cena só mostra em 3D o mapa e os seres dele. Nada do jogo 2D muda.
- **Mapa:** o `TmxMap3D` do mapa atual (a cena `maps/<id>_3d.scn` do `bakeTmx.gd`; `docs/cliente-tmwBr.md`), trocado quando o `tmxPath` do jogo muda (warp para o 007-4).
- **Seres:** o `testes/espelho3d.gd` copia a cada quadro o que o jogo desenha no mapa (os filhos da fringe, com os números de dano): cada `TmwSprite`, `Sprite2D`, `ColorRect` e `Label` vira um `Sprite3D`/`Label3D` de pé no pé do ser (o `TmwBeing.foot()`; o jogador e os corpos, `TmwSprite.FOOT_Y` abaixo da origem; o item no chão, a base do ícone), um fio (0,005 tile) à frente dos tiles de pé da fileira dele, esticado √2, com o mesmo quadro, modulate e tinta (o `dye3d.gdshader`); a seleção vira uma elipse no chão. As camadas de um ser ficam 0,001 tile uma à frente da outra, na ordem da árvore, e o texto fica sempre por cima. Não copia o `_draw` de outros nós (a flecha do `TmwMissile`, o círculo da mira).
- **Mundo 2D escondido:** o nó do jogo fica com `visibility_layer` fora da `canvas_cull_mask` do `Mundo2D` (a máscara corta a subárvore inteira), mas continua visível na árvore (o picking e o `is_visible_in_tree` funcionam). A interface dele (os `CanvasLayer`) aparece por cima, na `Tela2D`, e o `Mundo2D` tem o tamanho da janela.
- **Entrada:** tudo vai para o jogo pelo `push_input`, menos o E (`esticarChao`), o + e o - e a roda fora da interface (zoom do 3D). O mouse em cima de um controle da interface do jogo vai como está; no mapa, vira o mesmo ponto na tela 2D: em cima de um ser, o ponto do sprite 2D com o mesmo pixel (`pontoNoSer`, o raio no plano de pé do ser), senão o chão embaixo dele. A cada quadro, um movimento do mouse é repetido (o mapa anda embaixo dele). Sem `SubViewportContainer`, a cena avisa o `Mundo2D` da entrada e saída do mouse (`notify_mouse_entered`/`exited`): sem isso, o picking de física descarta os eventos.
- Câmera a 45 graus, perspectiva, `fov` 10, à distância `altura da tela / (2·tan(fov/2)·zoom·32)` (~64,3 com 720 px e zoom 2x). A roda, o + e o - mudam o zoom (1 a 8).
- **Ver no WSL:** `godot --path . res://testes/testePraiaPorto3d.tscn --resolution 1280x720 --write-movie <pasta>/f.png --fixed-fps 30 --quit-after 40` grava os quadros em PNG (pelo WSLg, com o llvmpipe). No `--headless` a janela é de 64×64 e a câmera fica perto demais (os seres caem fora do `far`). Para testar o clique, chame o `_unhandled_input` da cena com eventos sintéticos depois dela (`process_priority` > 100) e force `_mouseNaJanela(true)` a cada quadro: o mouse real do WSLg fica fora da janela, que avisa a saída.
