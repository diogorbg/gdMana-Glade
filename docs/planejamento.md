# Planejamento

O que falta fazer, uma linha por tarefa. O feito fica nos outros docs e no git; a versão longa deste arquivo está no histórico (commit `662624a`).

## Para o gdMana ser funcional

Hoje várias pessoas já jogam juntas pela rede (`docs/rede.md`; `testes/testeRedePraia.tscn`): andam, conversam, lutam e ganham nível, mas sem conta e sem save. Para abrir o servidor a qualquer um, falta, nesta ordem:

1. [ ] **Um servidor de verdade.** O `Server` (`addons/gdMana/server/server.gd`) está vazio. Em três etapas:
   - [ ] **Entrar e salvar:** carregar os mapas, pôr o jogador no mapa salvo (`player.loadedMap`), a queda e o logout (`cancelTalk`), salvar no `SqlitePlayerStore` no login, no logout e de tempos em tempos, AFK e servidor headless. O personagem ainda é escolhido só pelo nome.
   - [ ] **Contas:** no próprio servidor, pela entrada do `NetSystem` (sem servidor de login à parte), com provedores: a conta é `(provedor, id)`. Primeiro a senha (cadastro e login, PBKDF2 no formato do ML, `docs/SEGURANCA.local.md`), com a conexão cifrada pelo DTLS do ENet (`ENetConnection.dtls_server_setup`); depois a Steam (o servidor valida o ticket e recebe o SteamID). O login do tmwa só entra pelo `TmwaChannel`, nunca no nosso cliente: a senha vai aberta.
   - [ ] **Personagens:** as telas de criar e de escolher.
2. [ ] **Andar no servidor do TMW:** o `0x0085` pede aonde ir, e o `moveTo` diz o tile em que o jogador já entrou. A sessão do TMW pode tirar o destino do `reportMotion` (o ponto e a velocidade), no máximo um por tile.
3. [ ] **Troca entre jogadores**, salvando os dois lados juntos (`saveMany`), como toda passagem de item entre jogadores (o item largado por um e pego por outro também): com cada um salvo numa hora, uma queda entre os dois saves duplica.
4. [ ] **Separar cliente e servidor na exportação**: os autoloads `db` e `server` (hoje quebram o preset do cliente), a cena do mapa em duas camadas (`<mapa>.tscn` compartilhada e `<mapa>_npcs.tscn` só do servidor), os itens em público (nome, ícone) e privado (scripts, drops), e os presets conferidos em `.zip` (o do servidor com o filtro `server-data/pages/*.md`). Manter o modo "tudo junto" (listen server).

Depois disso o servidor funciona, e o resto abaixo é o jogo ficar completo.

## Seres, efeitos e regras

Do eAthena, portar as fórmulas, e não o lugar onde elas moram: lá, cada efeito e cada regra é código do servidor, e outro jogo precisa mudar o motor.

- [ ] Base comum do `PlayerServer` e do `Mob` (tile, vida, dano, efeitos), com um `takeDamage` só, e o golpe entre quaisquer seres (PvP, invocação, pet).
- [ ] O que os efeitos fazem (o `scStart`, o tempo e o salvar já existem): uma lista de modificadores de status por efeito, e script só para os que fazem algo a mais (veneno). Primeiros casos: as poções 567 (ataque) e 568 (velocidade de ataque). Depois, o `scStart` no `useScript` e no `effect` das magias.
- [ ] Os bônus do equipamento (`equipScript`, `bonus`, `mbonus`) pelos mesmos modificadores.
- [ ] Mostrar os efeitos no cliente (ícone e tempo, como o `status-effects.xml` do ManaVerse).
- [ ] Regras de combate e de status entregues pelo jogo, como o `Registry` (as contas do `Battle` e do `calcStatus`, as constantes `JOB_*`, `PENALTY_*`), com as do TMW-BR como padrão.

## Itens e personagem

- [ ] **A revanche** (feita: `docs/combate.md`, "A revanche"): o monstro raro, de evento ou de quest pode nunca dar a revanche. Se fizer falta, um NPC com uma arena: o monstro sem contagens, ovo, drops nem exp, a partir do dia seguinte à morte.
- [ ] Tipos de item: as Moedas de Cassino (503) já são moeda; falta escolher o que mais do TMW-BR vira moeda. Os itens só de quest já têm o tipo deles (`docs/dados.md`, "Itens de quest"); falta o NPC que recolhe a Corda e a Lasca de Rocha, e decidir o Chapéu de Graduação (prêmio do Fred) e o Grimório Verde (o item de classe do druida).
- [ ] Loja que cobra em outra moeda, como as do Hercules.
- [ ] Equipamento: flechas, sprite da arma no ataque.
- [ ] Grupo (o `party.conf` do 007-4) e armazém.
- [ ] Os itens que os drops do `mobs.tsv` citam e o `items.tsv` não tem (132, todos no `item_db.txt` do TMW-BR, como o 617 do JackO): cada drop sorteado avisa (`Mob: o drop ... não está na tabela de itens`) e não cai. Nenhum é dos monstros dos mapas já portados.
- [ ] Variáveis do jogador (`docs/gdmana.md`, "Variáveis do jogador"):
	- Ver se as quests (escopo servidor) e as skills (dono) viram variáveis, com os atalhos tipados (`getq`, `getSkillLv`) como fachadas que validam o id, ou ficam à parte. Skill e item mantêm as tabelas, porque o motor os lê.

