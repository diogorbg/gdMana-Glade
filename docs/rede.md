# Rede por módulos

Plano da rede do gdMana (`docs/planejamento.md`): agrupar por quadro, isolar falhas e aceitar versões diferentes de cliente e servidor. Hoje vão pela rede a entrada (`NetSystem`), o estado do jogador (`NetState`), o mapa (`NetWorld`) e o chat (`NetChat`), os quatro abaixo, e a conversa (`NetDialog`; `docs/gdmana.md`, "Canal de diálogo e caixa"), cada um num nó para todos os jogadores, sobre o `NetModule`. Para jogar: `testes/testeRedePraia.tscn`. Testes: `testes/testeRede.tscn` e `testeRedeLocal.tscn`.

## Por quê

Cada `rpc_id` vira um pacote UDP na hora (o `put_packet` do ENet sempre chama `flush()`). O MD5 do `@rpc` (só os **nomes** das funções) recusa cliente e servidor com funções diferentes, mas não pega argumentos mudados. O tmwa agrupa de graça (o `mes` só escreve no buffer da sessão, e o laço principal manda tudo num `send()`), mas vai tudo num TCP só: um pacote perdido trava o jogo inteiro.

## Cada módulo tem uma fila e uma "via"

Os módulos são conversa, chat, estado, movimento etc. (tabela abaixo). A fila é do módulo, por peer, e sai no fim do quadro (`call_deferred`). Fim do quadro, e não "até o `await`": senão uma fala antes de um `sleep()` só sairia depois dele. É o `NetModule.post()`.

A via é por onde a fila sai: um canal do ENet, uma conexão WebSocket própria ou um processo separado. O módulo não sabe qual é, como o NPC não sabe qual `DialogChannel` usa. Começa com tudo em canais do ENet; depois dá para tirar o chat para um processo próprio sem mexer no resto.

## Três tipos de falha, três isolamentos

- **Ordem** (um pacote `reliable` perdido segura os seguintes): os **canais do ENet** isolam, porque a ordem e o reenvio valem por canal. São até 255 canais, e a Godot reserva 2. Os nossos vão no `create_server(porta, maxClients, maxChannels)`/`create_client` e no `@rpc(..., canal)`.
- **Banda** (um módulo enche a conexão): os canais **não** isolam, porque o controle de envio do ENet (`packetThrottle`, `windowSize`) é da conexão. Isola a aplicação: orçamento de bytes por tick e por módulo, prioridade (movimento e conversa antes do chat), tamanho máximo na entrada, anti-flood por jogador (antes de virar uma cópia para cada jogador) e descarte das mais velhas onde perder é aceitável (chat global sim, fala de NPC nunca).
- **Lógica** (CPU, bug, o módulo caiu): só com conexão ou processo separado, como o tmwa (login, personagens e mapa são servidores diferentes). Na Godot, `SceneTree.set_multiplayer(api, caminho)` dá a um ramo da árvore uma conexão própria (ex.: um nó `chat` ligado a um processo de chat).

| Módulo | Entrega | Canal | Proteção |
|---|---|---|---|
| Sistema (entrada, versão, ping, avisos; `NetSystem`) | reliable | 1 | pequeno e raro, sempre primeiro |
| Conversa com NPC (`NetDialog`) | reliable | 2 | sem descarte (já é pouco tráfego) |
| Estado (itens, vida, exp, loja) e os pedidos do jogador (`NetState`) | reliable | 3 | junta as mudanças do mesmo quadro |
| Chat (`NetChat`) | reliable | 4 | tamanho máximo, anti-flood, limite e descarte do `#world` |
| Efeitos (emotes e o que for só enfeite; ainda não há) | unreliable | 5 | perder não importa |
| Movimento (o mapa, os seres, por onde andam e os golpes; `NetWorld`) | reliable; os golpes, unreliable_ordered | 6 | junta os passos do mesmo quadro e só vai a quem está perto (`docs/gdmana.md`, "A área de interesse") |
| Arquivos grandes (mapas, sprites, atualizações) | HTTP | fora do jogo | como a URL de updates do `0x0063` do tmwa |

## Mensagens e versão

- Uma RPC por sentido e por módulo: `_fromServer(messages)` e `_fromClient(messages)`, com `messages = [[tipo, dados...], ...]`. Com as RPCs fixas, o MD5 não muda, e a conferência passa a ser nossa.
- **Tabela de tipos nossa**, como os números de pacote do tmwa: cada módulo tem um enum por sentido (`NetDialog.ToClient` e `ToServer`) e os tipos dos campos de cada mensagem. O `NetModule.isValid()` (no servidor, pelo `received()`) confere a mensagem antes de ela ser lida. Tipo desconhecido e mensagem malformada são ignorados sem perder o resto do lote, e os campos a mais no fim também.
- **`NetModule.PROTOCOL_VERSION`** (como o `0x7530`/`0x7531` do tmwa): o cliente a manda ao entrar, e o servidor recusa a diferente. Só sobe numa mudança incompatível: tipo novo e campo novo no fim não pedem.

## O que o cliente pode mandar

