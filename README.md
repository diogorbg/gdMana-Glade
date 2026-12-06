# gdMana - Mana GlaDe

**Português** · [English](README.en.md)

Duas bibliotecas para **The Mana World (TMW)** na **Godot 4.7**, ainda experimentais, e um jogo de exemplo:

- **gdMana** (`addons/gdMana/`): o servidor e os scripts de NPC em GDScript, portados do eAthena/Hercules (TMW-BR, Evol Online, Moubootaur Legends), com diálogos, quests, itens, monstros, combate e tradução.
- **Mana GlaDe** (`addons/manaGlade/`, no começo): o cliente do jogador, com mapas, sprites e seres do TMW. Vai conectar nos servidores atuais do TMW e no servidor gdMana.
- **O jogo**, só dados, hoje com mapas e NPCs do TMW-BR: o `server-data/` (o mundo: NPCs, itens, monstros) e o `client-data/` (o que o jogador baixa: imagens, mapas e XML, como no TMW).

![A Praia do Porto rodando pelo editor da Godot: o jogador luta com um verme perto de alguns NPCs](docs/screen1.png)

*A Praia do Porto (mapa 007 do TMW-BR) rodando pelo editor da Godot.*

## Requisitos

- [Godot 4.7](https://godotengine.org/) (renderer Forward Plus). O projeto usa a 4.7.2; outra versão reimporta os assets.

## Como rodar

1. Abra o `project.godot` na Godot.
2. Não há cena principal definida: abra a cena desejada e execute com **F6** (*Executar cena atual*).

| Cena | O que demonstra |
|---|---|
| `testes/testeGodette.tscn` | Sistema de NPCs. Roda cenários de simulação (ex.: "Narrator, quest 1", "Croconut com faca"): um jogador simulado responde sozinho e o caminho de cada conversa aparece no painel **Saída**, com um resumo no fim. |
| `testes/testeRede.tscn` | Conversa pela rede (ENet, só local): um servidor com os NPCs e clientes que só mostram a caixa de diálogo. Rode duas instâncias (*Depurar > Personalizar Instâncias de Execução*, argumentos `--servidor` e `--cliente`) ou escolha o papel pelos botões. |
| `testes/testePraiaPorto.tscn` | Mapas 007 (Praia do Porto) e 007-4 (Vila dos Pescadores) do TMW-BR, com os NPCs e os monstros: o jogador anda, conversa e passa pelos warps entre os dois. |
| `testes/testePraiaPorto3d.tscn` | O `testePraiaPorto` mostrado em 3D. |
| `testes/testeCliente.tscn` | Joga o `testePraiaPorto` sozinho, por um roteiro de cliques e teclas, e confere o resultado. |
| `testes/testeSemServidor.tscn` | O cliente com uma sessão de mentira, sem o servidor do gdMana. |

## Estrutura

As pastas de dados são separadas pelo destino: o `server-data/` vai só para o servidor e o `client-data/` só para o cliente. O gdMana repete a divisão dentro dele, com um `shared/` para o que vai para os dois.

```
addons/gdMana/        módulo gdMana, independente do jogo
  shared/             DialogChannel, WorldChannel, PlayerSession, NetDialog, Registry, ItemRes, ItemTableRes
  server/             ScriptRes, ScriptNode, WarpNode, Option, Map, PlayerServer, LocalSession, Server, ConsoleChannel, SimulatedChannel, NetChannel, ScriptPage
  client/             DialogBox, PageBox, Markdown, UiChannel, NetDialogClient, WorldView
addons/manaGlade/     biblioteca Mana GlaDe, independente do jogo: TmxMap, TmwSprite, TmwMob, TmwNpc, TmwItems, TmwPlayer, TmwWorld, TmwControl, a interface (ui/) e o cliente pronto (tmwClient.tscn)
addons/tsvEditor/     plugin de editor (aba TSV: edita arquivos .tsv como tabela; o importador pode gerar um enum, como o Skill)
addons/gdManaTools/   plugin de editor (importa o items.tsv como ItemTableRes, gera o enum Item e extrai as chaves de tradução dos itens para o POT; gera o POT do servidor em Projeto > Ferramentas)
server-data/db/       as tabelas do jogo e quem as carrega: GameDb (autoload db), Enums (quests; Item e Skill dos enums gerados), items.tsv (no formato do item_db do TMW-BR), itemIds.gd (enum Item, gerado), ItemTable, skills.tsv, skillIds.gd (enum Skill, gerado), spells.tsv, mobs.tsv, exp.txt e statpoint.txt
server-data/npcs/     NpcBase e NPCs portados (.gd + .txt original); os NPCs ficam embutidos nos nós ScriptNode das cenas
server-data/npcsTmwBr/ NPCs do TMW-BR, uma cena Map por pasta
server-data/maps/     as paredes de cada mapa (geradas pelo bakeTmx.gd)
server-data/locale/   tradução das falas dos NPCs (server.pot, pt_BR.po)
server-data/pages/    as páginas do page(), em Markdown, um arquivo por idioma
server-data/server.tscn  autoload server
client-data/          os dados do cliente, sem código: graphics/, maps/ e os XML, na estrutura do TMW
locale/               tradução da interface e dos itens (pt_BR.po, pot.pot)
testes/               cenas de teste (NPCs, caixa de diálogo, rede, mapas)
```

## Exemplo de NPC

```gdscript
class_name NPC_Exemplo extends NpcBase

func _onTalk():
	setTextVars({'Npc': name})
	dialog(
		l("{Npc}: Hello, {player}!"),
		l("{Npc}: Do you need anything?"),
	)
	var resp := await menu([
		op(l('Yes.'), [l("{Npc}: Let's see...")]),
		l('No.'),
	])
	await close()
```

`dialog()` não pausa; `next()`, `close()`, `select()`, `menu()` e `sleep()` pausam e exigem `await`. Veja `server-data/npcs/npcGodette.gd` para um exemplo completo o [docs/gdmana.md](docs/gdmana.md) para o funcionamento e o [PLANEJAMENTO.md](PLANEJAMENTO.md) para as próximas fases.

### Cuidado: `goto` não é chamada de função

No eAthena, voltar ao menu é um salto: `goto L_Menu;` ou `menu ..., L_Menu;`. Se você portar isso direto, com a função chamando a si mesma (ou duas funções chamando uma à outra), vira **recursão**:

- cada volta ao menu abre um nível novo, e ele fica vivo até a conversa acabar;
- o `goto` não volta, mas a função volta: quando o nível de dentro termina, **o código depois da chamada roda em cada nível**;
- a pilha da Godot tem limite (`debug/settings/gdscript/max_call_stack`, 1024). Na 4.7.2, passar dele com `await` não dá *stack overflow*, mas dá `Stack underflow! (Engine Bug)` na volta.

Use **laço para repetir** e **chamada de função para submenus**. O `return` da função funciona como o "Voltar": a pilha de chamadas guarda o caminho dos menus, sem rótulos.

```gdscript
# errado: cada "Voltar" abre mais um nível
func loja():
	match await select(l('Buy'), l('Sell'), l('Back')):
		0: await comprar(); await loja()   # goto L_Loja
		1: await vender(); await loja()
		2: await principal()                # goto L_Main
```
```gdscript
# certo: o laço repete e o return volta para quem chamou
func _onTalk():
	while true:
		match await select(l('Shop'), l('Quests'), l('Bye.')):
			0: await loja()    # submenu: ao terminar, este menu aparece de novo
			1: await quests()
			2: break           # sai do laço (ou return, para encerrar a conversa)

func loja():
	while true:
		match await select(l('Buy'), l('Sell'), l('Back')):
			0: await comprar()
			1: await vender()
			2: return          # "Voltar" = sair da função
```

Quando cada opção só tem a sua resposta (falas ou uma função), o `menuLoop` faz o laço sozinho, e a opção que sai leva o `.exit()`:

```gdscript
func _onTalk():
	await menuLoop([
		op(l('Shop'), loja),
		op(l('Quests'), quests),
		op(l('Bye.')).exit(),
	])
```

Assim, a profundidade é o número de submenus que existem no script, e não o número de cliques do jogador. Recursão de verdade só vale quando é limitada pelos dados (ex.: uma árvore de tópicos), nunca por um "voltar".

## Comandos: gdMana × eAthena

| gdMana | O que faz | eAthena |
|---|---|---|
| `_onInit()` / `_onTalk()` / `_onUse()` | Mapa pronto / jogador clicou no NPC / jogador usou o item. | `OnInit:` / corpo do NPC / `OnUse` do item |
| `_onTouch()` + `touchSize` no `ScriptNode` | O jogador entrou andando na área do NPC (uma vez por entrada; andar dentro dela não repete). Sem `_onTouch`, roda o `_onTalk`. `touchSize` é a área em tiles: o `xs,ys` do cabeçalho vezes 2, mais 1. | `OnTouch:` / `script Gismo 311,4,4{` |
| `dialog("Nome: texto", ...)` | Falas. **Não pausa.** O que vem antes de `": "` é o falante. | `mes`, `mesn`, `mesq` |
| `narrator("texto", ...)` | Narração sem falante (legenda). **Não pausa.** | `narrator(S_LAST_NEXT, ...)` |
| `setTextVars({'Npc': name})`, `{player}` | Variáveis `{chave}` nos textos (o valor é escapado). | `sprintf`, `strcharinfo(0)` |
| `l("texto em inglês")` | Texto traduzido para o idioma do jogador (`player.lang`), pelo `server-data/locale/*.po`. Argumentos com `%` depois: `l("%d coins") % n`. | `l("...")` |
| `lg("texto")` / `lg("fem", "masc")` | Como o `l()`, pelo gênero do jogador: a tradução usa o contexto `female`/`male`. Com dois textos, o feminino vem primeiro. | `lg` (Evol) |
| `await requestLang()` | Pergunta ao cliente o idioma dele e devolve o mais parecido entre os traduzidos (`''` se nenhum). O script decide se muda o `player.lang`. | `requestlang` (Evol) |
| `player.lang` | Idioma do jogador (ex.: `'pt_BR'`; vazio = inglês). | `Lang` (Evol) |
| `await next()` | Pausa até o jogador ler. Só antes de um efeito (item, quest, timer...), não para separar falas. | `next;` |
| `await close()` | Esconde a caixa e espera; o script continua. O fim da função encerra a conversa. | `close2;` (`close;` = fim da função) |
| `await select('A', 'B')` | Opções só de texto; devolve o índice **a partir de 0**, contando as escondidas. `''` ou `opIf(false, ...)` esconde. | `select(...)` |
| `await menu([op('A', falas), op('B', funcao), ...])` | Como o `select`, mas as opções vão num Array e ele roda as falas (uma `String` ou um `Array`) ou a função da opção escolhida. Também devolve o índice. Erro no menu ou no `select` (ex.: nenhuma opção ativa) encerra a conversa, então o script não precisa tratar índice inválido. | `menu "A", L_A, ...` |
| `opIf(cond, 'texto', ...)` | Opção que só aparece se a condição for verdadeira. | `rif(cond, ...)` |
| `getQuest(Quest.x)` / `setQuest(Quest.x, v)` | Estado de quest do jogador. | `getq` / `setq` |
| `compareAndSetQuest(Quest.x, esperado, v)` | Só muda a quest se ela vale `esperado`; devolve se mudou (evita pular etapa). | `compareandsetq` (ML) |
| `getQuestTime(Quest.x)` / `setQuestTime(Quest.x, t)` | Hora guardada na quest (segundos Unix, à parte do valor; padrão: agora). | `getqtime` / `setqtime` (Evol) |
| `getQuestText(Quest.x)` / `setQuestText(Quest.x, 'texto')` | Texto guardado na quest (à parte do valor e da hora; `''` apaga). | `VAR$` (variável de texto) |
| `now()` | Agora, em segundos Unix. | `gettimetick(2)` |
| `getSkillLv(Skill.x)` / `setSkill(Skill.x, nivel)` | Nível da skill do jogador (0 = não tem) / muda o nível (0 tira). O sentido da skill (classe, magia...) é do jogo. | `getskilllv` / `setskill` |
| `countItem(Item.x)` | Quantidade do item no inventário. | `countitem` |
| `addItem(Item.x, n)` / `delItem(Item.x, n)` | Dá / tira itens (o que não cabe cai no chão; `delItem` sem itens suficientes não tira nada e devolve `false`). | `getitem` / `delitem` |
| `getItemName(Item.x)` | Nome traduzido do item. | `getitemname` |
| `player.useItem(Item.x)` | Usa o item: roda o `_onUse()` do script dele (`ItemUse.setup`) ou os comandos do `ItemRes.useScript`, e aí gasta um. | `pc_useitem` (o `UseScript` do `item_db`) |
| `itemHeal(hp, sp)` (no `useScript`) | Comando do `useScript` da tabela de itens: soma vida e mana. Por enquanto cura de uma vez (no eAthena, a cura vem aos poucos). | `itemheal` |
| `addItem(Item.x, n)` (no `useScript`) | Comando do `useScript`: dá itens (ex.: o frasco vazio de volta). | `getitem` |
| `ItemUse.setup({Item.x: ITEM_X})` | Os itens que se usam por um script (`ITEM_*`, um NPC sem mapa, com o `_onUse`): os que conversam ou esperam. Gastar o item é papel do script. O `usedItem` do script diz qual item foi usado. | `doevent "X::OnUse"` / `callfunc` no `item_db` |
| `player.equip(Item.x)` | Equipa o item (o jogador precisa ter) nas posições do `loc` dele, tirando o que estava lá (a arma de duas mãos tira o escudo, e vice-versa). Confere o gênero e o nível mínimo (`lvl`); ignora o pedido durante a conversa e com o jogador morto. O item equipado continua no inventário. | `pc_equipitem` (o pedido do cliente) |
| `player.unequip(Item.x)` | Tira o item do corpo (ele fica no inventário). Também ignorado durante a conversa e com o jogador morto. | `pc_unequipitem` |
| `player.nude()` | Tira todo o equipamento (para o NPC: não confere nada). | `nude` |
| `map.makeItem(Item.x, n, x, y)` | Solta itens no chão do mapa, sem dono (`docs/gdmana.md`, "Itens no chão"). | `makeitem` |
| `player.takeItem(id)` / `player.dropItem(Item.x, n)` | O "pegar" e o "largar" do cliente. | `pc_takeitem` / `pc_dropitem` |
| `player.attack(mobId)` / `player.stopAttack()` | O ataque contínuo do cliente (`docs/combate.md`). | `pc_attack` / `pc_stopattack` |
| `player.castSpell('#lum', alvo)` | Lança a magia pela palavra, no jogador `alvo` (vazio = ele mesmo), conferindo e gastando o que a tabela pede (`docs/gdmana.md`, "Magias"). | `magic_message` (a palavra no chat) |
| `instaHeal(alvo, hp, sp)` (no `effect` das magias) | Comando do `effect`: soma vida e mana ao alvo, de uma vez. | `instaheal` (`magic.conf`) |
| `player.getEquipId(Loc.WEAPON)` | O item equipado na posição (`ItemRes.Loc`), ou **0** se ela está vazia (no eAthena, -1). `equip_hand1` = `Loc.WEAPON`, `equip_hand2` = `Loc.SHIELD`. | `getequipid` |
| `player.isEquipped(Item.x)` | Se o item está equipado. | `isequipped` (Hercules, com um item) |
| `await page('livroLilit')` | Mostra uma página em Markdown (livro, tabela, tutorial) e espera o jogador fechar (`docs/gdmana.md`, "Páginas"). | `readbook` (Hercules, parecido) |
| `await sleep(1000)` | Espera um tempo (em milissegundos), com o jogador ainda na conversa. Não espera a leitura. | `sleep2(1000)` |
| `await askYesNo()` | Opções "Yes."/"No." prontas; devolve `true` no sim. | `askyesno` (ML) |
| `rand(n)` / `rand(a, b)` | Número sorteado de 0 a n - 1 / de a a b (inclusive). | `rand` |
| `any(a, b, ...)` | Um dos valores, sorteado. | `any` (ML) |
| `g(fem, masc)` | Texto pelo sexo do jogador (`player.sex`); o feminino vem primeiro. | `g` (ML) |
| `player.heal(hp, sp)` / `player.percentHeal(hp%, sp%)` | Soma (ou tira, se negativo) vida e mana, sem passar do máximo nem de 0. A vida que chega a 0 mata; o morto não é curado. | `heal` / `percentheal` |
| `player.isDead()` | Sem vida. | `ispcdead` (Evol) |
| `player.setLook(Look.HAIR, n)` / `player.getLook(Look.HAIR_COLOR)` | Estilo e cor do cabelo (`player.hairStyle`, `hairColor`), salvos e mandados ao cliente. | `setlook` / `getlook` |
| `player.scStart(Effect.x, ms, valor)` / `player.scEnd(Effect.x)` | Começa (devolve se começou: o valor menor que o ativo não muda; o morto não recebe) / acaba com um efeito com duração. Salvo com o tempo que falta; a morte acaba com todos. O efeito ainda não faz nada (`docs/gdmana.md`, "Personagem"). | `sc_start` / `sc_end` |
| `player.scCheck(Effect.x)` / `player.effectValue(Effect.x)` / `player.effectTimeLeft(Effect.x)` | Se o efeito está ativo / o valor dele / os ms que faltam (0 = não está). | `sc_check` / `getstatus(x, 1)` / `getstatus(x, 5)` (Hercules) |
| `player.baseLevel` | Nível do personagem. Mudar recalcula o status. | `BaseLevel` |
| `player.baseExp` / `player.jobExp` | A exp do nível e a da profissão. | `BaseExp` / `JobExp` |
| `player.getExp(base, job)` | Dá exp ao jogador (o monstro morto dá as duas) e sobe quantos níveis ela alcançar (pelo `exp.txt`; a exp que chegaria à do nível seguinte perde 10% até não chegar). O jogador morto não ganha. | `getexp` |
| `player.nextBaseExp()` | A exp que o nível pede para o próximo (0 no último). | `readparam(NextBaseExp)` |
| `player.statusPoint` / `player.statusUp(Param.VIT)` | Os pontos de atributo (cada nível dá (nível + 14) / 4) / sobe 1 no atributo, pagando (valor + 9) / 10 + 1 pontos (`statusUpCost`). | `StatusPoint` / `statusup` |
| `player.resetStatus()` | Os atributos voltam a 1, com os pontos do nível no `statpoint.txt`. | `resetstatus` |
| `player.savePoint('007-4', x, y)` | Guarda o ponto de retorno (`player.saveMap`, `saveCell`), para onde o jogador volta ao reviver. | `savepoint` |
| `player.readParam(Param.STR)` | Atributo base, sem bônus (`STR`, `AGI`, `VIT`, `INT`, `DEX`, `LUK`). Os mesmos valores estão em `player.strength`, `agility`... | `readparam(bStr)` |
| `player.calcStatus()` | Recalcula a vida e a mana máximas, o ataque, a defesa, o acerto, a esquiva e a velocidade de ataque pelo nível, pelos atributos e pelo equipamento. Roda sozinho ao mudar qualquer um deles. | `pc_calcstatus` |
| `player.temp['x']` | Variáveis temporárias do personagem: valem para todos os NPCs até o logout e não são salvas. | `@x` |
| `map.disableNpc(id)` / `map.enableNpc(id)` | Desliga / liga o NPC (o `visible` do `ScriptNode`). Desligado, não começa conversa; ligar pela primeira vez roda o `_onInit()`. | `disablenpc` / `enablenpc` |
| `npcTalk('texto')` / `npcTalk('texto', 'miraj')` | O NPC (este ou outro do mapa) fala sobre a cabeça, para todos do mapa, sem abrir a caixa (`docs/gdmana.md`, "API de diálogo"). | `npctalk` |
| `map.players()` | Jogadores no mapa (`players().size()` conta). | `getmapusers` |
| `player.warp('007-4', x, y)` | Leva o jogador ao tile (x, y) do mapa (o nome do nó `Map`, que pode ser o atual). O script e a conversa continuam. Devolve `false` se o mapa não está carregado. `'SavePoint'` (ou `'Save'`) leva ao ponto de retorno, e `'Random'`, a um tile livre sorteado do mapa atual. Destino em parede, fora do mapa ou o (0, 0) vira um tile livre sorteado (precisa do `grid` do `Map`). Quem chega fica 5 s invencível. | `warp` |
| Nó `MobSpawnNode` no mapa (`mobClass`, `amount`, `size`, `delay1`, `delay2`) | Spawn de monstros (`docs/combate.md`). | `monster` dos `_mobs.txt` |
| `npc` + `event` no `MobSpawnNode`: `func _onVerme(mob: Mob)` | Evento de morte: a função do NPC roda na cópia de quem matou e recebe o `Mob` (`docs/combate.md`, "Monstros nos scripts"). | `Mob007::On1002` |
| `map.monster(x, y, classe, n, _onKill)` / `map.areaMonster(x0, y0, x1, y1, classe, n, _onKill)` | Monstros que não renascem; o evento (opcional) é uma função do script, com ou sem `.bind`. | `monster` / `areamonster` |
| `map.killMonster(_onKill)` / `map.killMonster()` | Somem os monstros com o evento, sem exp nem drops / todos os que não renascem. | `killmonster` / `killmonster ..., "All"` |
| `map.mobCount(_onKill)` | Os vivos com o evento. Sem o -1 do eAthena: o morto não conta, nem no evento dele. | `mobcount` |
| `player.message('texto')` | Aviso só para o jogador (sinal `messaged`). | `message strcharinfo(0), ...` |
| Nó `WarpNode` no mapa (`destMap`, `destCell`, `size`) | Warp de tile: quem entra na área andando vai para o destino. `size` é o `xs,ys` + 2 (`-1,-1` = 1x1). | `warp` dos `_warps.txt` |
| `error(msg)` | Erro com arquivo e linha do script do NPC. | `consolemes`, `debugmes` |

### Exclusivos do gdMana

| Comando | O que faz |
|---|---|
| `_onStart()` | Primeira interação do jogador com o NPC (cada jogador tem sua cópia do NPC). |
| `hasQuest(Quest.x)` / `delQuest(Quest.x)` | Confere se a quest existe / apaga a quest. |
| `getQuestBit(Quest.x, bit)` / `setQuestBit(Quest.x, bit, on)` | Flags como bits (0 a 63) da quest, sem mexer nos outros (no lugar de `bitwise_get`/`bitwise_set`). |
| `hasElapsed(desde, s)` / `timeLeft(desde, s)` | Já passaram `s` segundos desde `desde`? / Quantos faltam. Ex.: `if not hasElapsed(getQuestTime(Quest.x), DAY): ...` |
| `isToday(t)` | A hora `t` é de hoje (fuso do servidor)? Para quest diária que vira à meia-noite. |
| `MINUTE`, `HOUR`, `DAY`, `WEEK` | Durações em segundos. |
| `randWeighted(5, 10, 15, 70)` | Índice sorteado pelos pesos (chance = peso / soma, sem precisar somar 100). Use com `match`; o último peso pode ser o "nada acontece". |
| `chance(5)` | `true` com 5% de chance (aceita fração, como `2.5`). |
| `await menuLoop([op('A', falas), ..., op('Tchau.', falas).exit()])` | `menu` que se repete até o jogador escolher uma opção marcada com `.exit()` (que também roda as falas ou a função dela; se a função devolver `false`, o menu volta). Devolve o índice dessa opção. No eAthena, é o `goto L_Menu` no fim de cada opção. |
| `await flow(_inicio)` | Conversa em grafo, o `goto` sem recursão: cada nó (função) devolve o próximo (`return _curar`) ou nada para terminar (`docs/gdmana.md`, "Conversa em grafo"). |
| `opOnce(texto, falas)` / `await menuLoop(opcoes, limite)` | Menu rotativo: a opção `opOnce` some depois de escolhida, e o `menuLoop` (ou o `menu`) mostra só as `limite` primeiras não lidas (as `op` comuns aparecem sempre). Ex.: `server-data/npcs/npcTopicos.gd`. |
| `map.isNpcEnabled(id)` | Confere se o NPC está ligado. |
| `hasItem(Item.x, n)` | Atalho para `countItem(x) >= n`. |
| `delItemAll(Item.x)` | Tira todos (atalho para `delItem(x, countItem(x))`); devolve quantos tirou. |
| `changeItems(take, give)` | Troca: tira `take` e dá `give`, ou nada, se falta algo de `take` (o que não cabe cai no chão, como no `addItem`). Ex.: `changeItems({Item.croconut: 1}, {Item.halfCroconut: 2})`. |
| `checkItems(take, give)` | Os mesmos argumentos do `changeItems`, só confere se a troca é possível (e se `give` cabe). |
| `player.fitItems(give, take)` | Se os itens cabem no inventário (espaços e máximo da pilha): `OKAY`, `INV_FULL` ou `STACK_FULL`. |
| `questStateError(Quest.x)` | Estado de quest inesperado: avisa o jogador e registra o erro com a linha do NPC. |
| `warning(msg)` | Aviso com arquivo e linha do script do NPC. |
| `hasUnread()` | Há fala nova desde a última pausa? Ex.: `if hasUnread(): await close()`. |
| `setTextVarsBBCode({chave: valor})` | Variáveis cujo valor tem BBCode de propósito (não é escapado). |
| `await page('ranking', {'tabela': mdTable(...)})` / `await pageText(markdown, vars)` | Página com partes montadas pelo script / inteira no script. Devolvem a resposta do link `[texto](op:x)` (`docs/gdmana.md`, "Páginas dinâmicas"). |
| `mdTable`, `mdList`, `mdItem`, `mdItems`, `mdLink`, `md` | Tabela, lista, item com ícone, tabela de itens, link e Markdown à mão, para as páginas. |
| `[page]` no texto | Corta a fala em páginas do mesmo falante (também na tradução). |
| `player.simulate(npcId, escolhas)` / `simulateItem(Item.x, escolhas)` / `simulateTouch(npcId, escolhas)` | Jogador simulado: responde sozinho e devolve `ok`, `error` e o `transcript` da conversa. |
| `player.cancelTalk()` | Encerra a conversa sem rodar o resto do script. |
| `player.moveTo(cell)` / `player.cell` | O cliente avisa o tile novo do jogador (quem anda é ele), e o servidor vê se ali há um warp ou a área de toque de um NPC. Tile de parede é recusado (o jogador continua no anterior). Chegar pelo warp não conta: quem cai em cima de um warp só vai por ele depois de sair e voltar. Conversando, não toca em nada. |
| `player.touchNpc(npcId)` | Roda o `_onTouch()` do NPC e espera, como se o jogador entrasse na área (útil em teste). |
| `player.warped(map, cell)` | Sinal do warp, no servidor (o cliente troca de mapa pelo `player.world`). |
| `player.world` (`WorldChannel`) / `WorldView` / `map.sendMap(player)` | O que o jogador vê do mapa (NPCs, monstros, itens no chão, golpes), como o `channel` é a conversa / o lado do cliente local, que guarda o mapa e avisa por sinais / manda o mapa inteiro (`docs/gdmana.md`, "O que o cliente vê"). |
| `PlayerSession` / `LocalSession.new(player)` / `player.statList()` | O jogador como o cliente o vê (estado, sinais e pedidos), sem conhecer o `PlayerServer` / a versão com o servidor no mesmo processo / o status inteiro, para quem entra (`docs/gdmana.md`, "A sessão do jogador"). |
| `player.equipChanged(item, pos, equipado)` / `player.equipment` | Sinal do equipamento (equipar, tirar, ou o `delItem` do último item equipado), para o cliente trocar o sprite / o item de cada posição (um bit de `ItemRes.Loc` por chave). |
| `map.getMap(id)` / `map.touchAt(cell)` | O mapa carregado `id` (um irmão do `Map`) / o warp ou NPC de área que cobre o tile (se as áreas se sobrepõem, vale o primeiro filho). |
| `map.grid` (`MapGrid`) / `map.isWall(cell)` / `map.findPath(de, para)` | As paredes do mapa (o `.gat` do eAthena; no TMW-BR, salvas pelo `bakeTmx.gd` em `server-data/maps/`) / se o tile é parede ou fora do mapa / o caminho tile a tile desviando delas (o mesmo do cliente). |
| `map.randomFreeCell()` / `map.landingCell(cell)` | Um tile livre sorteado (o `pc_randomwarp`) / onde quem chega ao tile fica de fato (o `pc_setpos`: parede, fora do mapa ou (0, 0) = sorteado). |
| `map.npcList()` / `map.npcChanged(id, ligado)` | Os NPCs com aparência, como o cliente os desenha (`id`, `name`, `sprite`, `cell`, `enabled`) / sinal de NPC ligado ou desligado (chega ao cliente pelo `player.world`). |
| `map.mobs`, `getMob(id)`, `mobList()`, `checkRange(...)`; sinais `mobSpawned`, `mobWalked`, `mobDied`, `playerHitMob`, `mobHitPlayer` | Os monstros do mapa e os avisos, que chegam ao cliente pelo `player.world` (`docs/combate.md`). |
| `Registry.setupMobs(tabela)` | A tabela de monstros do jogo (`MobRes`; `docs/combate.md`). |
| `map.addFloorItem(...)`, `clearFloorItem`, `floorItemList`, `floorItemAdded`/`Removed`; `player.pickedUp`/`pickupFailed` | Itens no chão com donos (os drops) e os avisos (`docs/gdmana.md`, "Itens no chão"). |
| `map.isNpcNear(id, cell)` | Do tile `cell` dá para conversar com o NPC? (a até `Map.AREA_SIZE + 1` = 15 tiles; o sem aparência, de qualquer lugar). O `talkNpc` confere e recusa quem está longe (o `npc_checknear` do eAthena). |
| `Map.distance(a, b)` | A distância em tiles como o eAthena conta: o maior dos dois eixos (a diagonal vale 1). |
| `player.isFemale()` / `player.isMale()` | Atalhos para `player.sex == PlayerServer.Sex.FEMALE` / `MALE` (no eAthena, `Sex == 0` / `Sex == 1`). |
| `player.takeDamage(dano)` / `player.died` | O golpe recebido (o `pc_damage` do eAthena): tira da vida e, sem ela, mata (sinal `died`; do nível 20 em diante, perde metade da exp do nível). |
| `player.respawn()` / `player.respawned` | O "reviver" do cliente: o morto volta com metade da vida, no ponto de retorno (sinal `respawned` antes do warp). |
| `player.leveledUp(nivel)` | Sinal da subida de nível, para o efeito do cliente. |
| `player.statusChanged(tipo, valor)` | Sinal de um valor do status que mudou (`PlayerServer.Stat`: vida, mana, os máximos, nível, exp, pontos, atributos e alcance), para as barras do cliente (o `clif_updatestatus` do eAthena). |
| `player.isInvincible()` / `player.endInvincible()` | Os monstros ignoram o jogador 5 s depois de entrar no jogo, do warp e do respawn; andar, usar um item ou atacar acaba antes. |
| `PlayerStore` / `TextPlayerStore.new(pasta)` / `SqlitePlayerStore.new(banco)` / `player.toData()` / `fromData(dados)` | Onde o servidor guarda os jogadores (interface) / a versão em texto, um arquivo por jogador, para conferir o que se salva / a de produção, em SQLite, com o `saveMany` numa transação / os dados do jogador que duram entre sessões / pôr os dados no jogador antes de ele entrar no mapa (`docs/gdmana.md`, "Salvar e carregar"). |
| `PlayerServer.setupLevels(exp.txt, statpoint.txt)` | Lê as tabelas de nível do jogo, um número por linha (no `db`: as do TMW-BR, em `server-data/db/`). |
| `listQuests()`, `listItems()`, `player.listStatus()`, `map.listNpcs()`, `db.listItems()` | Listagens para depuração. |
| `ScriptLang.setup([pastas])` | Carrega os `.po` que o `l()`/`lg()` usam (no `db`: `server-data/locale` e `locale`). Chamar de novo relê os arquivos. |
| `ScriptPage.setup([pastas])` | As pastas dos textos do `page()`, `<id>.<idioma>.md` (no `db`: `server-data/pages`). |
| `ScriptLang.exportPot(pot, [pastas])` | Gera o `.pot` com os textos de `l()` e `lg()` dos scripts (ver "Tradução"). |

## Tradução

São duas traduções separadas:

- **Falas dos NPCs** (servidor): escritas em inglês dentro de `l()`/`lg()` e traduzidas em `server-data/locale/pt_BR.po`, pelo idioma de **cada jogador** (`player.lang`). Quem traduz é o `ScriptLang` do gdMana, e não o `tr()` da Godot, que tem um idioma só por processo. O gerador de POT da Godot não conhece o `l()`, então o POT do servidor tem o seu: no editor, **Projeto > Ferramentas > Gerar POT do servidor** (plugin gdManaTools), ou pela linha de comando:

  ```
  godot --headless --path . --script res://addons/gdMana/server/exportPot.gd
  ```

  Os dois usam as configurações `gdmana/translation/server_pot` (o `.pot`) e `gdmana/translation/server_pot_sources` (as pastas lidas), no `project.godot`.

  Depois, atualize o `.po` a partir do `server.pot` (Poedit: *Traduzir > Atualizar a partir do arquivo POT*, ou `msgmerge -U --no-wrap server-data/locale/pt_BR.po server-data/locale/server.pot`). NPC novo entra sozinho: o comando lê as pastas inteiras.
- **Interface e itens** (cliente): `tr()` e `locale/pt_BR.po`, com o POT da Godot (*Localização > Modelo POT*). Os nomes dos itens ficam na tabela `server-data/db/items.tsv`: com o plugin gdManaTools ativo e a tabela listada no Modelo POT, eles entram direto no POT. As descrições ficam no `client-data/items.xml` (como no cliente do TMW), lido pelo `TmwItems`, e ainda não entram no POT. O servidor também carrega esse `.po`, para o `getItemName()` dar o nome do item no idioma do jogador.

## Créditos

O projeto usa código, scripts e arte do **The Mana World**, do **The Mana World Brasil (TMW-BR)**, do **eAthena**, do **tmwAthena**, do **ManaVerse** e do **Evol Online**. Os autores, as origens e as licenças de cada parte estão em [CREDITS.md](CREDITS.md).

## Licença

Copyright (C) 2025-2026 Diogo RBG e os autores citados em [CREDITS.md](CREDITS.md).

Este programa é software livre: você pode redistribuí-lo e modificá-lo sob os termos da **GNU General Public License**, versão 3 ou (a seu critério) qualquer versão posterior (`GPL-3.0-or-later`). Ele é distribuído sem nenhuma garantia. O texto completo está em [LICENSE](LICENSE).

**Exceção:** os dados que vêm do TMW-BR (o `client-data/` e, no `server-data/`, o `npcsTmwBr/`, os mapas e as tabelas) continuam sob a licença original, a GNU GPL versão 2 ([client-data/COPYING](client-data/COPYING)).