## Habilidades e magias

- [ ] Pontos de habilidade: regra do jogo, por variável e NPC (no TMW-BR, os mestres e o `QUEST_Classe`; no tmw.org, um ponto a cada job, `pc_checkjoblevelup`). A profissão, se houver, sobe na recompensa da morte do monstro (`docs/combate.md`, "Recompensa").
- [ ] A dica Skill info não apareceu no editor
- [ ] Outro jogador como alvo da magia no cliente (já dá para selecioná-lo, e a sessão já leva o nome dele no `castSpell`; o `TmwControl` ainda só manda o monstro).
- [ ] Os outros comandos do `effect` (`scStart`, `injure`, `warp`), o `require` que vê o alvo, o `matk` e salvar a recarga.
- [ ] Os grimórios (3207 a 3212): portar o `openGrimorium`. As classes vêm dos mestres (NPCs a portar).
- [ ] **Versipellis** (`#versi`, do druida): copiar a forma de um monstro, que acaba com o tempo, com a morte ou depois de perder uma certa quantia de vida. O servidor já faz (`docs/dados.md`, `skillCasts.tsv`), e todos o veem como o monstro (`docs/cliente-tmwBr.md`, "O visual do jogador").
	- Jogo: limitar pelo nível do monstro (o `lv`), quando o `require` vir o alvo; e os atributos da skill (o `stats`, hoje vazio).
	- No protocolo do TMW, conferir como vai o disfarce (a classe do ser trocada pelo id do monstro?).
- [ ] **Vinculum** (`#vincu`, do druida, a única skill dos companheiros): capturar um monstro num ovo, que depois se usa para chamá-lo como companheiro (já feito: `docs/combate.md`, "Servos"). A magia simula um golpe no monstro, sem tirar vida. Se o dano simulado o mataria, ele é capturado, e o druida ganha o ovo dele: o primeiro é o Ovo de Abelha (`Item.ovoAbelha`, 9049). Se não mataria, nada acontece, e é preciso enfraquecer o monstro antes.
	- **A captura é uma morte** em tudo, menos na animação: o dano simulado entra no `takeDamage` do druida (só a vida que faltava), e a exp de todos que bateram, os drops do maior dano, as contagens de caça, o evento de morte (de quem matou: o druida) e o renascimento do spawn ficam como estão (`docs/combate.md`, "Recompensa"). Assim, quem lutou não perde nada para o druida que chegou no fim.
	- Falta: o golpe simulado (o `Battle` do druida, sem aplicar), os ovos dos outros monstros (id = 8000 + a classe), o ovo com o inventário cheio, a animação de captura no cliente (um sinal ao lado do `mobDied`) e o que não se captura (servos; talvez chefes e monstros de evento).
- [ ] **Companheiros dos ovos** (`docs/combate.md`, "Servos"):
	- O que acontece com o ovo quando o companheiro morre, quando ele puder apanhar.
	- O nível do companheiro na tela (hoje só o aviso de quando sobe).
	- Hoje o companheiro some com a morte do dono e ao sair do jogo: chamá-lo de novo é usar o ovo.
	- O servo apanhar (a base comum do `PlayerServer` e do `Mob`), a cor de aliado no cliente e, se o jogo quiser, o dono que bate no servo o virar contra si.
- [ ] Do ML: lançar num nível abaixo do aprendido, e contar os usos de cada magia, se o jogo quiser aprender pelo uso. Do Source of Mana (`docs/sourceofmana.md`, "Habilidades"): tempo de conjuração, projétil, modificadores.

## Mapas e scripts no ar

- [ ] Instâncias (`instance_create`): uma cópia do mapa por jogador ou grupo. Já há a instância com um jogador como dono, com os próprios NPCs e monstros, o tempo e o fim (`docs/gdmana.md`, "Mapa, warp e toque", Instâncias). Faltam:
	- O dono grupo (o `IOT_PARTY`), quando houver grupos.
	- O `MapGrid`, que as cópias dividem: duplicar só na que mudar uma parede (item abaixo).
