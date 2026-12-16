# Comandos do gdMana

Os comandos dos scripts (`ScriptRes`, `PlayerServer`, `Map`...), lado a lado com o equivalente no eAthena/Hercules/Evol. O funcionamento de cada um está no doc do assunto (`docs/gdmana.md`, `docs/combate.md`); os do Hercules que ainda faltam, em `docs/COMANDOS_HERCULES.md`. Comando novo entra aqui: na primeira tabela se tem equivalente, senão em "Exclusivos do gdMana".

## gdMana × eAthena

| gdMana | O que faz | eAthena |
|---|---|---|
| `_onInit()` / `_onTalk()` / `_onUse()` | Mapa pronto / jogador clicou no NPC / jogador usou o item. | `OnInit:` / corpo do NPC / `OnUse` do item |
| `_onTouch()` + `touchSize` no `ScriptNode` | O jogador entrou andando na área do NPC (uma vez por entrada; andar dentro dela não repete). Sem `_onTouch`, roda o `_onTalk`. `touchSize` é a área em tiles: o `xs,ys` do cabeçalho vezes 2, mais 1. | `OnTouch:` / `script Gismo 311,4,4{` |
| `dialog("Nome: texto", ...)` | Falas. **Não pausa.** O que vem antes de `": "` é o falante. | `mes`, `mesn`, `mesq` |
| `narrator("texto", ...)` | Narração sem falante (legenda). **Não pausa.** | `narrator(S_LAST_NEXT, ...)` |
| `setTextVars({'Npc': name})`, `{player}` | Variáveis `{chave}` nos textos (o valor é escapado). | `sprintf`, `strcharinfo(0)` |
| `l("texto em inglês")` | Texto traduzido para o idioma do jogador (`player.lang`), pelo `server-data/locale/*.po`. Argumentos com `%` depois: `l("%d coins") % n`. | `l("...")` |
| `player.l("texto em inglês")` | O `l()` fora de um script de NPC (ex.: os avisos da revanche, no `db`). O número vai com `ScriptLang.formatNumber(n, player.lang)`. | `l("...")` |
| `lg("texto")` / `lg("fem", "masc")` | Como o `l()`, pelo gênero do jogador: a tradução usa o contexto `female`/`male`. Com dois textos, o feminino vem primeiro. | `lg` (Evol) |
| `formatNumber(n)` | O número com a separação de milhar do idioma do jogador: `1.000.000` em português, `1,000,000` em inglês. É um texto: no `l()`, o lugar dele é `%s`. | `format_number` (ML) |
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
| `summon(classe, ms)` (no `useScript`) | Comando do `useScript`: um servo do jogador, pelo `map.summon`. | `summon` (Hercules) |
| `ItemUse.setup({Item.x: ITEM_X})` | Os itens que se usam por um script (`ITEM_*`, um NPC sem mapa, com o `_onUse`): os que conversam ou esperam. Gastar o item é papel do script. O `usedItem` do script diz qual item foi usado. | `doevent "X::OnUse"` / `callfunc` no `item_db` |
| `player.equip(Item.x)` | Equipa o item (o jogador precisa ter) nas posições do `loc` dele, tirando o que estava lá (a arma de duas mãos tira o escudo, e vice-versa). Confere o gênero e o nível mínimo (`lvl`); ignora o pedido durante a conversa e com o jogador morto. O item equipado continua no inventário. | `pc_equipitem` (o pedido do cliente) |
| `player.unequip(Item.x)` | Tira o item do corpo (ele fica no inventário). Também ignorado durante a conversa e com o jogador morto. | `pc_unequipitem` |
| `player.nude()` | Tira todo o equipamento (para o NPC: não confere nada). | `nude` |
| `map.makeItem(Item.x, n, x, y)` | Solta itens no chão do mapa, sem dono (`docs/gdmana.md`, "Itens no chão"). | `makeitem` |
| `player.takeItem(id)` / `player.dropItem(Item.x, n)` | O "pegar" e o "largar" do cliente. | `pc_takeitem` / `pc_dropitem` |
| `shop({Item.x: preço, ...})` / `shop(&'key', condições...)` | Abre ao jogador a loja deste NPC: vende os itens (o preço `-N` é N vezes o `price` do `items.tsv`), ou os da loja `key` das tabelas (`shops.tsv`) com as linhas das condições dadas (textos ou funções, que rodam de novo a cada pedido), e compra os do jogador pelo `sellPrice` (`docs/gdmana.md`, "Lojas"). Lá, recebe o nome de um NPC `shop` e encerra o script; aqui, a conversa continua. | `shop "Nome"` (TMW-BR), o NPC `shop` |
| `player.buyItems({Item.x: n})` / `player.sellItems({Item.x: n})` / `player.closeShop()` | O comprar, o vender e o fechar da loja aberta, do cliente: tudo ou nada. | `npc_buylist` / `npc_selllist` |
| `player.attack(mobId)` / `player.stopAttack()` | O ataque contínuo do cliente (`docs/combate.md`). | `pc_attack` / `pc_stopattack` |
| `player.castSpell('#lum', alvo, mobId)` | Lança a magia pela palavra, no jogador `alvo` (vazio = ele mesmo) ou, se ela aceita monstro, no monstro mais perto com esse nome (com o `mobId`, nesse monstro), conferindo e gastando o que a tabela pede (`docs/gdmana.md`, "Magias"). | `magic_message` (a palavra no chat) |
| `instaHeal(alvo, hp, sp)` (no `effect` das magias) | Comando do `effect`: soma vida e mana ao alvo, de uma vez. | `instaheal` (`magic.conf`) |
| `monTransform(jogador, classe, ms, limiteDeVida)` (no `effect` das magias) | Comando do `effect`: o `player.monTransform`. Ex.: `monTransform(caster, target.mobClass, 30000 * lv, caster.maxHp / 4)`. | `montransform` (Hercules) |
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
| `player.setLook(Look.HAIR, n)` / `player.getLook(Look.HAIR_COLOR)` | Estilo e cor do cabelo (as variáveis `hairStyle` e `hairColor`, com atalhos no `player`), salvos e mandados ao cliente. | `setlook` / `getlook` |
| `player.scStart(Effect.x, ms, valor)` / `player.scEnd(Effect.x)` | Começa (devolve se começou: o valor menor que o ativo não muda; o morto não recebe) / acaba com um efeito com duração. Salvo com o tempo que falta; a morte acaba com todos. O efeito ainda não faz nada (`docs/gdmana.md`, "Personagem"). | `sc_start` / `sc_end` |
| `player.monTransform(classe, ms, limiteDeVida)` / `player.monTransformEnd()` | O jogador na forma do monstro até o tempo acabar, a morte ou (só do gdMana) os golpes tirarem `limiteDeVida` (0 = sem limite) / volta à forma dele. Os monstros da mesma classe não o procuram; não se salva (`docs/gdmana.md`, "Personagem"). | `montransform` (Hercules) |
| `player.scCheck(Effect.x)` / `player.effectValue(Effect.x)` / `player.effectTimeLeft(Effect.x)` | Se o efeito está ativo / o valor dele / os ms que faltam (0 = não está). | `sc_check` / `getstatus(x, 1)` / `getstatus(x, 5)` (Hercules) |
| `player.baseLevel` | Nível do personagem. Mudar recalcula o status. | `BaseLevel` |
| `player.baseExp` | A exp do nível. A profissão (`JobExp`, `JobLevel`) é do jogo: `docs/gdmana.md`, "Profissão". | `BaseExp` |
| `player.getExp(base)` | Dá exp do nível ao jogador e sobe quantos níveis ela alcançar (pelo `exp.txt`; a exp que chegaria à do nível seguinte perde 10% até não chegar). O jogador morto não ganha. | `getexp` |
| `player.nextBaseExp()` | A exp que o nível pede para o próximo (0 no último). | `readparam(NextBaseExp)` |
| `player.statusPoint` / `player.statusUp(Param.VIT)` | Os pontos de atributo (cada nível dá (nível + 14) / 4) / sobe 1 no atributo, pagando (valor + 9) / 10 + 1 pontos (`statusUpCost`). | `StatusPoint` / `statusup` |
| `player.resetStatus()` | Os atributos voltam a 1, com os pontos do nível no `statpoint.txt`, e as skills que pediam atributos baixam de nível ou se desativam (`dropUnmetSkills`; devolve as que mudaram). | `resetstatus` |
| `player.savePoint('007-4', x, y)` | Guarda o ponto de retorno (`player.saveMap`, `saveCell`), para onde o jogador volta ao reviver. O mapa de uma instância vale sem ela (`'007-4#12'` guarda `'007-4'`). | `savepoint` |
| `player.readParam(Param.STR)` | Atributo base, sem bônus (`STR`, `AGI`, `VIT`, `INT`, `DEX`, `LUK`). Os mesmos valores estão em `player.strength`, `agility`... | `readparam(bStr)` |
| `player.calcStatus()` | Recalcula a vida e a mana máximas, o ataque, a defesa, o acerto, a esquiva e a velocidade de ataque pelo nível, pelos atributos e pelo equipamento. Roda sozinho ao mudar qualquer um deles. | `pc_calcstatus` |
| `player.temp['x']` | Variáveis temporárias do personagem: valem para todos os NPCs até o logout e não são salvas. | `@x` |
| `map.disableNpc(id)` / `map.enableNpc(id)` | Desliga / liga o NPC (o `visible` do `ScriptNode`). Desligado, não começa conversa; ligar pela primeira vez roda o `_onInit()`. | `disablenpc` / `enablenpc` |
| `npcTalk('texto')` / `npcTalk('texto', 'miraj')` | O NPC (este ou outro do mapa) fala sobre a cabeça, para quem está perto, sem abrir a caixa (`docs/gdmana.md`, "API de diálogo"). | `npctalk` |
| `map.players()` | Jogadores no mapa (`players().size()` conta). | `getmapusers` |
| `player.warp('007-4', x, y)` | Leva o jogador ao tile (x, y) do mapa (o id do `Map`, que pode ser o atual; numa instância, a cópia dela, se houver). `'007-4#'` é o público, mesmo de dentro da cópia. O script e a conversa continuam. Devolve `false` se o mapa não está carregado. `'SavePoint'` (ou `'Save'`) leva ao ponto de retorno, no mapa público, e `'Random'`, a um tile livre sorteado do mapa atual. Destino em parede, fora do mapa ou o (0, 0) vira um tile livre sorteado (precisa do `grid` do `Map`). Quem chega fica 5 s invencível. | `warp` |
| Nó `MobSpawnNode` no mapa (`mobClass`, `amount`, `size`, `delay1`, `delay2`) | Spawn de monstros (`docs/combate.md`). | `monster` dos `_mobs.txt` |
| `npc` + `event` no `MobSpawnNode`: `func _onColmeia(mob: Mob)` | Evento de morte: a função do NPC roda na cópia de quem matou e recebe o `Mob` (`docs/combate.md`, "Monstros nos scripts"). | `Mob007::On1337_1` |
| `map.monster(x, y, classe, n, _onKill)` / `map.areaMonster(x0, y0, x1, y1, classe, n, _onKill)` | Monstros que não renascem; o evento (opcional) é uma função do script, com ou sem `.bind`. | `monster` / `areamonster` |
| `map.killMonster(_onKill)` / `map.killMonster()` | Somem os monstros com o evento, sem exp nem drops / todos os que não renascem, menos os servos. | `killmonster` / `killmonster ..., "All"` |
| `map.summon(player, classe, ms, n)` | Monstros que lutam pelo jogador por `ms` ms (`Map.FOREVER`, sem tempo; `docs/combate.md`, "Servos"). | `summon` (Hercules) |
| `map.mobCount(_onKill)` | Os vivos com o evento. Sem o -1 do eAthena: o morto não conta, nem no evento dele. | `mobcount` |
| `player.message('texto')` | Aviso só para o jogador (sinal `messaged`). | `message strcharinfo(0), ...` |
| Nó `WarpNode` no mapa (`destMap`, `destCell`, `size`) | Warp de tile: quem entra na área andando vai para o destino. `size` é o `xs,ys` + 2 (`-1,-1` = 1x1). | `warp` dos `_warps.txt` |
| `map.createInstance('Nome', ['007-4'], player)` | Cria a instância (`MapInstance`) com uma cópia de cada mapa, que já roda os `_onInit` e os spawns. Com o dono, `null` se ele já tem uma com esse nome (`docs/gdmana.md`, "Mapa, warp e toque", Instâncias). | `instance_create` + `instance_attachmap` + `instance_init` |
| `inst.destroy()` | Acaba com ela: quem está dentro vai ao ponto de retorno (sem ele, ao público, no mesmo tile), e a conversa com um NPC dela acaba. | `instance_destroy` |
| `inst.setTimeout(vida, vazia)` | Ela acaba `vida` segundos depois, ou depois de `vazia` segundos sem ninguém dentro (0 = sem limite). | `instance_set_timeout` |
| `inst.mapName('007-4')` / `inst.id` / `inst.ownerName` | O id da cópia (`'007-4#12'`), para o warp de quem está fora / o da instância / o `playerName` do dono. | `instance_mapname` / `instance_id` / `instanceowner` (Evol) |
| `inst.warpAll('007-4', x, y)` | Leva todos de dentro ao tile (na cópia dela, se houver). | `instance_warpall` |
| `error(msg)` | Erro com arquivo e linha do script do NPC (pelo `ManaLog`, `docs/gdmana.md`, "Erros"). | `consolemes`, `debugmes` |

