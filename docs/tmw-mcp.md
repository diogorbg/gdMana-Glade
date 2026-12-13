# tmw-mcp: o protocolo do TMW num cliente curto

Um cliente do The Mana World sem tela, em Python, feito pelo Thorbjørn Lindeijer para um agente de IA jogar pelo MCP. Para nós, é a **referência mais curta do protocolo do tmwAthena visto pelo cliente**: serve para o Mana GlaDe conectar nos servidores atuais (a `PlayerSession` do TMW) e, no "Cliente oficial do TMW" do `docs/planejamento.md`, para testar o gdMana falando esse protocolo.

**Onde está:** `~/.local/src/tmw-mcp/` (só leitura), commit `af0ce0e` (30/11/2026), versão 0.1.4, licença MIT, de [github.com/bjorn/tmw-mcp](https://github.com/bjorn/tmw-mcp). Os caminhos abaixo são relativos a `tmw_mcp/`. Nada dele foi portado ainda.

**Em que ordem consultar:**

1. Este doc e o `packets.py`: quais pacotes existem e em que ordem.
2. `~/.local/src/tmwa/tools/protocol.py`: a definição oficial. Traz cada campo com a posição e o tipo, uma descrição e o que vem antes e depois (`pre`/`post`).
3. `~/.local/src/tmwa/src/map/clif.cpp`: o que o servidor faz com o pedido, e quando o ignora.
4. `~/.local/src/manaverse/src/net/tmwa/`: o que falta no tmw-mcp (magias, grupo, baú).

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `net.py` | `Connection`: o TCP e o corte do fluxo em pacotes |
| `packets.py` | `PACKET_SIZES` (173 tamanhos, gerados do `protocol.py` do tmwa), um `build_*` por pedido, uma classe por resposta e o `parse_packet` |
| `game.py` | `GameClient`: o login, o estado do jogo (`_handle_packet`), o andar e as ações |
| `resources.py` | `ResourceManager`: baixa e lê os dados do cliente |
| `maps.py`, `items.py`, `monsters.py` | O que ele lê dos dados: a colisão e os warps do `.tmx`, `items.xml`, `monsters.xml` |
| `commands.py` | Os comandos que o agente vê (`TOOL_SPECS`) e o que cada um faz |
| `main.py` | O mesmo cliente num terminal, para uma pessoa |
| `mcp_server.py`, `mcp_shim.py`, `bot.py`, `dashboard.py`, `observer.py` | O MCP, o robô e o painel no navegador. Não interessam para o porte |

## O formato

- Tudo em **little-endian**. Cada pacote começa com o número dele (u16).
- O tamanho vem da tabela. Nos variáveis (`None`), é o u16 na posição 2, e conta o pacote inteiro, com o cabeçalho.
- O `0x8000` tem sempre 4 bytes: o segundo u16 **não** é o tamanho a ler (`net.py:64`).
- Posição com direção em 3 bytes (`encode_pos1`, `decode_pos1`) e origem com destino em 5 (`decode_pos2`): 10 bits por coordenada (`packets.py:21`).
- Nomes têm tamanho fixo (24 bytes, com o zero no fim). Ele lê as falas e o chat em UTF-8 e a maioria dos nomes em Latin-1.

## Entrar no jogo

São três servidores, um depois do outro, cada um com o seu TCP. O `full_login` (`game.py:508`) faz tudo:

| Passo | Envia | Recebe |
|---|---|---|
| 1. Login (6901) | `0x0064` usuário, senha e versão do cliente (8; o mínimo do servidor é 6) | `0x0063` endereço dos dados (antes do resultado), `0x0069` ids da sessão e a lista de mundos, ou `0x006a` erro |
| 2. Personagens (6122) | `0x0065` os ids da sessão | `0x006b` a lista de personagens, ou `0x006c` erro |
| | `0x0066` a vaga escolhida | `0x0071` mapa, IP e porta |
| 3. Mapa (5122) | `0x0072` conta, personagem e `login_id1` | `0x0073` relógio e posição |
| | `0x007d` "mapa carregado" | os seres, os itens e o estado, um por um |

- **Sem o `0x007d`, o servidor não mostra o mapa.** Ele é enviado no login e de novo em cada troca de mapa.
- O servidor pode anunciar um IP da rede interna dele: nesse caso, use o endereço do login (`_resolve_ip`, `game.py:417`).
- Trocar de mapa: `0x0091` (mesmo servidor; limpe os seres e os itens e responda `0x007d`) ou `0x0092` (outro servidor; reconecte do passo 3).
- O warp **não** encerra a conversa com o NPC.
- Manter a conexão: `0x007e` a cada 15 s (`send_ping`, `game.py:588`).
- Sair: `0x018a` antes de fechar. Sem ele, a conta fica presa como conectada por alguns segundos, e o próximo login é recusado (`quit_cleanly`, `game.py:1414`).
- Criar conta: não há pacote próprio. É um login com `_M` ou `_F` no fim do usuário, se o servidor permitir (`register.py`).

## Os dados do cliente

O `0x0063` traz um endereço HTTP. O `ResourceManager` (`resources.py:71`) faz o resto:

1. Baixa o `resources.xml`: uma lista de `<update type="data" file="TMW.zip" hash="3ead88a3"/>`.
2. Baixa os ZIPs que faltam ou mudaram. O `hash` é o adler32 do arquivo, em hexadecimal. O `required="no"` pode falhar, e o `type="music"` ele pula.
3. Grava num `.part` e só renomeia depois de conferir o hash.
4. Lê os ZIPs como uma pasta só: **o último da lista vence**.

Guarda numa pasta por servidor (o sha1 do endereço), para dois servidores não se misturarem. O download não segura o login: até terminar, os nomes aparecem como `item#NNN`.

No Mana GlaDe, isso daria um `TmwData.root` por servidor. O `TmwData` hoje lê de uma pasta, e não de ZIPs: é preciso extrair ou ensiná-lo a ler o `ZIPReader` da Godot. O `items.xml` e o `monsters.xml` do TMW atual são uma cadeia de `<include name="..."/>`: siga todos (`items.py:51`).

## Do protocolo para as nossas interfaces

O cliente só conhece a `PlayerSession`, o `WorldChannel` e o `DialogChannel` (`docs/gdmana.md`, "O que o cliente vê" e "A sessão do jogador"). Uma sessão do TMW traduziria assim:

**Pedidos (`PlayerSession`)**

| Nosso | Pacote | Observação |
|---|---|---|
| `moveTo(cell)` | `0x0085` | resposta em `0x0087` |
| `reportMotion(...)` | não há | o protocolo só conhece tiles; o ponto e a velocidade servem para achar o destino do `0x0085` |
| `talk(npcId)` | `0x0090` | |
| `attack(mobId)` | `0x0089`, ação 7 (contínuo; 0 = um golpe) | |
| `sit()`, `stand()` | `0x0089`, ação 2 e 3 | resposta em `0x008a`, com o mesmo número no tipo |
| `stopAttack()` | `0x0118` | o tmw-mcp não monta este |
| `takeItem(floorId)` | `0x009f` | resposta em `0x00a0`, com o motivo da recusa |
| `dropItem`, `equip`, `unequip`, `useItem` | `0x00a2`, `0x00a9`, `0x00ab`, `0x00a7` | levam a **posição no inventário**, e não o id do item |
| `respawn()` | `0x00b2`, 0 | 1 = trocar de personagem |
| `statusUp(stat)` | `0x00bb`, com o `SP_STR`... (13 a 18) | resposta em `0x00bc` (deu certo, valor novo), mais os `0x00b0`/`0x00be` do status |

**Estado (`PlayerSession`)**

| Nosso | Pacote |
|---|---|
| `setStat` | `0x00b0`, `0x00b1`, `0x0141` (um valor), `0x00be` (o custo de um atributo, os `*_COST`) e `0x00bd` (todos os atributos, com os custos). Os códigos estão em `game.py:119` (`SP_*`) |
| `setItem` | `0x01ee` (lista) e `0x00a0`, `0x00af`, `0x01c8` (mudanças) |
| `setEquip` | `0x00a4` (lista), `0x00aa`, `0x00ac` e, só para a flecha, `0x013c` |
| `pickedUp`, `pickupFailed` | `0x00a0` (o `pickup_fail`) |
| `setSitting` | `0x008a`, tipo 2 (sentou) ou 3 (levantou). Quem anda ou leva dano levanta sem aviso |
| `expGained` | não vem: é a diferença do `SP_BASEEXP` no `0x00b1` (na subida de nível, somando a exp que o nível pedia) |
| `died` | `0x0080` com o id do jogador e motivo 1 |

**O mapa (`WorldChannel`)**

| Nosso | Pacote |
|---|---|
| `showMap` | `0x0073`, `0x0091` ou `0x0092`, com as listas vazias: os seres chegam depois |
| `showFixPos` | `0x0088` com o id do próprio jogador (`clif_fixpos`) |
| `showMob` | `0x0078` (parado), `0x007c` (nasceu) |
| `showMobWalk` | `0x007b`: só a origem e o destino. O caminho é calculado no cliente |
| `showMobDeath` | `0x0080`, motivo 1 (0 = saiu da vista, 2 = desconectou, 3 = teleporte) |
| `showFloorItem`, `hideFloorItem` | `0x009d` (já estava lá), `0x009e` (caiu agora), `0x00a1` |
| `showPlayerHit`, `showMobHit` | `0x008a` |
| `showNpcTalk` | `0x008d` com o id do NPC |
| `showPlayer` | `0x01d8` (o mesmo formato dos seres, mais o nível). O nome se pede com o `0x0094` |
| `showPlayerMove` | `0x01da`: a origem e o destino, e não cada tile |
| `hidePlayer`, `showPlayerDeath` | `0x0080`, pelo motivo, como no monstro |
| `showPlayerSit` | `0x008a`, tipo 2 ou 3 |
| `showPlayerVar` (a aparência), `showPlayerEquip` | `0x01d7` (o `clif_changelook`) |

**A conversa (`DialogChannel`)**

| Nosso | Pacote |
|---|---|
| `showLines` | `0x00b4`, uma fala por pacote |
| `showNext` → `advance` | `0x00b5` → `0x00b9` |
| `showOptions` → `choose` | `0x00b7` (as opções numa string só, separadas por `:`) → `0x00b8`, que conta **a partir de 1** (`0xff` cancela) |
| `showClose` | `0x00b6` → `0x0146` |
| sem equivalente | digitar número (`0x0142` → `0x0143`) ou texto (`0x01d4` → `0x01d5`) |

**O que as interfaces ainda não cobrem:** chat (`0x008c`, `0x008d`, `0x008e`), mensagem particular (`0x0096`, `0x0097`), lojas (`0x00c4` a `0x00cb`), troca entre jogadores (`0x00e4` a `0x00f0`), emotes (`0x00bf`, `0x00c0`) e a lista de quem está online (`0x0210`, `0x0211`).

**Quem é o ser:** NPCs e monstros chegam pelos mesmos pacotes, e a diferença é o campo `species`. O tmw-mcp trata 1002 ou mais como monstro e 45 como warp (`monsters.py`). O nome do monstro vem do `monsters.xml`; o dos outros se pede com `0x0094` (resposta em `0x0095`).

## Regras que não estão no formato

- **Pedido ignorado não tem resposta.** O servidor descarta o andar em silêncio com a conversa ou o baú aberto, morto, paralisado ou sem caminho (`clif_parse_WalkToXY`, `clif.cpp:3826` no tmwa). O tmw-mcp desiste se o `0x0087` não vier em 1,5 s (`_advance_path`, `game.py:1137`).
- **O baú prende o jogador:** depois de abrir, só o `0x00f7` libera o andar e o uso de itens.
- **Distância do andar:** o caminho máximo do servidor é 48 tiles (`MAX_WALKPATH`). O tmw-mcp manda trechos retos de até 20 (`walk_path`, `game.py:1070`). O README e o `CLAUDE.md` dele falam em 10 e 17: estão desatualizados.
- **A posição do `0x0087`:** a origem é onde o servidor acha que o jogador está agora. Corrija por ela, e não pule para o destino.
- **Tempo do passo:** `speed` ms por tile reto e 1,4 × `speed` na diagonal. O servidor anda primeiro na diagonal (`_walk_step`, `game.py:1047`).
- **Limite de pedidos:** cada pacote tem um intervalo mínimo, e o que vem antes dele é descartado. O padrão é 100 ms; o ataque, 20 ms; sentar, 1 s; o chat, 300 ms; clicar no NPC, 500 ms (`clif_parse_func_table`, `clif.cpp:5417`, e `clif_check_packet_flood`, `:5967`).
- **Chat:** mande só o texto, porque o servidor põe o nome. A própria fala volta para quem falou; a mensagem particular, não.
- **Alcance do ataque:** vem no `0x013a`, já com o bônus da flecha. O do `items.xml` é só um palpite até ele chegar.

## O que falta nele

Dos 173 pacotes da tabela, uns 57 não são lidos nem montados: são pulados pelo tamanho certo e não atrapalham. Os que o cliente vai querer:

- Habilidades e magias: `0x010e` a `0x0112`
- Baú: `0x00a6`, `0x00f2` a `0x00f8`, `0x01f0` (só há o fechar)
- Criar, convidar e administrar grupo: `0x00f9` a `0x0107`
- Comandos do NPC para o cliente (câmera, título): `0x0212`, `0x0228`
- Quests: `0x0214`, `0x0215`
- Música, máscara e colisão do mapa: `0x0226`, `0x0227`, `0x0231`
- Vida dos jogadores por perto: `0x0232` (vida) e `0x0233` (vida e máximo) (`clif.cpp:4232` no tmwa)
- "Sem flecha": `0x013b`
- Ressurreição: `0x0148`
- Apagar personagem e trocar a senha: `0x0068`, `0x0061`

## Não copie

- **A leitura de pacotes (`net.py:56`).** Ela tira o número do pacote do buffer antes de ter o resto. Se o TCP entregar um pacote pela metade, o número se perde, e a leitura seguinte começa no meio dos dados (conferido com um pacote partido em dois: `Unknown packet ID 0x0007`). Na Godot: junte tudo o que o `StreamPeerTCP` tiver num buffer, olhe o tamanho e só tire o pacote quando ele estiver inteiro.
- **O login que bloqueia.** Ele espera cada resposta parado, numa thread. No cliente, use `await` num sinal da sessão ou uma máquina de estados.
- **A colisão (`maps.py:204`).** Só lê camadas em CSV. Os mapas do TMW-BR são base64 com gzip, e nós já temos o `TmxMap` e o `MapGrid`.

## Como ferramenta de teste (cliente oficial do TMW)

Quando o gdMana falar o protocolo do tmwAthena, o tmw-mcp pode ser o cliente dos testes, sem tela e sem compilar o ManaVerse:

```bash
cd ~/.local/src/tmw-mcp
python3 -m tmw_mcp.main --server 127.0.0.1 --port 6901 -u conta -p senha --verbose
```

O `--verbose` mostra cada pacote. Com `TMW_CLIENT_DATA=<pasta>`, ele lê os dados dali e não baixa nada. Nos mapas em base64, anda em linha reta, sem desviar das paredes. Ainda não testamos isso.

⚠️ No servidor oficial, as regras do TMW proíbem robô sem ninguém no teclado: a conta pode ser banida.
