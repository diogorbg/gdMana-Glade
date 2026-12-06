# Planejamento

O que falta fazer, em uma linha por tarefa. O feito fica em `docs/` e no git; os detalhes de cada tarefa ficam no histórico deste arquivo (versão longa no commit `662624a`).

## Ordem sugerida

1. **Seres, efeitos e regras**: fica mais caro a cada função de combate portada.
2. **Fase 4** (salvar e carregar).
3. **Combate**, **Mapas e scripts no ar** e **Fase 3**, conforme o incômodo aparecer ao portar NPCs.
4. **Fases 6, 7 e 8**, quando o sistema sair do console.
5. **Fase 10**, depois da separação cliente/servidor da Fase 8.
6. **Fase 9**, só se o profiler mostrar gargalo.

## Separação em bibliotecas e dados

Cinco partes: **gdMana** e **Mana GlaDe** (bibliotecas em `addons/`), **server data** (o mundo, onde a comunidade trabalha), **client data** (público, baixado pelo jogador) e **testes**. Um projeto só para quem edita; repositórios separados só no fim, publicados daqui com `git subtree split`.

- Mudar só os dados não pode exigir outro servidor nem outro cliente.
- O client data é 100% compatível com o TMW: os extras do Mana GlaDe ficam numa pasta à parte, e sem eles tudo funciona.
- O cliente só baixa dados passivos (PNG, XML, TMX, OGG, GLB): `.pck`, `.tscn`, `.scn` e `.tres` podem trazer código.

- [ ] Repositórios: primeiro o client data, depois o gdMana.

## Seres, efeitos e regras (próxima)

Do eAthena, portar as fórmulas, e não o lugar onde elas moram: lá (e, em parte, no Hercules), cada efeito e cada regra é código do servidor, e outro jogo precisa mudar o motor.

- [ ] Base comum do `PlayerServer` e do `Mob` (tile, vida, dano, efeitos), com um `takeDamage` só.
- [ ] O que os efeitos com duração fazem: o `scStart`, o tempo, o salvar e os sinais ao cliente já existem (`docs/gdmana.md`, "Personagem"). Falta o jogo definir cada um como uma lista de modificadores de status, e só os que fazem algo a mais (veneno) com script. Primeiros casos: as poções 567 (ataque) e 568 (velocidade de ataque), que hoje não se usam (depois, o `scStart` nos comandos do `useScript` e no `effect` das magias). E as regras de cada um (as poções que sempre recomeçam, os que não renovam).
- [ ] Os bônus do equipamento (`equipScript`, o `bonus`) pelos mesmos modificadores.
- [ ] Mostrar os efeitos no cliente (o ícone e o tempo, como o `status-effects.xml` do ManaVerse): a `PlayerSession` já os recebe.
- [ ] Regras de combate e de status entregues pelo jogo, como o `Registry`: as contas do `Battle` e do `calcStatus` e as constantes do TMW-BR (`JOB_*`, `PENALTY_*`...). As do TMW-BR são o padrão.
- [ ] Golpe entre quaisquer seres (PvP, invocação, pet), no lugar do par `playerAttack`/`mobAttack`.

## Fase 4: dados do jogador

- [ ] Salvar no login, no logout e de tempos em tempos (o `PlayerStore` e o `TextPlayerStore` já existem: `docs/gdmana.md`, "Salvar e carregar").
- [ ] Salvar os dois lados juntos (`saveMany`) em toda passagem de item entre jogadores (troca, item do chão largado por um e pego por outro), e não só no save periódico: com cada jogador salvo numa hora diferente, uma queda entre os dois saves também duplica.
- [ ] Abas no cliente: as moedas (`ItemRes.Type.COIN`) e os itens de quest à parte do inventário, e o atalho do gold na interface. Escolher o que do TMW-BR vira moeda (ex.: as Moedas de Cassino, 503) e como marcar os itens de quest.
- [ ] Loja que cobra em outra moeda (o `price`/`sell` são em gold), como as lojas em item do Hercules.
- [ ] Equipamento: `mbonus`, flechas, sprite da arma no ataque, equipar pela rede.