## Exclusivos do gdMana

| Comando | O que faz |
|---|---|
| `_onStart()` | Primeira interação do jogador com o NPC (cada jogador tem sua cópia do NPC). |
| `ManaLog.error(msg)` / `warning(msg)` / `ManaLog.handler` | Os erros e avisos do gdMana, que o `handler` pode receber no lugar do `push_*` (`docs/gdmana.md`, "Erros"). |
| `hasQuest(Quest.x)` / `delQuest(Quest.x)` | Confere se a quest existe / apaga a quest. |
| `getQuestBit(Quest.x, bit)` / `setQuestBit(Quest.x, bit, on)` | Flags como bits (0 a 63) da quest, sem mexer nos outros (no lugar de `bitwise_get`/`bitwise_set`). |
| `hasElapsed(desde, s)` / `timeLeft(desde, s)` | Já passaram `s` segundos desde `desde`? / Quantos faltam. Ex.: `if not hasElapsed(getQuestTime(Quest.x), DAY): ...` |
| `isToday(t)` | A hora `t` é de hoje (fuso do servidor)? Para quest diária que vira à meia-noite. |
| `MINUTE`, `HOUR`, `DAY`, `WEEK` | Durações em segundos. |
| `randWeighted(5, 10, 15, 70)` | Índice sorteado pelos pesos (chance = peso / soma, sem precisar somar 100). Use com `match`; o último peso pode ser o "nada acontece". |
| `shopConditions(&'key')` | As condições que aparecem na loja `key` das tabelas (`shops.tsv`), para o script escolher as que passa ao `shop()` (`docs/gdmana.md`, "Lojas"). |
| `chance(5)` | `true` com 5% de chance (aceita fração, como `2.5`). |
| `await menuLoop([op('A', falas), ..., op('Tchau.', falas).exit()])` | `menu` que se repete até o jogador escolher uma opção marcada com `.exit()` (que também roda as falas ou a função dela; se a função devolver `false`, o menu volta). Devolve o índice dessa opção. No eAthena, é o `goto L_Menu` no fim de cada opção. |
| `await flow(_inicio)` | Conversa em grafo, o `goto` sem recursão: cada nó (função) devolve o próximo (`return _curar`) ou nada para terminar (`docs/gdmana.md`, "Conversa em grafo"). |
| `opOnce(texto, falas)` / `await menuLoop(opcoes, limite)` | Menu rotativo: a opção `opOnce` some depois de escolhida, e o `menuLoop` (ou o `menu`) mostra só as `limite` primeiras não lidas (as `op` comuns aparecem sempre). Ex.: `server-data/npcs/npcTopicos.gd`. |
| `map.isNpcEnabled(id)` | Confere se o NPC está ligado. |
| `hasItem(Item.x, n)` | Atalho para `countItem(x) >= n`. |
| `delItemAll(Item.x)` | Tira todos (atalho para `delItem(x, countItem(x))`); devolve quantos tirou. |
| `changeItems(take, give)` | Troca: tira `take` e dá `give`, ou nada, se falta algo de `take` (o que não cabe cai no chão, como no `addItem`). Ex.: `changeItems({Item.croconut: 1}, {Item.halfCroconut: 2})`. |
| `checkItems(take, give)` | Os mesmos argumentos do `changeItems`, só confere se a troca é possível (e se `give` cabe). |
| `player.getVar(nome)` / `player.setVar(nome, valor)` / `Registry.declareVar(nome, escopo, padrão, mín, máx)` | Variável do jogador declarada (int ou String, com limites), salva e mandada ao cliente conforme o escopo (`SERVER`, `OWNER`, `PUBLIC`); avisa pelo `varChanged` (`docs/gdmana.md`, "Personagem"). |
| `map.furious(player, classe, ms)` | Um monstro em fúria, que só persegue esse jogador (`docs/combate.md`, "O monstro em fúria"). |
| `player.fitItems(give, take)` | Se os itens cabem no inventário (peso, espaços e máximo da pilha): `OKAY`, `TOO_HEAVY`, `INV_FULL` ou `STACK_FULL`. |
| `player.weight()` / `player.maxWeight` / `player.isOverweight()` | O peso do inventário / o máximo que o jogador carrega / se ele chegou à metade do máximo, em que a vida e a mana não voltam sozinhas (`docs/gdmana.md`, "Peso"). |
| `questStateError(Quest.x)` | Estado de quest inesperado: avisa o jogador e registra o erro com a linha do NPC. |
| `warning(msg)` | Aviso com arquivo e linha do script do NPC. |
| `hasUnread()` | Há fala nova desde a última pausa? Ex.: `if hasUnread(): await close()`. |
| `setTextVarsBBCode({chave: valor})` | Variáveis cujo valor tem BBCode de propósito (não é escapado). |
| `await page('ranking', {'tabela': mdTable(...)})` / `await pageText(markdown, vars)` | Página com partes montadas pelo script / inteira no script. Devolvem a resposta do link `[texto](op:x)` (`docs/gdmana.md`, "Páginas dinâmicas"). |
| `mdTable`, `mdList`, `mdItem`, `mdItems`, `mdSkill`, `mdLink`, `md` | Tabela, lista, item com ícone, tabela de itens, skill com ícone, link e Markdown à mão, para as páginas. |
| `getSkillName(Skill.x)` | Nome traduzido da skill (o `name` do `skills.tsv`). |
| `player.dropUnmetSkills()` | Baixa as skills ao maior nível cujos atributos mínimos o jogador tem (0 = desativa) e desativa, em cadeia, as que dependem de uma desativada; devolve as que mudaram. |
| `player.hasSkillStats(Skill.x, lv)` / `player.canLearnSkill(Skill.x)` | Os atributos chegam aos mínimos da skill no nível `lv` (`stats` do `skills.tsv`; sem `lv`, o que o jogador tem) / dá para ativar a skill ou subir um nível dela: a skill do `requires` com nível 1 ou mais, os atributos do próximo nível e o nível abaixo do máximo (`docs/gdmana.md`, "Personagem"). |
| `[page]` no texto | Corta a fala em páginas do mesmo falante (também na tradução). |
| `player.simulate(npcId, escolhas)` / `simulateItem(Item.x, escolhas)` / `simulateTouch(npcId, escolhas)` | Jogador simulado: responde sozinho e devolve `ok`, `error` e o `transcript` da conversa. |
| `player.cancelTalk()` | Encerra a conversa sem rodar o resto do script. |
| `player.moveTo(cell)` / `player.cell` | O cliente avisa o tile novo do jogador (quem anda é ele), e o servidor vê se ali há um warp ou a área de toque de um NPC. O passo que não vale (longe, em parede ou rápido demais) é recusado, e o cliente volta ao tile anterior (`docs/gdmana.md`, "O servidor confere cada passo"). Chegar pelo warp não conta: quem cai em cima de um warp só vai por ele depois de sair e voltar. Conversando, não toca em nada. |
| `player.setMotion(ponto, velocidade, graus)` / `player.point`, `velocity`, `angle`; sinal `player.motionChanged` | Como os outros veem o jogador andar, em pixels e só para o desenho (o `cell` continua valendo para as regras). Ponto longe do `cell` ou em parede é recusado (`docs/gdmana.md`, "O que o cliente vê"). |
| `player.touchNpc(npcId)` | Roda o `_onTouch()` do NPC e espera, como se o jogador entrasse na área (útil em teste). |
| `player.warped(map, cell)` | Sinal do warp, no servidor (o cliente troca de mapa pelo `player.world`). |
| `player.world` (`WorldChannel`) / `WorldView` / `NetWorldChannel.new(netWorld, peerId)` / `map.sendMap(player)` | O que o jogador vê do mapa (NPCs, monstros, itens no chão, golpes, os outros jogadores), como o `channel` é a conversa / o lado do cliente local, que guarda o mapa e avisa por sinais / o do jogador remoto (`docs/rede.md`) / manda o mapa inteiro (`docs/gdmana.md`, "O que o cliente vê"). |
| `PlayerSession` / `LocalSession.new(player)` / `NetSession.new(state, dialog, world, chat)` / `player.statList()` | O jogador como o cliente o vê (estado, sinais e pedidos), sem conhecer o `PlayerServer` / a versão com o servidor no mesmo processo / a pela rede (`docs/rede.md`) / o status inteiro, para quem entra (`docs/gdmana.md`, "A sessão do jogador"). |
| `player.spellList()` / `player.spellsChanged(magias)` | As magias que o jogador pode lançar, com o custo, a recarga e o alcance dele / o sinal de quando mudam (`docs/gdmana.md`, "Magias"). |
| `player.chat(canal, 'texto')`; sinais `chatted`/`chatFailed`; `Registry.chatChannels`; `map.allPlayers()` | O jogador fala a quem está perto (`''`), a todos (`'#world'`) ou a um só (`'@Nome'`) (`docs/gdmana.md`, "Chat") / os jogadores de todos os mapas. |
| `player.equipChanged(item, pos, equipado)` / `player.equipment` | Sinal do equipamento (equipar, tirar, ou o `delItem` do último item equipado), para o cliente trocar o sprite / o item de cada posição (um bit de `ItemRes.Loc` por chave). |
| `map.mapId` / `map.instanceId` | O id do mapa, o mesmo em todas as cópias / o da instância (`''` = o mapa público). |
| `map.instance` / `map.findInstance('Nome', player)` / `inst.maps()`, `inst.players()`, `inst.isDestroyed` | A instância da cópia (`null` = o mapa público) / a de nome dito e daquele dono (sem ele, a sem dono) / as cópias e os jogadores dentro delas, e se ela acabou. |
| `map.getMap(id)` / `map.touchAt(cell)` | O mapa carregado `id` (um irmão do `Map`; numa instância, a cópia dela, se houver) / o warp ou NPC de área que cobre o tile (se as áreas se sobrepõem, vale o primeiro filho). |
| `map.grid` (`MapGrid`) / `map.isWall(cell)` / `map.findPath(de, para)` | As paredes do mapa (o `.gat` do eAthena; no TMW-BR, salvas pelo `bakeTmx.gd` em `server-data/maps/`) / se o tile é parede ou fora do mapa / o caminho tile a tile desviando delas (o mesmo do cliente). |
| `map.randomFreeCell()` / `map.landingCell(cell)` | Um tile livre sorteado (o `pc_randomwarp`) / onde quem chega ao tile fica de fato (o `pc_setpos`: parede, fora do mapa ou (0, 0) = sorteado). |
| `map.npcList()` / `map.npcChanged(id, ligado)` | Os NPCs com aparência, como o cliente os desenha (`id`, `name`, `sprite`, `cell`, `enabled`) / sinal de NPC ligado ou desligado (chega ao cliente pelo `player.world`). |
| `map.playerList(quemVê)` / `player.info()` / `player.publicVars()`; sinais `map.playerEntered`, `map.playerLeft`, `player.moved(cell)` | Os jogadores do mapa, como os outros os veem / um deles / as variáveis `PUBLIC` dele / entrou no mapa, saiu, andou (`docs/gdmana.md`, "O que o cliente vê"). |
| `map.mobs`, `getMob(id)`, `mobList(quemVê)`, `mob.isAsleep()`, `servantsOf(player)`, `checkRange(...)`; sinais `mobSpawned`, `mobWalked`, `mobDied`, `playerHitMob`, `mobHitPlayer` | Os monstros do mapa e os avisos, que chegam ao cliente pelo `player.world` (`docs/combate.md`). |
| `Registry.setupMobs(MobRes.readRows(linhas))` | A tabela de monstros do jogo (`MobRes`; `docs/combate.md`). |
| `Registry.setupSkills(enum, linhas)` / `Spell.setup(Spell.readRows(linhas))` | O enum de skills e o `maxLevel`, o `requires` e o `stats` de cada uma / as magias do jogo (`docs/gdmana.md`, "Personagem" e "Magias"). |
| `Mob.setupReward(func(player, mob, share))` / `mob.expFor(share)` | O que cada jogador ganha pela morte de um monstro (padrão: só a exp do nível) / a exp do monstro para a parte `share` do jogador (`docs/combate.md`, "Recompensa"). |
| `Mob.setupServant(func(mob))` / `mob.status.recalc()`, `baseStat(s)`, `MobStatus.baseOf(res, s)` | O ajuste do jogo no status de cada servo que nasce, também no warp / refazer as contas depois de mudar os `stats`, e o atributo da classe (`docs/combate.md`, "Servos"). |
| `Mob.setupServantReward(func(servant, mob, share))` | O que cada servo ganha pela parte dele no dano (padrão: nada; o dono ganha a dele também). |
| `map.addFloorItem(...)`, `clearFloorItem`, `floorItemList`, `floorItemAdded`/`Removed`; `player.pickedUp`/`pickupFailed` | Itens no chão com donos (os drops) e os avisos (`docs/gdmana.md`, "Itens no chão"). |
| `map.isNpcNear(id, cell)` | Do tile `cell` dá para conversar com o NPC? (a até `Map.AREA_SIZE + 1` = 15 tiles; o sem aparência, de qualquer lugar). O `talkNpc` confere e recusa quem está longe (o `npc_checknear` do eAthena). |
| `Map.distance(a, b)` | A distância em tiles como o eAthena conta: o maior dos dois eixos (a diagonal vale 1). |
| `player.isFemale()` / `player.isMale()` | Atalhos para `player.sex == PlayerServer.Sex.FEMALE` / `MALE` (no eAthena, `Sex == 0` / `Sex == 1`). |
| `player.takeDamage(dano, mob := null)` / `player.died` | O golpe recebido (o `pc_damage` do eAthena), com o monstro que o deu: tira da vida e, sem ela, mata (sinal `died`). |
| `PlayerServer.setupDeathPenalty(func(player, mob))` | O que o jogador perde ao morrer (padrão: nada; `docs/combate.md`, "A revanche"). |
| `PlayerServer.setupItemFields(func(player, item))` / `player.refreshItemFields(item := 0)`, `itemFields`, `itemFieldsChanged` | Os números do item que mudam com o jogador, na dica (o nível do companheiro no ovo) / pedir de novo quando mudam (`docs/gdmana.md`, "Números do item na dica"). |
| `player.respawn()` / `player.respawned` | O "reviver" do cliente: o morto volta com metade da vida, no ponto de retorno (sinal `respawned` antes do warp). |
| `player.leveledUp(nivel)` | Sinal da subida de nível, para o efeito do cliente. |
| `player.expGained(quantidade)` | Sinal da exp do nível que o `getExp` deu, para o aviso do cliente. |
| `player.sit()` / `player.stand()` / `player.sitting`, `sitChanged(sentado)` | O sentar do cliente: a vida e a mana voltam no dobro da velocidade (`docs/gdmana.md`, "Sentar"). |
| `player.statusChanged(tipo, valor)` | Sinal de um valor do status que mudou (`PlayerServer.Stat`: vida, mana, os máximos, nível, exp, pontos, atributos, alcance, peso (e o máximo) e espaços do inventário), para as barras do cliente (o `clif_updatestatus` do eAthena). |
| `player.isInvincible()` / `player.endInvincible()`; sinal `invincibleChanged(ms)` | Os monstros ignoram o jogador 5 s depois de entrar no jogo, do warp e do respawn; andar, usar um item ou atacar acaba antes. |
| `PlayerStore` / `TextPlayerStore.new(pasta)` / `SqlitePlayerStore.new(banco)` / `player.toData()` / `fromData(dados)` | Onde o servidor guarda os jogadores (interface) / a versão em texto, um arquivo por jogador, para conferir o que se salva / a de produção, em SQLite, com o `saveMany` numa transação / os dados do jogador que duram entre sessões / pôr os dados no jogador antes de ele entrar no mapa (`docs/gdmana.md`, "Salvar e carregar"). |
| `PlayerServer.setupLevels(exp.txt, statpoint.txt)` | Lê as tabelas de nível do jogo, um número por linha (no `db`: as do TMW-BR, em `server-data/db/`). |
| `listQuests()`, `listItems()`, `player.listStatus()`, `map.listNpcs()`, `db.listItems()` | Listagens para depuração. |
| `ScriptLang.setup([pastas])` | Carrega os `.po` que o `l()`/`lg()` usam (no `db`: `server-data/locale` e `locale`). Chamar de novo relê os arquivos. |
| `ScriptPage.setup([pastas])` | As pastas dos textos do `page()`, `<id>.<idioma>.md` (no `db`: `server-data/pages`). |
| `ScriptLang.exportPot(pot, [pastas])` | Gera o `.pot` com os textos de `l()` e `lg()` dos scripts (`docs/gdmana.md`, "Tradução por jogador"). |