- [ ] Paredes que mudam (`setcells`/`delcells`): o `MapGrid.setWall` já vale no servidor; faltam o comando, o aviso ao cliente e o caminho de quem já está andando.
- [ ] Recarregar scripts e tabelas com o servidor ligado (`@reloadnpc`): o `GDScript.reload(true)` cancela os `await`, então encerrar as conversas do NPC antes e descartar as cópias depois.

## Escrever NPC

- [ ] Toque ao chegar sem andar (o `pc_movepos`).
- [ ] Comandos: `setcamnpc`/`restorecam`, `addtimer`/`deltimer`, `isLegacyAccount`, `displayBottom`, `npcTalk3`, os eventos do jogador (entrou no mapa, morreu, subiu de nível).
- [ ] `ln(singular, plural, n)` e o `msgid_plural` no `exportPot`; nome e descrição do `items.xml` no POT.
- [ ] Tag `[item=...]` como link clicável; `Tween.tween_await()` em cutscenes.
- [ ] Contador de missão na tela, **com ressalvas**: só quando o script pede, com motivo na história (a caderneta do NPC), só contando o que o jogador já fez (sem seta nem caminho automático), e antes ver se uma fala resolve.
- [ ] Marca de **"sem novidades"** sobre o NPC, ao contrário da `!` de quest do ML (`quests.xml`, efeitos 12 a 14 do `effects.xml`): avisa que voltar a falar com ele não adianta agora, para o jogador não precisar procurar falando com todos, mas sem apontar aonde ir. Quem decide é o script, por jogador, porque o cliente não recebe as quests: uma função opcional na cópia do NPC, reavaliada quando a quest muda e ao entrar no mapa, mandada num campo do `map.npcList()`.
- [ ] Ferramentas: testes comparando o `sim.transcript`, botão "Testar conversa" no inspetor do `ScriptNode`, contagem de objetos antes e depois dos cenários.

## Mana Glade genérico

Um jogo novo, em outro repositório (sem fork deste), vai usar o Mana Glade como addon: em 3D, com a pixel art projetada alinhada à câmera, para não distorcer. Ele pode sair na Steam antes de o Mana Glade ser um cliente completo do TMW. A divisão: `docs/cliente-tmwBr.md`, "Genérico e TMW".

- [ ] Seres: separar a lógica do desenho em 2D, para o 3D trocar só o visual. O modelo (`GladeBeing`) já tem quem é o ser e a seleção, e o `GladeControl`, a seleção e o automático. Falta, nesta ordem:
  - a posição no chão e o movimento no modelo (o caminho do `TmwMob`, o movimento previsto do `TmwOtherPlayer`), e o desenho só segue;
  - o `TmwWorld` virar `GladeWorld`, com os seres pelo modelo e o desenho criado por quem o jogo dá;
  - o resto do `TmwControl` no `GladeControl`: o mapa pelo `MapGrid`, e o mouse e o ser embaixo dele pelo desenho.

  O `GladeContent` ganha então o resto do que o jogo dá: o mapa e as paredes, o visual de cada ser e os efeitos (hoje `TmwData`, `TmxMap`, `TmwSprite`, `TmwParticles`).
- [ ] O que fica sobre os seres (`TmwSpeech`, `TmwSplashText`, `TmwHpBar`, `TmwFade`): hoje em 2D e presos ao `TmwSprite.FOOT_Y`.
- [ ] Quando a raiz do `addons/manaGlade/` tiver só o formato TMW, movê-lo para `tmw/` (com a sessão do protocolo tmwa, quando houver).

## Cliente oficial do TMW (protocolo tmwAthena)

O jogador conecta no gdMana com o ManaVerse sem perceber a diferença (`docs/tmw-mcp.md`; referência: `tools/protocol.py` do tmwa): login, personagem e mapa → andar e ver os outros → chat → NPC pelo `TmwaChannel` → inventário, itens e warp → monstros e combate. Depende do item 1 de "Para o gdMana ser funcional".

## Testes

- [ ] `testeCliente`: falhas que vão e vêm (passou inteira uma vez em 8/dez/2026, e falhou também no commit de antes das mudanças nas skills): "o item de outro não vem, e avisa" (`testes/testeCliente.gd:669`) e "o nível novo aparece" (`:796`). Uma terceira, mais rara (1 em 11 rodadas em 13/dez/2026): "fala de longe com o NPC aonde não dá para chegar". Descobrir se é tempo de espera ou bug.

## Depois

- [ ] Desempenho: medir primeiro. Monstros em arrays, IA em 10 Hz; GDExtension só em último caso.
- [ ] Repositórios separados (primeiro o client data, depois o gdMana), publicados daqui com `git subtree split`. Mudar só os dados não pode exigir outro servidor nem outro cliente. O client data continua 100% compatível com o TMW (os extras numa pasta à parte), e o cliente só baixa dados passivos (PNG, XML, TMX, OGG, GLB; nunca `.pck`, `.tscn`, `.scn` ou `.tres`, que podem trazer código).
