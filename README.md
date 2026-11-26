# tmw-godot

Protótipo de **The Mana World (TMW)** feito na **Godot 4.7**.

O projeto é experimental e explora duas frentes:

- **Sistema de NPCs em GDScript** — porte dos scripts de NPC do Evol Online / Moubootaur Legends (formato eAthena) para GDScript, com diálogos, opções de resposta, estados de quest, itens e tradução.
- **Visual 2.5D** — sprites em pixel art (billboard) sobre cenários 3D em câmera perspectiva, shaders de máscara/profundidade e movimentação por NavMesh.

## Requisitos

- [Godot 4.7](https://godotengine.org/) (renderer Forward Plus). O projeto usa a 4.7.2; outra versão reimporta os assets.

## Como rodar

1. Abra o `project.godot` na Godot.
2. Não há cena principal definida: abra a cena desejada e execute com **F6** (*Executar cena atual*).

| Cena | O que demonstra |
|---|---|
| `testes/testeGodette.tscn` | Sistema de NPCs. Roda cenários de simulação (ex.: "Narrator, quest 1", "Croconut com faca"): um jogador simulado responde sozinho e o caminho de cada conversa aparece no painel **Saída**, com um resumo no fim. |
| `teste_3d/ilhaPirata_3D.tscn` | Mapa 3D da ilha pirata com shader de máscara de textura e player andando sobre NavMesh (WASD / setas / controle). |
| `perspectiva/perspectiva.tscn` | Sprites billboard em câmera perspectiva com escala de pixel exata (3x). |
| `teste_depth/teste_depth.tscn`, `testes/shader_depth.tscn` | Testes de profundidade com shaders. |

## Estrutura

As pastas são separadas pelo destino: `shared/` vai para o cliente e o servidor, `server/` só para o servidor e `client/` só para o cliente. O gdMana repete a divisão dentro dele.

```
addons/gdMana/        módulo gdMana, independente do jogo
  shared/             DialogChannel, Registry, ItemRes, ItemTableRes
  server/             ScriptRes, ScriptNode, Option, Map, PlayerServer, Server, ConsoleChannel, SimulatedChannel
  client/             DialogBox, UiChannel
addons/tsvEditor/     plugin de editor (aba TSV: edita arquivos .tsv como tabela)
addons/itemImporter/  plugin de editor (importa o items.tsv como ItemTableRes, gera o enum Item e extrai as chaves de tradução dos itens para o POT)
shared/db/            items.tsv (a tabela de itens), itemIds.gd (enum Item, gerado) e ItemTable
server/npcs/          o jogo no servidor: Enums, ItemDb (autoload db), NpcBase e NPCs portados (.gd + .txt original); os NPCs ficam embutidos nos nós ScriptNode das cenas
server/server.tscn    autoload server
locale/               traduções (pt_BR.po, pot.pot)
testes/               cenas de teste (NPCs, caixa de diálogo) e shaders experimentais
perspectiva/  teste_3d/  teste_depth/  sprites/   experimentos visuais (vão para client/)
iso_map/              textura pixel art gerada por scripts sobre um render 3D
```

## Exemplo de NPC

```gdscript
class_name NPC_Exemplo extends NpcBase

func _onTalk():
	setTextVars({'Npc': name})
	dialog(
		tr("{Npc}: Hello, {player}!"),
		tr("{Npc}: Do you need anything?"),
	)
	var resp := await menu(
		op(tr('Yes.'), [tr("{Npc}: Let's see...")]),
		tr('No.'),
	)
	await close()
```

`dialog()` não pausa; `next()`, `close()`, `select()`, `menu()` e `sleep()` pausam e exigem `await`. Veja `server/npcs/npcGodette.gd` para um exemplo completo e o [PLANEJAMENTO.md](PLANEJAMENTO.md) para o funcionamento e as próximas fases.

### Cuidado: `goto` não é chamada de função

No eAthena, voltar ao menu é um salto: `goto L_Menu;` ou `menu ..., L_Menu;`. Se você portar isso direto, com a função chamando a si mesma (ou duas funções chamando uma à outra), vira **recursão**:

- cada volta ao menu abre um nível novo, e ele fica vivo até a conversa acabar;
- o `goto` não volta, mas a função volta: quando o nível de dentro termina, **o código depois da chamada roda em cada nível**;
- a pilha da Godot tem limite (`debug/settings/gdscript/max_call_stack`, 1024). Na 4.7.2, passar dele com `await` não dá *stack overflow*, mas dá `Stack underflow! (Engine Bug)` na volta.

Use **laço para repetir** e **chamada de função para submenus**. O `return` da função funciona como o "Voltar": a pilha de chamadas guarda o caminho dos menus, sem rótulos.

```gdscript
# errado: cada "Voltar" abre mais um nível
func loja():
	match await select(tr('Buy'), tr('Sell'), tr('Back')):
		0: await comprar(); await loja()   # goto L_Loja
		1: await vender(); await loja()
		2: await principal()                # goto L_Main
```
```gdscript
# certo: o laço repete e o return volta para quem chamou
func _onTalk():
	while true:
		match await select(tr('Shop'), tr('Quests'), tr('Bye.')):
			0: await loja()    # submenu: ao terminar, este menu aparece de novo
			1: await quests()
			2: break           # sai do laço (ou return, para encerrar a conversa)

func loja():
	while true:
		match await select(tr('Buy'), tr('Sell'), tr('Back')):
			0: await comprar()
			1: await vender()
			2: return          # "Voltar" = sair da função
```

Assim, a profundidade é o número de submenus que existem no script, e não o número de cliques do jogador. Recursão de verdade só vale quando é limitada pelos dados (ex.: uma árvore de tópicos), nunca por um "voltar".

## Comandos: gdMana × eAthena

| gdMana | O que faz | eAthena |
|---|---|---|
| `_onInit()` / `_onTalk()` / `_onUse()` | Mapa pronto / jogador clicou no NPC / jogador usou o item. | `OnInit:` / corpo do NPC / `OnUse` do item |
| `dialog("Nome: texto", ...)` | Falas. **Não pausa.** O que vem antes de `": "` é o falante. | `mes`, `mesn`, `mesq` |
| `narrator("texto", ...)` | Narração sem falante (legenda). **Não pausa.** | `narrator(S_LAST_NEXT, ...)` |
| `setTextVars({'Npc': name})`, `{player}` | Variáveis `{chave}` nos textos (o valor é escapado). | `sprintf`, `strcharinfo(0)` |
| `tr("texto em inglês")` | Texto traduzível (`locale/pt_BR.po`). | `l("...")` |
| `await next()` | Pausa até o jogador ler. Só antes de um efeito (item, quest, timer...), não para separar falas. | `next;` |
| `await close()` | Esconde a caixa e espera; o script continua. O fim da função encerra a conversa. | `close2;` (`close;` = fim da função) |
| `await select('A', 'B')` | Opções só de texto; devolve o índice **a partir de 0**, contando as escondidas. `''` ou `opif(false, ...)` esconde. | `select(...)` |
| `await menu(op('A', falas), op('B', funcao), ...)` | Como o `select`, mas roda as falas ou a função da opção escolhida. Também devolve o índice. | `menu "A", L_A, ...` |
| `opif(cond, 'texto', ...)` | Opção que só aparece se a condição for verdadeira. | `rif(cond, ...)` |
| `getQuest(Quest.x)` / `setQuest(Quest.x, v)` | Estado de quest do jogador. | `getq` / `setq` |
| `compareAndSetQuest(Quest.x, esperado, v)` | Só muda a quest se ela vale `esperado`; devolve se mudou (evita pular etapa). | `compareandsetq` (ML) |
| `getQuestTime(Quest.x)` / `setQuestTime(Quest.x, t)` | Hora guardada na quest (segundos Unix, à parte do valor; padrão: agora). | `getqtime` / `setqtime` (Evol) |
| `now()` | Agora, em segundos Unix. | `gettimetick(2)` |
| `countItem(Item.x)` | Quantidade do item no inventário. | `countitem` |
| `addItem(Item.x, n)` / `delItem(Item.x, n)` | Dá / tira itens (`delItem` sem itens suficientes não tira nada e devolve `false`). | `getitem` / `delitem` |
| `getItemName(Item.x)` | Nome traduzido do item. | `getitemname` |
| `player.useItem(Item.x)` | Roda o `_onUse()` do `ScriptNode` em `ItemRes.useScript`. | `doevent "X::OnUse"` no `item_db` |
| `await sleep(1000)` | Espera um tempo (em milissegundos), com o jogador ainda na conversa. Não espera a leitura. | `sleep2(1000)` |
| `await askYesNo()` | Opções "Yes."/"No." prontas; devolve `true` no sim. | `askyesno` (ML) |
| `rand(n)` / `rand(a, b)` | Número sorteado de 0 a n - 1 / de a a b (inclusive). | `rand` |
| `any(a, b, ...)` | Um dos valores, sorteado. | `any` (ML) |
| `g(fem, masc)` | Texto pelo sexo do jogador (`player.sex`); o feminino vem primeiro. | `g` (ML) |
| `player.heal(hp, sp)` / `player.percentHeal(hp%, sp%)` | Soma (ou tira, se negativo) vida e mana, sem passar do máximo nem de 0. | `heal` / `percentheal` |
| `player.isDead()` | Sem vida. | `ispcdead` (Evol) |
| `player.temp['x']` | Variáveis temporárias do personagem: valem para todos os NPCs até o logout e não são salvas. | `@x` |
| `map.disableNpc(id)` / `map.enableNpc(id)` | Desliga / liga o NPC (o `visible` do `ScriptNode`). Desligado, não começa conversa; ligar pela primeira vez roda o `_onInit()`. | `disablenpc` / `enablenpc` |
| `map.players()` | Jogadores no mapa (`players().size()` conta). | `getmapusers` |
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
| `opOnce(texto, falas)` / `await menuArray(opcoes, limite)` | Menu rotativo: a opção `opOnce` some depois de escolhida, e o `menuArray` mostra só as `limite` primeiras não lidas (as `op` comuns aparecem sempre). Ex.: `server/npcs/npcTopicos.gd`. |
| `map.isNpcEnabled(id)` | Confere se o NPC está ligado. |
| `hasItem(Item.x, n)` | Atalho para `countItem(x) >= n`. |
| `delItemAll(Item.x)` | Tira todos (atalho para `delItem(x, countItem(x))`); devolve quantos tirou. |
| `changeItems(take, give)` | Troca atômica: tira `take` e dá `give`, ou nada. Ex.: `changeItems({Item.croconut: 1}, {Item.halfCroconut: 2})`. |
| `checkItems(take, give)` | Os mesmos argumentos do `changeItems`, só confere se a troca é possível. |
| `questStateError(Quest.x)` | Estado de quest inesperado: avisa o jogador e registra o erro com a linha do NPC. |
| `warning(msg)` | Aviso com arquivo e linha do script do NPC. |
| `hasUnread()` | Há fala nova desde a última pausa? Ex.: `if hasUnread(): await close()`. |
| `setTextVarsBBCode({chave: valor})` | Variáveis cujo valor tem BBCode de propósito (não é escapado). |
| `[page]` no texto | Corta a fala em páginas do mesmo falante (também na tradução). |
| `player.simulate(npcId, escolhas)` / `simulateItem(Item.x, escolhas)` | Jogador simulado: responde sozinho e devolve `ok`, `error` e o `transcript` da conversa. |
| `player.cancelTalk()` | Encerra a conversa sem rodar o resto do script. |
| `listQuests()`, `listItems()`, `map.listNpcs()`, `db.listItems()` | Listagens para depuração. |

## Tradução

Os textos são escritos em inglês dentro de `tr()` e traduzidos em `locale/pt_BR.po`. Os nomes e descrições de itens ficam na tabela `shared/db/items.tsv`: com o plugin itemImporter ativo e a tabela listada em *Localização > Modelo POT*, eles entram direto no POT.

## Créditos

Os diálogos e a lógica dos NPCs são baseados nos scripts do **Evol Online** e do **Moubootaur Legends**, cujos autores originais estão listados no cabeçalho de cada arquivo em `server/npcs/`.
