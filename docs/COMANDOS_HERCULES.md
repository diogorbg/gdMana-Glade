# Comandos do Hercules / Evol

Referência para portar scripts do Evol Online / Moubootaur Legends (ML) para o gdMana, e fonte de ideias para a API.

- A lista do plugin evol-hercules foi conferida no `src/emap/init.c` (104 comandos) e as funções do ML no `npc/functions/main.txt` do serverdata.
- O resto do Hercules é um resumo de memória com as assinaturas simplificadas. Na dúvida, veja o `doc/script_commands.txt` do Hercules.

## As três camadas

Um script do ML mistura três origens. Saber de onde vem cada comando ajuda a decidir se ele é "do motor" (vai para o gdMana) ou "do jogo" (vai para o `NpcBase`).

| Camada | Onde fica | Exemplos |
|---|---|---|
| **Hercules** (o motor, em C) | `doc/script_commands.txt` | `mes`, `menu`, `getitem`, `warp`, `addtimer` |
| **Plugin evol-hercules** (C, adapta ao cliente Mana) | [`src/emap/init.c`](https://gitlab.com/evol/evol-hercules/-/blob/master/src/emap/init.c) | `l`, `getq`/`setq`, `rif`, `setcamnpc`, `npctalk3` |
| **Serverdata do ML** (funções escritas em script) | `npc/functions/*.txt` | `mesn`, `mesq`, `mesc`, `narrator`, `g`, `any` |

### Legenda

- ✅ já existe no gdMana, com o nome entre parênteses
- ⭐ **interessante para o gdMana**
- 📝 já está previsto (stub no `npc.txt` ou item do `docs/planejamento.md`)
- ➖ não precisa: a Godot/GDScript já resolve, ou é coisa específica de Ragnarok

---

## Os mais interessantes para o gdMana

Em ordem de quanto mudariam a escrita de NPCs:

1. ⭐ **Eventos** (`OnInit`, `OnTouch`, `OnTimer`, `OnPCLoadMapEvent`, `OnNPCKillEvent`...). Hoje o gdMana tem `_onInit`, `_onStart`, `_onTalk`, `_onUse`, `_onTouch` e o evento de morte do monstro (`player.runEvent`). Faltam os eventos do jogador: entrou no mapa, saiu, morreu, subiu de nível. No Hercules, o próprio label do script é o evento; aqui, uma função do NPC disparada pelos sinais do `Map`/`PlayerServer`, pelo `runEvent`.
2. ⭐ **Escopos de variável** (ver a [tabela abaixo](#escopos-de-variável)). O plano de criar as cópias quando o jogador entra no mapa e apagar quando ele sai casa bem com o Hercules, onde o NPC não guarda nada do jogador. O que precisa sobreviver vai para a quest. ✅ A **variável temporária do personagem** (`@x`), que dura até o logout e atravessa mapas, é o `player.temp`.
3. ✅ **Quest com tempo** (`getqtime` do Evol): `getQuestTime`/`setQuestTime`, à parte do valor, com `hasElapsed`, `timeLeft` e `isToday` para as quests diárias e as esperas do ML ("volte amanhã"). O `getq2`/`getq3` ficam de fora: a quest é um `int` de 64 bits, e os bits cobrem.
4. ⭐ **Timers**:
   - `addtimer`/`deltimer`: por jogador, roda um label do NPC depois de N ms, mesmo fora da conversa.
   - `initnpctimer` + `OnTimer<ms>`: do NPC, sem jogador.

   📝 No plano por mapa, um timer de jogador ligado à cópia some quando ele sai do mapa. Decidir se o timer é do jogador (sobrevive) ou do NPC (cancelado junto).
5. **Falas fora do diálogo**: ✅ `npctalk` (`npcTalk`); 📝 `npctalk3` (só para o jogador); ⭐ `emotion`.
6. 📝 **Câmera**: `setcamnpc`, `setcam`, `movecam` e `restorecam`. Combina com o `Tween.tween_await()` da 4.7.
7. ✅ **`warp` e `savepoint`** (`player.warp`, `player.savePoint`): o warp descarta as cópias dos NPCs do mapa antigo, e a conversa continua.
8. ⭐ **NPC que se mexe e some**:
   - `npcwalkto`, `setnpcdir`, `npcsit`/`npcstand` e `movenpc`.
   - Para todos: `enablenpc`/`disablenpc` e `hideonnpc`/`hideoffnpc`.
   - **Só para um jogador**: `cloakonnpc`/`cloakoffnpc` (Hercules). Esconder por jogador é muito usado em quest ("o baú some depois de aberto").
9. ⭐ **`requestitem`/`requestitems`** (Evol): o cliente abre o inventário para o jogador **escolher** o item que vai entregar. É bem melhor do que um menu com a lista de itens.
10. ⭐ **`input`**: pede um número ou texto ao jogador (quantidade para comprar, senha, nome). Seria uma pausa nova no `DialogChannel` (`showInput`/`answer(valor)`).
11. ⭐ **`showavatar` e `setnpcdialogtitle`** (Evol): retrato e título na caixa de diálogo. Caberiam no `DialogBox` como campos das falas (`'avatar'`, como já existe `'style'`).
12. ⭐ **Máscaras de mapa e células** (Evol):
    - `setmapmask`/`sendmapmask` ligam e desligam camadas do mapa, para todos ou por jogador.
    - `setcells`/`delcells` mudam a colisão (porta que abre).
    - `setfakecells` faz o mesmo só para um jogador.

    Na Godot, isso vira visibilidade de nós e o `MapGrid.setWall` (que já existe no servidor).
13. ✅ **Monstros com evento**: `monster`/`areamonster` com `"NPC::OnMorte"`, `killmonster` e `mobcount` (`map.monster`... `docs/combate.md`).
14. ⭐ **Instâncias** (`instance_create`, `instance_attachmap`...): um mapa privado por jogador ou grupo, com NPCs próprios. O plano de "NPCs vivem enquanto o jogador está no mapa" é meio caminho andado.
15. ✅ **Utilidades do ML** que valem como atalho: `any(...)`, `askYesNo()`, `g(fem, masc)` e `lg`.

---

## Escopos de variável

No Hercules, o prefixo do nome decide onde a variável mora e quanto ela dura. Sufixo `$` = string.

| Hercules | Dono e duração | Hoje no gdMana | No plano "cópias só enquanto o jogador está no mapa" |
|---|---|---|---|
| `.@x` | a execução do script | variável local (`var x`) | igual |
| `@x` | personagem, **até o logout** | ✅ `player.temp['x']` (um `Dictionary` não salvo, de todos os NPCs) | igual |
| `x` (sem prefixo) | personagem, permanente | quests (`getQuest`/`setQuest`) | igual: é o que o NPC "resgata" depois |
| `#x` | conta, permanente | — | futuro (vários personagens por conta) |
| `##x` | conta, em todos os servidores | — | ➖ |
| `.x` | NPC, até reiniciar o servidor (compartilhada) | variável no `ScriptRes.original` | igual, se o original ficar vivo enquanto o servidor roda (só as cópias são descartadas) |
| `$x` | servidor, permanente | — | autoload salvo em disco |
| `$@x` | servidor, até reiniciar | — | autoload |
| `'x` | instância | — | junto com as instâncias |

Arrays são as mesmas variáveis com índice (`.@a[3]`), e `getarraysize` dá o tamanho. No GDScript, é `Array`/`Dictionary` normal.

---

## Estrutura de um script

```c
// mapa,x,y,direção<TAB>script<TAB>Nome mostrado#id<TAB>sprite,área_x,área_y,{
003-1,57,40,0	script	Elmo#inicio	NPC_ELMO,2,2,{
	mesn;                        // [Elmo]
	mesq l("Olá, %s!", strcharinfo(0));
	next;
	if (getq(ShipQuests_Elmo) == 0) goto L_Primeira;
	close;
L_Primeira:
	setq ShipQuests_Elmo, 1;
	close;
OnInit:                          // label = evento
	initnpctimer;
	end;
OnTimer5000:
	npctalk l("Que calor...");
	initnpctimer;
	end;
OnTouch:                         // jogador pisou na área 2x2
	npctalk3 l("Ei, você!");
	end;
}
-	script	Sistema	NPC_HIDDEN,{  // "-" = NPC flutuante, sem lugar no mapa
	function script F_Exemplo { return getarg(0) * 2; }
}
```

| Hercules | gdMana |
|---|---|
| bloco do NPC na cena do mapa | `ScriptNode` com o recurso embutido |
| `Nome#id` (o `#id` some do nome mostrado) | nome do nó (`npcId`) + `ScriptRes.name` |
| `goto`, `callsub L_x`, labels | ➖ funções do GDScript |
| `function script F_x` + `callfunc "F_x"` | ➖ funções estáticas ou no `NpcBase` |
| `getarg(n)`, `return` | ➖ parâmetros e `return` |
| `end;` | `return` (o `_onTalk` acabou) |
| `freeloop`, `sleep` (solta o jogador), `awake` | ➖ / ✅ só o `sleep2` (`sleep(ms)`) |
| `doevent "NPC::label"` | ✅ `useItem` (o `OnUse` do item) / ⭐ chamar evento de outro NPC |
| `donpcevent "NPC::label"` (sem jogador) | ⭐ idem, sem jogador |

---

## Diálogo

| Comando | O que faz | gdMana |
|---|---|---|
| `mes "texto"` | uma linha na caixa, sem pausar | ✅ (`dialog`) |
| `mesn {"nome"}` (ML) | linha `[nome]`; sem argumento, o nome do NPC | ✅ (`dialog("Nome: ...")`) |
| `mesq "texto"` (ML) | fala entre aspas | ✅ (`dialog`) |
| `mesc "texto", cor` (ML) | linha colorida (`##N...##0`) | ✅ BBCode na fala |
| `col`, `b` (ML) | cor e negrito no meio do texto | ✅ BBCode |
| `img "nome"` (ML) | imagem na caixa | ⭐ (o `[img]` do BBCode abre qualquer recurso; nas páginas, `![](item:id)`) |
| `narrator {flags,} "texto"...` (ML) | narração sem falante | ✅ (`narrator`) |
| `speech {flags,} "texto"...` (ML) | várias falas do NPC de uma vez | ✅ (`dialog` com várias strings) |
| `mesf "fmt", ...` | `mes` com `sprintf` | ✅ (`setTextVars`) |
| `next` | espera o clique | ✅ (`await next()`) |
| `close` | botão "fechar" e fim do script | ✅ (`await close()` + `return`) |
| `close2` | botão "fechar", e o script continua | ✅ (`await close()`) |
| `clear` (Evol) | limpa a caixa | ➖ a paginação é do canal |
| `closeclientdialog` / `closedialog` (Evol) | fecha a caixa no cliente, sem clique | 📝 |
| `setnpcdialogtitle "t"` (Evol) | título da caixa | ⭐ |
| `showavatar {id}` (Evol) | retrato na caixa | ⭐ |
| `dispbottom "texto"` | mensagem no chat do jogador | 📝 (`displayBottom`) |
| `message "jogador", "texto"` | idem, para outro jogador | ✅ (`player.message`) |
| `npctalk "texto" {,"npc"}` | balão sobre o NPC, para todos | ✅ (`npcTalk`) |
| `npctalk3 "texto"` (Evol) | balão sobre o NPC, só para o jogador | 📝 (`npcTalk3`) |
| `npctalkonce "texto"` (ML) | `npctalk` com trava de tempo (não repete) | ⭐ |
| `announce`, `mapannounce`, `areaannounce` | anúncio global, no mapa ou numa área | ⭐ |
| `emotion e_x {,alvo}` (Evol) | emote sobre o NPC ou o jogador | ⭐ |
| `tutmes "texto"` (ML) | dica de tutorial, se o jogador ligou | ➖ do jogo |

## Menus e entrada

| Comando | O que faz | gdMana |
|---|---|---|
| `menu "A", L_A, "B", L_B` | opções que pulam para labels | ✅ (`menu([op(...)])`, com função) |
| `select("A:B:C")` / `select("A", "B")` | devolve o índice (a partir de 1) e preenche `@menu` | ✅ (`await select()`, a partir de 0) |
| `prompt(...)` | `select` que deixa cancelar (devolve 255) | ⭐ opção "cancelar" do canal |
| `rif(cond, "texto")` (Evol) | o texto se `cond`, senão `""` (esconde a opção) | ✅ (`opIf`) |
| `menuaction(x)`, `menuimage(a, b)` (ML) | opção com formato especial no cliente | ➖ |
| `askyesno()` (ML) | menu sim/não pronto | ✅ (`await askYesNo()`, devolve `bool`) |
| `input .@var {,min, max}` | pede número ou texto | ⭐ |
| `requestitem` / `requestitems {n}` (Evol) | o jogador escolhe item(ns) do inventário | ⭐ |
| `requestlang` (Evol) | pergunta o idioma | ✅ (`await requestLang()`) |

## Tradução e texto

| Comando | O que faz | gdMana |
|---|---|---|
| `l("texto", args...)` (Evol) | traduz pelo idioma **do jogador** | ✅ (`l()`) |
| `lg(...)` (Evol, obsoleto) | tradução pelo gênero | ✅ (`lg()`) |
| `g(fem, masc)` (ML) | escolhe pelo `Sex` (`Sex == 0`, feminino, é o primeiro) | ✅ (`g`, com `player.sex`) |
| `getitemlink(id)` (Evol) | link clicável do item | ✅ (`db.getItemTag`; o clique 📝) |
| `getquestlink`, `getmonsterlink` (ML) | links de quest e de monstro | ⭐ junto com o do item |
| `sprintf`, `sscanf` | formatação | ➖ `%` / `format()` do GDScript |
| `getstrlen`, `substr`, `explode`, `implode`, `strpos`, `replacestr`, `strtolower` | strings | ➖ métodos de `String` |

## Quests e variáveis do personagem

| Comando | O que faz | gdMana |
|---|---|---|
| `getq(Q)` / `setq Q, v {,v2, v3}` (Evol) | valor da quest no log | ✅ (`getQuest`/`setQuest`) |
| `getq2`, `getq3`, `setq2`, `setq3` (Evol, ML) | 2º e 3º valores da quest | ⭐ ou bits (`getQuestBit`) |
| `getqtime(Q)`, `setqtime` (Evol, ML) | tempo guardado na quest | ✅ (`getQuestTime`/`setQuestTime`, com `hasElapsed`, `timeLeft` e `isToday`) |
| `compareandsetq Q, atual, novo` (ML) | troca só se estiver no valor esperado | ✅ (`compareAndSetQuest`, devolve se mudou) |
| `setquest`, `completequest`, `erasequest`, `questprogress` | quest log nativo do Hercules | ➖ o Evol usa `getq`/`setq` |
| `QUEST & bit` (TMW Legacy, ML) | flags em bits | ✅ (`getQuestBit`/`setQuestBit`) |
| `setd "nome"+i, v` / `getd(...)` | variável por nome montado | ➖ `Dictionary` |
| `getvariableofnpc(.x, "NPC")` | variável `.x` de outro NPC | ⭐ `map.getNpc("x").original` |
| `getvariableofpc(x, id)` | variável de outro jogador | ⭐ |
| `getvaultvar`, `name2vault`, `islegacyaccount` (ML) | conta "Vault" do TMW, entre servidores | ➖ do ML (stub 📝 `isLegacyAccount`) |

## Inventário e dinheiro

| Comando | O que faz | gdMana |
|---|---|---|
| `getitem id, n` | dá item | ✅ (`addItem`) |
| `delitem id, n` | tira item (erro se não tiver) | ✅ (`delItem`, devolve `false`) |
| `countitem(id)` | quantidade | ✅ (`countItem`, `hasItem`) |
| `getitemname(id)` | nome traduzido | ✅ (`getItemName`) |
| `getiteminfo(id, tipo)` | campo da item_db | ✅ (`Registry.getItem(id).campo`) |
| `checkweight(id, n)` | cabe no inventário? | ✅ (`checkItems`, `player.fitItems`) |
| `getitem2`, `delitem2`, `countitem2` | item com refino e cartas | ➖ Ragnarok |
| `getinventorylist` | preenche arrays `@inventorylist_*` | ✅ (`listItems`) |
| `rentitem id, segundos` | item que expira | ⭐ talvez |
| `makeitem id, n, "mapa", x, y` | larga item no chão | ✅ (`map.makeItem`) |
| `getareadropitem(...)` (Evol) | conta itens no chão de uma área | ⭐ |
| `Zeny += n` | dinheiro (é um parâmetro do personagem) | ✅ moeda como item (`ItemRes.Type.COIN`) |
| `equip`, `unequip`, `unequipbyid` (Evol), `getequipid`, `getequipisequiped` | equipamento | ✅ (`player.equip`, `unequip`, `getEquipId`, `isEquipped`, `nude`) |
| `callshop`, `npcshopitem`, `sellitem`, `shop "nome"` (Evol), `OnBuyItem` | lojas | ⭐ |
| `requestcraft`, `initcraft`, `usecraft`... (Evol, 14 comandos) | crafting com o cliente | ⭐ depois |
| `successrefitem`, cartas, `getitemoption...` (Evol) | refino e opções | ➖ Ragnarok |

## Personagem

| Comando | O que faz | gdMana |
|---|---|---|
| `strcharinfo(0)` | nome do jogador | ✅ (`{player}`) |
| `getcharid(0)`, `readparam(p)`, `BaseLevel`, `Sex`, `Class` | dados do personagem | ✅ (`player.readParam`, `baseLevel`, `sex`); a classe é do jogo (skill) |
| `getmapxy(.@m$, .@x, .@y)` | posição | ⭐ |
| `isin("mapa", x1, y1, x2, y2)`, `isat(...)` (ML) | está nesta área? | ⭐ |
| `getmapname()` (Evol), `getmap()` (ML) | mapa atual | ⭐ |
| `heal hp, sp`, `percentheal` | vida e mana | ✅ (`player.heal`, `player.percentHeal`) |
| `itemheal`, `die()` (ML) | cura de item, morte | ✅ (`itemHeal` no `useScript`; `player.takeDamage`) |
| `getexp base, job` | experiência | ✅ (`player.getExp(base)`; o job é do jogo) |
| `sc_start SC_x, ms, v`, `sc_end`, `getstatus` | buffs e status | ✅ (`player.scStart`, `scEnd`, `effectValue`; o efeito em si 📝) |
| `skill`, `addtoskill`, `getskilllv` | habilidades | ✅ (`setSkill`, `getSkillLv`) |
| `setlook`, `setskin`, `setmount` (Evol) | aparência | ✅ (`player.setLook`); o resto ⭐ |
| `jobchange`, `resetstatus` | classe, atributos | ➖ / ✅ (`player.resetStatus`) |
| `ispcdead()` (Evol) | morto? | ✅ (`player.isDead()`) |
| `isloggedin(id)` | está on-line? | ⭐ |
| `slide x, y` (Evol) | move o jogador na hora, no mesmo mapa | ⭐ |
| `kick` (Evol) | desconecta | ➖ admin |
| `attachrid`, `detachrid`, `playerattached()` | troca o jogador "da vez" | ➖ o `player` é explícito no gdMana |

## Mapa e movimento

| Comando | O que faz | gdMana |
|---|---|---|
| `warp "mapa", x, y` | teleporta (outro mapa ou o mesmo) | ✅ (`player.warp`) |
| `areawarp`, `warpparty`, `warpchar` | teleporta grupos | ⭐ depois |
| `savepoint "mapa", x, y` | onde renasce | ✅ (`player.savePoint`) |
| `setcamnpc {"npc"}`, `setcam x, y`, `movecam x, y`, `restorecam` (Evol) | câmera | 📝 |
| `setmapmask`, `addmapmask`, `removemapmask`, `sendmapmask`, `getmapmask` (Evol) | camadas do mapa, para todos ou por jogador | ⭐ |
| `setcells`, `delcells`, `setfakecells`, `checknpccell` (Evol) | colisão dinâmica | 📝 (o `MapGrid.setWall` já existe) |
| `setcell`, `setwall`, `delwall`, `checkcell` | idem, do Hercules | ⭐ |
| `setmapflag`, `removemapflag`, `getmapflag` | regras do mapa (PvP, sem teleporte...) | ⭐ propriedades do `Map` |
| `changemusic "mapa", "arq"`, `changeplayermusic "arq"` (Evol) | música | ⭐ |
| `specialeffect`, `misceffect`, `soundeffect` | efeito e som | ⭐ |
| `getmapusers("mapa")` | quantos jogadores no mapa | ✅ (`map.players().size()`) |
| `getareausers(...)`, `getusers(1)` | numa área, no servidor | ⭐ |

## NPCs

| Comando | O que faz | gdMana |
|---|---|---|
| `enablenpc` / `disablenpc "npc"` | liga e desliga (some e para de responder) | ✅ (`map.enableNpc`/`map.disableNpc`, pelo `visible` do `ScriptNode`) |
| `hideonnpc` / `hideoffnpc "npc"` | esconde, para todos | ⭐ |
| `cloakonnpc` / `cloakoffnpc "npc" {,conta}` | esconde **para um jogador** | ⭐ |
| `movenpc "npc", x, y` | move na hora | ⭐ |
| `npcwalkto x, y` (Evol), `unitwalk`, `npcspeed` | anda até lá | ⭐ `map.findPath` |
| `setnpcdir {"npc",} dir`, `npcsit`, `npcstand` (Evol) | direção, sentar, levantar | ⭐ |
| `setnpcsex` (Evol), `setnpcdisplay` | troca sprite e gênero | ⭐ |
| `duplicatenpc`, `unloadnpc` | cria e remove NPC em tempo de execução | ⭐ instanciar `ScriptNode` |
| `strnpcinfo(n)` | nome, `#id`, mapa do NPC | ✅ (`name`, nome do nó) |
| `getnpcsubtype` (Evol) | tipo do NPC | ➖ |

## Tempo, timers e eventos

| Comando / label | O que faz | gdMana |
|---|---|---|
| `sleep2 ms` | espera com o jogador preso | ✅ (`await sleep(ms)`) |
| `sleep ms` | espera e solta o jogador | ➖ (decidido não ter) |
| `addtimer ms, "NPC::label"` / `deltimer`, `addtimercount` | timer **do jogador** que roda um label do NPC | 📝 |
| `initnpctimer`, `startnpctimer`, `stopnpctimer`, `setnpctimer`, `getnpctimer`, `attachnpctimer` + `OnTimer<ms>` | timer **do NPC** | ⭐ `createTimer` / `Timer` |
| `gettimetick(2)` | segundos Unix | ✅ (`now()`; durações `MINUTE`, `HOUR`, `DAY`, `WEEK`) |
| `gettime(...)`, `gettimestr(...)` | hora, dia, mês | ➖ `Time.get_datetime_dict_from_system()` |
| `OnInit` | servidor (ou NPC) carregou | ✅ (`_onInit`) |
| `OnClock0600`, `OnMinute30`, `OnHour12`, `OnDay1225` | relógio do mundo | ⭐ eventos de horário (dia e noite, festas) |
| `OnTouch` / `OnTouch_` / `OnTouchNPC` | entrou na área do NPC (o primeiro / cada um / um NPC) | ✅ (`_onTouch`, cada um) |
| `OnPCLoginEvent`, `OnPCLogoutEvent` | login e logout | ⭐ |
| `OnPCLoadMapEvent` (com o mapflag `loadevent`) | jogador entrou no mapa | ⭐ casa com o plano das cópias por mapa |
| `OnPCDieEvent`, `OnPCKillEvent`, `OnNPCKillEvent`, `OnPCBaseLvUpEvent` | morreu, matou jogador, matou monstro, subiu de nível | ⭐ |
| `bindatcmd "cmd", "NPC::label"` / `unbindatcmd` | cria um `@comando` | 📝 (stub) / ⭐ `debugCmd` |
| `OnWhisperGlobal` | sussurro para o NPC | ➖ |

## Monstros

| Comando | O que faz | gdMana |
|---|---|---|
| `monster "mapa", x, y, "nome", id, n {,"NPC::OnMorte"}` | invoca, com evento na morte | ✅ (`map.monster`) |
| `areamonster` | idem, numa área | ✅ (`map.areaMonster`) |
| `killmonster "mapa", "NPC::evento"`, `killmonsterall` | remove os invocados | ✅ (`map.killMonster`) |
| `mobcount("mapa", "NPC::evento")` | quantos ainda vivos | ✅ (`map.mobCount`) |
| `getunitdata` / `setunitdata`, `unitkill`, `unitwarp`, `unitattack`, `unittalk` | mexe em qualquer unidade | ⭐ |
| `aggravate` (Evol), `isunitwalking` (Evol) | provoca, anda? | ⭐ |
| `getmobdrops` | drops | ⭐ |

## Instâncias

| Comando | O que faz | gdMana |
|---|---|---|
| `instance_create("nome", dono)` | cria uma instância | ✅ (`map.createInstance`, dono jogador) |
| `instance_attachmap("mapa", id)` | copia um mapa para a instância (com NPCs) | ✅ (os `mapIds` do `createInstance`) |
| `instance_init`, `instance_destroy`, `instance_set_timeout` | ciclo de vida | ✅ (`createInstance`, `inst.destroy`, `inst.setTimeout`) |
| `instance_mapname`, `instance_id`, `instance_warpall` | nomes e consulta | ✅ (`inst.mapName`, `map.instanceId`, `inst.warpAll`) |
| `instance_npcname`, `has_instance` | idem | ⭐ |
| `isinstance`, `instanceowner` (Evol) | idem | `instanceowner`: ✅ (`inst.ownerName`) |

Na Godot, cada instância é uma cópia da cena do mapa, irmã do público (`docs/gdmana.md`, "Mapa, warp e toque", Instâncias).

## Utilidades

| Comando | O que faz | gdMana |
|---|---|---|
| `rand(a, b)`, `rand2` (ML) | aleatório | ✅ (`rand`, `randWeighted`, `chance`) |
| `any(a, b, ...)`, `any_of(arr)` (ML) | um aleatório | ✅ (`any(a, b, ...)`; para lista, `pick_random()`) |
| `min`, `max`, `pow`, `sqrt`, `distance`, `cap_value` | matemática | ➖ |
| `setarray`, `getarraysize`, `deletearray`, `cleanarray`, `copyarray`, `inarray` | arrays | ➖ `Array` |
| `htnew`, `htget`, `htput`... (Evol, 14 comandos) | hashtable | ➖ `Dictionary` |
| `getlabel`, `tolabel` (Evol) | label como valor | ➖ `Callable` |
| `debugmes`, `npcdebug` (ML), `logmes` | log | ✅ (`debugText`, `error`, `warning`) |
| `Exception(...)` (ML) | erro com o jogador vendo | ✅ (`error`, `questStateError`) |
| `query_sql`, `gf_*` (ML), `api_sql` (ML) | banco de dados | ➖ |
| `atcommand "@x"`, `clientcommand` (Evol) | roda comando de GM ou do cliente | ➖ |
| `cutin "img", pos` | imagem grande na tela | ⭐ retrato grande ou cutscene |
| `getskillname`, `readbattleparam` (Evol) | consulta | ➖ |