## Combate

- [ ] O `mob_ai_lazy`: o mapa sem jogador ainda pensa a cada 100 ms.

- [ ] Peso: o máximo (base + STR × 300; a base vem do `job_db1.txt`, 20000 no TMW-BR, e aqui seria dado do jogo), a vida que não volta com metade dele, o item do chão que não cabe.
- [ ] Sacola da morte: parte dos pertences cai numa sacola no local da morte, salva no jogador e nunca perdida. O dono volta e a pega, ou, depois de 30 min, paga um NPC para resgatá-la. Hoje a morte tira 50% da exp do nível (o TMW-BR; o ML tira 3,21%), injusto quando o lag mata.
	- O gdMana dá o mecanismo (a sacola no `toData` do `PlayerLife`, criada junto com a saída dos itens, para não duplicar), e o jogo decide o que cai por um evento de morte no script (o `OnPCDieEvent`, pelo `runEvent`).
	- Só o dono a vê (no `showMap` dele), e ninguém mais a pega, nem quem o matou no PvP. Ela não é um `FloorItem`, que some em 120 s.
	- O que cai: não o equipado (senão a volta é sem armadura), nunca os itens de quest (marcar no `items.tsv`), a moeda numa porcentagem ou não, nada abaixo de um nível (como o 20 de hoje).
	- Os 30 min pelo relógio real (`Time.get_unix_time_from_system()`), senão quem sai do jogo congela a contagem.
	- Uma sacola por vez: ao morrer de novo, a antiga vai direto para o NPC. Também vai a do mapa para onde não se volta (instância, evento, warp de mão única), por uma flag do mapa.
	- Pegar com o inventário cheio: o que cabe (`fitItems`); o resto fica na sacola.
	- O NPC: pelo preço de venda (ou uma fração; acima dele, ninguém paga), escolhendo quais itens. Sem dinheiro, nada se perde. Ele diz onde a sacola caiu ("perto do porto"), em vez de uma seta no minimapa.
	- Depois, a exp: diminuir para perto do ML, ou trocar por uma fraqueza de alguns minutos (`scStart`, depende dos efeitos).
- [ ] Nível da profissão e os pontos de habilidade.
- [ ] Uso de habilidade pelo jogador (botão, alvo, custo e recarga), com o efeito num script do jogo (como o `ITEM_*`). Depende dos efeitos.
	- As skills no jogador já existem (só o nível; `docs/gdmana.md`, "Personagem"). Falta mandá-las ao cliente (a `PlayerSession`, como o `0x010f` do tmwa: id, nível e, por magia, o custo, o alcance e o alvo já calculados).
	- A tabela das magias de classe do TMW-BR e o lançamento já existem (`server-data/db/spells.tsv`, `Spell.cast`, `player.castSpell`; `docs/gdmana.md`, "Magias"), e o `#lum` sai. Faltam os outros comandos do `effect` (`scStart`, `injure`, `spawn` de ajudantes, `warp`), os monstros como alvo, o `matk` e salvar a recarga. O catálogo do TMW serve se faltar alguma magia.
	- Os grimórios (3207 a 3212) ainda não se usam: portar o `openGrimorium`, que mostra as palavras.
	- Colunas que podem vir do `SkillCell` do Source of Mana (`presets/cells/skills/*.tres`): tempo de conjuração, projétil, modificadores.
	- Lançar também pelo chat (`#flame`), como no original.
	- As classes vêm dos mestres (NPCs a portar), que dão a "skill" da classe.
	- Do Moubootaur Legends (`docs/gdmana.md`, "Magias"; o nível máximo de cada skill já existe, no `skills.tsv`): lançar num nível abaixo do aprendido (um nível opcional no `castSpell`, limitado ao `getSkillLv`); e contar quantas vezes cada magia foi usada, salvo no jogador, se o jogo quiser aprender pelo uso.

## Mapas e scripts no ar

