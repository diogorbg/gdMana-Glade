# gdMana - Mana Glade

**Português** · [English](README.en.md)

Duas bibliotecas para **The Mana World (TMW)** na **Godot 4.7**, ainda experimentais, e um jogo de exemplo:

- **gdMana** (`addons/gdMana/`): o servidor e os scripts de NPC em GDScript, portados do eAthena/Hercules (TMW-BR, Evol Online, Moubootaur Legends), com diálogos, quests, itens, monstros, combate e tradução.
- **Mana Glade** (`addons/manaGlade/`, no começo): o cliente do jogador, com mapas, sprites e seres do TMW. Vai conectar nos servidores atuais do TMW e no servidor gdMana.
- **O jogo**, só dados, hoje com mapas e NPCs do TMW-BR: o `server-data/` (o mundo: NPCs, itens, monstros) e o `client-data/` (o que o jogador baixa: imagens, mapas e XML, como no TMW).

![A Praia do Porto rodando pelo editor da Godot: o jogador luta com um verme perto de alguns NPCs](docs/screen1.png)

*A Praia do Porto (mapa 007 do TMW-BR) rodando pelo editor da Godot.*

## Requisitos

- [Godot 4.7](https://godotengine.org/) (renderer Forward Plus). O projeto usa a 4.7.2; outra versão reimporta os assets.

## Como rodar

Abra o `project.godot` na Godot. Não há cena principal: abra a cena desejada e execute com **F6** (*Executar cena atual*). Comece pela `testePraiaPorto`, a da imagem, e fale com o Fred, o guia da praia, para aprender os controles e o combate.

| Cena | O que demonstra |
|---|---|
| `testes/testePraiaPorto.tscn` | Mapas 007 (Praia do Porto) e 007-4 (Vila dos Pescadores) do TMW-BR, com os NPCs e os monstros: o jogador anda, conversa, luta e passa pelos warps. |
| `testes/testePraiaPorto3d.tscn` | A mesma cena mostrada em 3D. |
| `testes/testeGodette.tscn` | O sistema de NPCs: um jogador simulado responde sozinho, e o caminho de cada conversa aparece no painel **Saída**. |
| `testes/testeRede.tscn` | A conversa, o estado e o inventário do jogador pela rede (ENet, só local): rode duas instâncias (*Depurar > Personalizar Instâncias de Execução*, argumentos `--servidor` e `--cliente`) ou escolha o papel pelos botões. |
| `testes/testeRedePraia.tscn` | O jogo da `testePraiaPorto` pela rede, com vários jogadores: um servidor e um cliente por pessoa, com os mesmos argumentos. |

As outras cenas de teste estão em [docs/cenas-de-teste.md](docs/cenas-de-teste.md).

## Estrutura

As pastas de dados são separadas pelo destino: o `server-data/` vai só para o servidor e o `client-data/` só para o cliente. O gdMana repete a divisão dentro dele, com um `shared/` para o que vai para os dois.

```
addons/gdMana/         módulo gdMana, independente do jogo (shared/, server/, client/)
addons/manaGlade/      biblioteca Mana Glade, independente do jogo, com um cliente pronto (tmwClient.tscn)
addons/tsvEditor/      plugin de editor: edita .tsv como tabela
addons/gdManaTools/    plugin de editor: importa a tabela de itens e gera os POT
server-data/db/        as tabelas do jogo (itens, skills, magias, monstros, lojas, níveis) e o autoload db
server-data/npcs/      NPCs portados do Evol Online (.gd + .txt original)
server-data/npcsTmwBr/ NPCs do TMW-BR, uma cena Map por pasta
server-data/maps/      as paredes de cada mapa (geradas)
server-data/locale/    tradução das falas dos NPCs
server-data/pages/     livros, regras e guias em Markdown, um arquivo por idioma
client-data/           os dados do cliente, sem código: gráficos, mapas e XML, como no TMW
locale/                tradução da interface e dos itens
testes/                cenas de teste
docs/                  a documentação, por assunto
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
	await menuLoop([
		op(l("Who are you?"), [l("{Npc}: Just an example.")]),
		op(l("I'm hungry."), _comida),
		op(l("Bye."), [l("{Npc}: See you!")]).exit(),
	])

func _comida():
	dialog(l("{Npc}: Here, take this."))
	await next() # o item chega depois que o jogador leu
	addItem(Item.maca)
```

Para quem vem do eAthena ou do Hercules:

- `dialog()` é o `mes`, e não pausa: a caixa divide as falas em páginas sozinha. `await next()` só antes de um efeito que deve esperar a leitura.
- `next()`, `close()`, `select()`, `menu()`, `menuLoop()` e `sleep()` pausam e exigem `await`.
- `select()` e `menu()` devolvem o índice a partir de **0**.
- `goto L_Menu` vira `menuLoop()` (ou um laço), e o rótulo com vários `goto`, o `flow()`. Uma função que chama a si mesma para voltar ao menu é recursão, e não salto.
- `l()` traduz para o idioma de cada jogador: o texto vai em inglês, literal.

## Documentação

| Assunto | Doc |
|---|---|
| Todos os comandos, com o equivalente no eAthena | [docs/comandos.md](docs/comandos.md) |
| Como o gdMana funciona (NPCs, diálogo, páginas, personagem, itens, magias, tradução) | [docs/gdmana.md](docs/gdmana.md) |
| Monstros e combate | [docs/combate.md](docs/combate.md) |
| O cliente Mana Glade | [docs/cliente-tmwBr.md](docs/cliente-tmwBr.md) |
| As tabelas (`items.tsv`, `mobs.tsv`...) | [docs/dados.md](docs/dados.md) |
| O que falta fazer | [docs/planejamento.md](docs/planejamento.md) |

## Créditos

O projeto usa código, scripts e arte do **The Mana World**, do **The Mana World Brasil (TMW-BR)**, do **eAthena**, do **tmwAthena**, do **ManaVerse**, do **Evol Online** e do **Kenney**. Os autores, as origens e as licenças de cada parte estão em [CREDITS.md](CREDITS.md).

## Licença

Copyright (C) 2025-2026 Diogo RBG e os autores citados em [CREDITS.md](CREDITS.md).

Este programa é software livre: você pode redistribuí-lo e modificá-lo sob os termos da **GNU General Public License**, versão 3 ou (a seu critério) qualquer versão posterior (`GPL-3.0-or-later`). Ele é distribuído sem nenhuma garantia. O texto completo está em [LICENSE](LICENSE).

**Exceção:** os dados que vêm do TMW-BR (o `client-data/` e, no `server-data/`, o `npcsTmwBr/`, os mapas e as tabelas) continuam sob a licença original, a GNU GPL versão 2 ([client-data/COPYING](client-data/COPYING)).