Um cliente alterado manda o que quiser, quantas vezes quiser. O `NetModule.received()`, por onde passa toda RPC do cliente, limita cada peer em cada módulo. São saldos de tempo, como o do passo (`docs/gdmana.md`, "O servidor confere cada passo"): depois de uma conexão engasgada, os pedidos de alguns segundos chegam juntos, e um intervalo seco perderia os de quem joga direito.

| Limite | Quanto | Quem passa |
|---|---|---|
| Pedidos de cada tipo | um a cada `REQUEST_INTERVAL` (100 ms), com até `REQUEST_CREDIT` (3 s) deles de uma vez | o pedido é ignorado, sem aviso |
| Dados (o tamanho da RPC decodificada, mais `RPC_BYTES`) | `BYTES_PER_SECOND` (8 KB/s), com até `BYTES_MAX` (32 KB) de uma vez | é desconectado, com um aviso no servidor |

- **Outro intervalo** para um tipo: a tabela `_INTERVALS` do módulo. Falar com o NPC é a cada 500 ms, o movimento e as respostas da conversa, a cada 50 ms, e o `ARRIVED` não tem limite (0), porque sem ele o jogador não anda mais.
- **Os dados limitam também a quantidade**, e o maior lote: nenhum cliente de verdade chega perto, então quem passa não é um.
- **Do desconectado**, o que ainda chega é ignorado, e nada mais vai para ele. Se ele não confirma a saída, o jogador só sai do mapa quando o ENet desiste (até 30 s), como numa queda.
- **O `SceneMultiplayer.server_relay` fica desligado** (o `_ready` do `NetSystem`, nos dois lados): ligado, o padrão da Godot, cada cliente sabe o id dos outros e manda pacotes a eles pelo servidor. O nó precisa estar na cena antes da conexão.
- **O que fica de fora:** a Godot remonta e decodifica o pacote (o ENet aceita até 32 MB, e o GDScript não muda isso) antes de o `NetModule` ver o tamanho. O que ela mesma recusa (RPC inexistente, argumentos errados) e as `@rpc` do jogo fora dos módulos também não contam.

## A entrada

É do `NetSystem`:

1. O cliente conecta e manda `enter(locale)`, com a versão.
2. Versão diferente: o servidor recusa sozinho. Igual: emite `entryRequested(peer, locale)`, uma vez por conexão, e o jogo responde com `accept(peer, nome)` ou `refuse(peer, motivo)`, na hora ou depois (ex.: ler o banco). O `accept` devolve `false` se o jogador caiu nesse meio-tempo.
3. No cliente, vem o `accepted(nome)` ou o `refused(razão, detalhe)`. Na recusa, quem desconecta é o cliente, para o motivo não se perder.

- Quem conecta e não entra em `entryTimeout` (10 s), ou é recusado e não sai, é desconectado.
- `ENTER` e `REFUSED` só ganham campos no fim, mesmo numa versão nova: é por eles que versões diferentes se entendem.
- A ordem só vale dentro de um canal: uma mensagem de outro módulo pode chegar antes do `accepted`.
- Depois da entrada: `notice(texto)` avisa a todos (o aviso a um jogador só é o `messaged` da `PlayerSession`), e o cliente mede o ping a cada 5 s (`latencyMeasured`).

Ainda sem conta nem senha (`docs/planejamento.md`, o servidor de verdade).

## O estado do jogador

O `NetState` leva uma `PlayerSession` inteira de um lado ao outro (`docs/gdmana.md`, "A sessão do jogador"): o que ela avisa no servidor, a cópia do cliente avisa também.

- **Servidor:** `state.register(peer, LocalSession.new(p), world, NetChannel.new(dialog, peer))`, junto com o `accept`. Quem confere os pedidos é a `LocalSession`. Na saída, `unregister(peer)`, antes do `queue_free()` do jogador.
- **Cliente:** depois do `accepted`, `NetSession.new(state, dialog, world, chat)`, que se entrega ao cliente como qualquer sessão. O `enter()` dela pede o estado, e tudo vem numa mensagem só (`ENTERED`); depois, só o que muda. Antes disso, os outros pedidos não valem.
- **O mesmo valor mudado várias vezes no quadro sai uma vez** (`NetModule.postState`), como a vida e os itens. A troca não passa por cima de um aviso: o `DIED` chega com a vida em 0, mesmo se o jogador reviveu no mesmo quadro.
- **O `moveTo` vai aqui**, e não no Movimento: precisa chegar (um tile perdido é um warp que não dispara) e na ordem dos outros pedidos (andar até o NPC e falar com ele).
- **O `reportMotion` também** (`MOTION`), depois do `moveTo` do mesmo quadro: o servidor confere o ponto contra o tile.

## O mapa e o movimento

O `NetWorld` leva o `WorldChannel` (`docs/gdmana.md`, "O que o cliente vê"): cada `show...` chamado no servidor é chamado também no cliente.