- [ ] Instâncias (`instance_create`...): uma cópia do mapa por jogador ou grupo, para chefes, eventos e cenas. Hoje, duas cópias da mesma cena dividem os NPCs (o `npc.map` fica com a última) e o `MapGrid`, e o id do mapa é o nome do nó.
- [ ] Paredes que mudam (`setcells`/`delcells`): o `MapGrid.setWall` já vale no servidor. Faltam o comando, o aviso ao cliente (`WorldChannel`) e o caminho de quem já está andando.
- [ ] Recarregar scripts e tabelas com o servidor ligado (`@reloadnpc`). O `GDScript.reload(true)` funciona com cópias vivas, mas cancela os `await` e deixa `null` as variáveis novas: antes, encerrar as conversas do NPC; depois, descartar as cópias.

## Fase 3: conforto ao escrever NPC

- [ ] Toque ao chegar sem andar (o `pc_movepos` do eAthena).
- [ ] Comandos que faltam: `setcamnpc`/`restorecam`, `addtimer`/`deltimer`, `isLegacyAccount`, `displayBottom`, `npcTalk3`.
- [ ] Contador de missão na tela ("Larvas: 3/5"), **com ressalvas**: o TMW não ser automatizado é parte do desafio, e a facilidade vem de dentro do mundo (a vidente que lê o futuro dá a pista, não a interface).
	- Só aparece quando o script pede, nunca sozinho para toda quest, e com um motivo na história (ex.: a caderneta que o NPC entrega).
	- Só conta o que o jogador já fez: sem seta, marca no mapa, caminho automático ou lista do próximo passo.
	- Antes de usar, ver se uma fala resolve ("ainda faltam duas").

## Ferramentas (opcionais)

- [ ] Testes automáticos comparando o `sim.transcript`.
- [ ] Botão "Testar conversa" no inspetor do `ScriptNode`.
- [ ] Contagem de objetos antes/depois dos cenários.
- [ ] Verificador de `await` esquecido (só se causar bug).

## Fase 6: tradução

- [ ] `ln(singular, plural, n)` e o `msgid_plural` no `exportPot`.
- [ ] Nome e descrição do `items.xml` no POT, com o inglês do TMW oficial como `msgid`.

## Fase 7: interface de diálogo

- [ ] Tag `[item=...]` como link clicável.
- [ ] `Tween.tween_await()` em cutscenes.

## Fase 8: servidor e rede

Ordem: mapa em camadas → itens público/privado → autoloads → presets → rede.

- [ ] Mapa em duas camadas: `mapa.tscn` (compartilhado) e `mapa_npcs.tscn` (só servidor).
- [ ] Itens divididos em público (nome, ícone) e privado (scripts, drops).
- [ ] Separar os autoloads `db` e `server`, que hoje quebram o preset do cliente.
- [ ] Presets de exportação do cliente e do servidor, conferidos em `.zip`. O do servidor precisa do filtro `server-data/pages/*.md` (a Godot não exporta `.md` sozinha).
- [ ] Manter o modo "tudo junto" (listen server).
- [ ] Rede por módulos ([REDE.md](REDE.md)).
- [ ] ⚠️ Antes de abrir para fora: o `moveTo` conferir se o tile é vizinho do anterior e a velocidade. Hoje um cliente alterado se teleporta.
- [ ] Autenticação, AFK, `MultiplayerSpawner` e servidor headless.

## Fase 9: desempenho (opcional)

Medir primeiro. Depois: mapa do servidor como grade (`AStarGrid2D`), monstros em arrays, IA em 10 Hz, mapa vazio dorme, área de interesse. Só em último caso, GDExtension.

## Fase 10: cliente oficial do TMW (protocolo tmwAthena)

O jogador conecta no gdMana com o Mana/ManaPlus/ManaVerse sem perceber a diferença. Referência: `tools/protocol.py` do tmwa.

1. Login, personagem e mapa com conta fixa.
2. Andar e ver os outros.
3. Chat.
4. NPC pelo `TmwaChannel` (mais um `DialogChannel`).
5. Inventário, itens e warp.
6. Monstros e combate.

Login: senhas em PBKDF2 no formato do ML (detalhes no `docs/SEGURANCA.local.md`).
