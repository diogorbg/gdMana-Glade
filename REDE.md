# Rede por módulos

Plano da tarefa "Rede por módulos" (Fase 8 do `PLANEJAMENTO.md`): agrupar por quadro, isolar falhas e aceitar versões diferentes de cliente e servidor.

Ponto de partida: a primeira versão, só local (`testes/testeRede.tscn`), com um `NetDialog` para todos os jogadores (ver `docs/gdmana.md`, "Canal de diálogo e caixa").

## Por quê

Hoje cada `rpc_id` vira um pacote UDP na hora (o `put_packet` do ENet sempre chama `flush()`). O MD5 do `@rpc` (só os **nomes** das funções) recusa cliente e servidor com funções diferentes, mas não pega argumentos mudados. O tmwa agrupa de graça (o `mes` só escreve no buffer da sessão, e o laço principal manda tudo num `send()`), mas vai tudo num TCP só: um pacote perdido trava o jogo inteiro.

## Cada módulo tem uma fila e uma "via"

Os módulos são conversa, chat, estado, movimento etc. (tabela abaixo). A fila é do módulo, por peer, e sai no fim do quadro (`call_deferred`). Fim do quadro, e não "até o `await`": senão uma fala antes de um `sleep()` só sairia depois dele.

A via é por onde a fila sai: um canal do ENet, uma conexão WebSocket própria ou um processo separado. O módulo não sabe qual é, como o NPC não sabe qual `DialogChannel` usa. Começa com tudo em canais do ENet; depois dá para tirar o chat para um processo próprio sem mexer no resto.

## Três tipos de falha, três isolamentos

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

## Mensagens e versão

- Uma RPC por sentido e por via: `_fromServer(messages)` e `_fromClient(messages)`, com `messages = [[tipo, dados...], ...]`. Com as RPCs fixas, o MD5 não muda, e a conferência passa a ser nossa.
- **Tabela de tipos nossa**, como os números de pacote do tmwa. Na conversa: `LINES`, `NEXT`, `CLOSE`, `OPTIONS`, `END`, `ASK_LANG` e, do cliente, `ADVANCE`, `CHOOSE`, `LANG`. Tipo desconhecido é ignorado (cada mensagem já vem separada), e os dados podem ser `Dictionary` com campos opcionais.
- **`PROTOCOL_VERSION`** no `_entrar` (como o `0x7530`/`0x7531` do tmwa): o servidor recusa ("atualize o cliente") ou desliga recursos.

## Primeiro passo

O `NetDialog` vira a fila e a via da conversa (canal 2), com a tabela de tipos e a versão. O `NetChannel` e a `DialogBox` mudam pouco. Os outros módulos seguem o mesmo molde quando existirem. Isso substitui a ideia de RPCs no nó de cada jogador, que fica só se o `MultiplayerSpawner` pedir.

## Protocolos (conferido na 4.7.2)

| | Vantagem | Limitação |
|---|---|---|
| ENet (UDP, o atual) | canais, reliable e unreliable, nativo | não funciona no navegador |
| WebSocket (TCP) | navegador, atravessa firewall | um fluxo só, tudo reliable e em ordem; dá para usar várias conexões (uma por módulo) |
| WebRTC | canais reliable e unreliable no navegador | no desktop precisa do plugin `webrtc-native` (GDExtension) e de um servidor de sinalização |
| TCP puro | é o que o cliente oficial fala (Fase 10) | um fluxo só por conexão |
| HTTP | o que não é tempo real (atualizações, conta, histórico de chat) | não serve para o jogo em si |

O QUIC/WebTransport (fluxos independentes numa conexão só) resolveria ordem e via de uma vez, mas a Godot 4.7.2 não tem nenhum dos dois.

## E o `TmwaChannel` (Fase 10)

Não depende disto. Ele terá a própria sessão, com buffer de bytes enviado no fim do quadro e `no_delay` ligado (o `StreamPeerTCP` manda na hora no `put_data`, e o Nagle, ligado por padrão, pode segurar dezenas de ms). Como no tmwa, tudo vai num TCP só, sem a separação por canal. Os canais de diálogo só traduzem; quem junta e envia é a sessão.
