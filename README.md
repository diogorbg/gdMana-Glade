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

```
addons/gdMana/        módulo gdMana, independente do jogo: ScriptRes, ScriptNode, Map, PlayerServer, Registry, Option, DialogChannel (Console, Simulated), ItemRes, ItemTableRes
addons/tsvEditor/     plugin de editor (aba TSV: edita arquivos .tsv como tabela)
addons/itemImporter/  plugin de editor (importa o items.tsv como ItemTableRes e gera o enum Item)
addons/trGenerator/   plugin de editor (extrai as chaves de tradução dos itens para o POT)
npcs/         o jogo: Enums, ItemTable, ItemDb (autoload db), NpcBase e NPCs portados (.gd + .txt original)
db/           items.tsv, a tabela de itens; os NPCs ficam embutidos nos nós ScriptNode das cenas
locale/       traduções (pt_BR.po, pot.pot)
perspectiva/  teste_3d/  teste_depth/  sprites/  testes/   experimentos visuais e shaders
iso_map/      textura pixel art gerada por scripts sobre um render 3D
```

## Exemplo de NPC

```gdscript
class_name NPC_Exemplo extends NpcBase

func _onTalk():
	setDialogVar('Npc', name)
	dialog(
		tr("{Npc}: Hello, {player}!"),
		tr("{Npc}: Do you need anything?"),
	)
	var resp = await response(
		op(tr('Yes.'), [tr("{Npc}: Let's see...")]),
		tr('No.'),
	)
	await close()
```

`dialog()` não pausa; `next()`, `close()`, `select()` e `response()` pausam e exigem `await`. Veja `npcs/npcGodette.gd` para um exemplo completo e o [PLANEJAMENTO.md](PLANEJAMENTO.md) para o funcionamento e as próximas fases.

## Tradução

Os textos são escritos em inglês dentro de `tr()` e traduzidos em `locale/pt_BR.po`. Os nomes e descrições de itens ficam na tabela `db/items.tsv`: com o plugin trGenerator ativo e a tabela listada em *Localização > Modelo POT*, eles entram direto no POT.

## Créditos

Os diálogos e a lógica dos NPCs são baseados nos scripts do **Evol Online** e do **Moubootaur Legends**, cujos autores originais estão listados no cabeçalho de cada arquivo em `npcs/`.