- **Servidor:** o jogador vê pelo `NetWorldChannel.new(netWorld, peer)`, que é o `world` do `state.register` (acima).
- **Cliente:** a `NetSession` entrega o que chega ao `world` do `enter()` (o `WorldView`), e só depois do `ENTERED`: os canais são diferentes, e o mapa pode chegar antes. Até lá, o `NetWorld` o guarda.
- **O movimento é reliable**, e não uma foto por tick: o que vai é a mudança (o movimento do jogador, `PLAYER_MOTION`, ou só o tile dele, `PLAYER_MOVE`; o caminho do monstro). Perdida a última, o ser ficaria no lugar errado até andar de novo. Foto com perda só compensa quando o servidor mandar posições o tempo todo.
- **Os golpes podem se perder** (a vida e a morte vêm à parte), mas não chegar fora da ordem: vão no mesmo canal, e o ENet descarta o golpe que chega depois do que saiu depois dele. O quadro que tem golpes e outra coisa vai inteiro reliable, para o golpe que mata não chegar depois da morte.
- **Os dicionários do `Map` vão só com os valores**, na ordem das tabelas `NPC`, `MOB`, `FLOOR_ITEM` e `PLAYER` do `NetWorld`. Campo novo no `npcList()` e nos outros precisa entrar no fim da tabela, senão não chega.
- **A chegada (`ARRIVED`):** o cliente leva um tempo para saber do warp, e os tiles que manda até lá são do mapa antigo. O servidor ignora o `moveTo` e o `reportMotion` até o cliente dizer que recebeu o mapa (o `LoadEndAck` do eAthena). Com o passo recusado (`FIX_POS`, o `showFixPos`), é igual: os tiles a caminho partem de onde o jogador não está. A resposta vai pelo `NetState`, na ordem dos `moveTo`.
- **O `moveTo` repetido não sai:** o `TmwControl` o chama a cada quadro, e a `NetSession` só manda o tile novo.

## O chat

O `NetChat` leva o `chat()` da `PlayerSession` e traz o `chatReceived` e o `chatFailed`. As regras das mensagens são do `PlayerServer` (`docs/gdmana.md`, "Chat").

- **Servidor:** `chat.register(peer, sessao)`, com a mesma `LocalSession` do `state.register`, e `chat.unregister(peer)` na saída. Antes da entrada (`ENTER`), as mensagens não valem.
- **Cliente:** o `NetChat` é o último argumento da `NetSession`. Como o mapa, a mensagem que chega antes do `ENTERED` espera por ele, que traz também os canais (`chatChannels`).
- **Tamanho:** o texto comprido já sai cortado do cliente, uma letra acima do limite, e o servidor responde `TOO_LONG`.
- **O `#world` tem limite por leitor:** `WORLD_LINES` (10) mensagens a cada `WORLD_TIME` (1 s). As seguintes esperam o próximo segundo, só as 10 últimas, e as mais velhas são descartadas, sem aviso. O anti-flood limita quem fala; este, o que uma multidão manda a cada um. A própria fala, a particular e a de quem está perto nunca são descartadas.
- **A ordem com os outros módulos não é garantida**, porque o canal é outro: uma fala pode chegar antes do passo de quem falou.

## Um módulo novo

Uma classe que estende o `NetModule`, em `shared/`, com o mesmo nó nos dois lados. Ela tem o `CHANNEL`, os dois enums com as tabelas de campos, as duas RPCs e o `_transmit()`, que escolhe uma delas. Quem manda chama `post(peer, tipo, campos...)`, ou `postState` se só importa o último valor. O `_fromClient` lê as mensagens pelo `received()` ("O que o cliente pode mandar"), nunca direto. O molde é o `NetDialog`. Isso substitui a ideia de RPCs no nó de cada jogador, que fica só se o `MultiplayerSpawner` pedir.

Falta o módulo dos Efeitos, quando houver emotes.

## Protocolos (conferido na 4.7.2)

| | Vantagem | Limitação |
|---|---|---|
| ENet (UDP, o atual) | canais, reliable e unreliable, nativo | não funciona no navegador |
| WebSocket (TCP) | navegador, atravessa firewall | um fluxo só, tudo reliable e em ordem; dá para usar várias conexões (uma por módulo) |
| WebRTC | canais reliable e unreliable no navegador | no desktop precisa do plugin `webrtc-native` (GDExtension) e de um servidor de sinalização |
| TCP puro | é o que o cliente oficial do TMW fala | um fluxo só por conexão |
| HTTP | o que não é tempo real (atualizações, conta, histórico de chat) | não serve para o jogo em si |

O QUIC/WebTransport (fluxos independentes numa conexão só) resolveria ordem e via de uma vez, mas a Godot 4.7.2 não tem nenhum dos dois.

## E o `TmwaChannel` (cliente oficial do TMW)

Não depende disto. Ele terá a própria sessão, com buffer de bytes enviado no fim do quadro e `no_delay` ligado (o `StreamPeerTCP` manda na hora no `put_data`, e o Nagle, ligado por padrão, pode segurar dezenas de ms). Como no tmwa, tudo vai num TCP só, sem a separação por canal. Os canais de diálogo só traduzem; quem junta e envia é a sessão.
