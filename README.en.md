# gdMana - Mana Glade

[Português](README.md) · **English**

Two libraries for **The Mana World (TMW)** on **Godot 4.7**, still experimental, and a sample game:

- **gdMana** (`addons/gdMana/`): the server and the NPC scripts in GDScript, ported from eAthena/Hercules (TMW-BR, Evol Online, Moubootaur Legends), with dialogs, quests, items, monsters, combat and translation.
- **Mana Glade** (`addons/manaGlade/`, at an early stage): the player's client, with TMW maps, sprites and beings. It will connect to the current TMW servers and to the gdMana server.
- **The game**, data only, currently with maps and NPCs from TMW-BR, the Brazilian TMW server: `server-data/` (the world: NPCs, items, monsters) and `client-data/` (what the player downloads: images, maps and XML, as in TMW).

![The Port Beach map running from the Godot editor: the player fights a maggot near some NPCs](docs/screen1.png)

*The Port Beach (map 007 from TMW-BR) running from the Godot editor.*

## Language

The project is developed in Brazilian Portuguese. Here is what you will find in each language:

| Part | Language |
|---|---|
| gdMana API (classes, functions, signals) | English |
| Client interface | English and Portuguese |
| In-game guide, rules and books (`server-data/pages/`) | English and Portuguese |
| NPCs from Evol Online, and Fred, the guide on the beach | English and Portuguese |
| The other NPCs, and the names of monsters and TMW-BR items | Portuguese |
| Code comments and the documents in `docs/` | Portuguese |

The client follows your system language.

## Requirements

- [Godot 4.7](https://godotengine.org/) (Forward Plus renderer). The project uses 4.7.2; another version reimports the assets.

## Running

1. Open `project.godot` in Godot.
2. There is no main scene: open the scene you want and run it with **F6** (*Run Current Scene*).

Start with `testes/testePraiaPorto.tscn`, the one in the picture. Talk to Fred, the guide, to learn the controls and how combat works.

| Scene | What it shows |
|---|---|
| `testes/testePraiaPorto.tscn` | Maps 007 (Port Beach) and 007-4 (Fishermen's Village) from TMW-BR, with their NPCs and monsters: the player walks, talks, fights and takes the warps between the two. |
| `testes/testePraiaPorto3d.tscn` | The same scene shown in 3D. |
| `testes/testeGodette.tscn` | The NPC system. It runs simulated conversations: a simulated player answers on its own, and the path of each conversation appears in the **Output** panel, with a summary at the end. |
| `testes/testeRede.tscn` | Conversations, player state and inventory over the network (ENet, local only): a server with the NPCs, and clients that only show the interface. Run two instances (*Debug > Customize Run Instances*, arguments `--servidor` for the server and `--cliente` for the client) or pick the role with the buttons. |
| `testes/testeRedePraia.tscn` | The `testePraiaPorto` game over the network, with several players: one server and one client per person, with the same arguments. |
| `testes/testeCliente.tscn` | Plays `testePraiaPorto` on its own, following a script of clicks and keys, and checks the result. |
| `testes/testeSemServidor.tscn` | The client with a fake session, without the gdMana server. |

## Structure

The data folders are split by destination: `server-data/` goes only to the server and `client-data/` only to the client. gdMana repeats the split inside, with a `shared/` folder for what goes to both.

```
addons/gdMana/         the gdMana module, independent of the game (shared/, server/, client/)
addons/manaGlade/      the Mana Glade library, independent of the game, with a ready-made client (tmwClient.tscn)
addons/tsvEditor/      editor plugin: edits .tsv files as tables (its importer can generate an enum, like Skill)
addons/gdManaTools/    editor plugin: imports the item table and generates the translation templates
server-data/db/        the game tables and their loader (autoload db, quests): items (items.tsv, in the format of the TMW-BR item_db), skills, spells, monsters (mobs.tsv), NPC shops (shops.tsv) and level tables
server-data/npcs/      NPCs ported from Evol Online
server-data/npcsTmwBr/ NPCs from TMW-BR, one map scene per folder
server-data/maps/      the walls of each map (generated)
server-data/locale/    translation of the NPC lines
server-data/pages/     books, rules and guides in Markdown, one file per language
client-data/           the client data, without code: graphics, maps and XML, laid out as in TMW
locale/                translation of the interface and items
testes/                test scenes
docs/                  documentation (in Portuguese)
```

## Writing an NPC

```gdscript
class_name NPC_Example extends NpcBase

func _onTalk():
	setTextVars({'Npc': name})
	dialog(
		l("{Npc}: Hello, {player}!"),
		l("{Npc}: Do you need anything?"),
	)
	await menuLoop([
		op(l("Who are you?"), [l("{Npc}: Just an example.")]),
		op(l("I'm hungry."), _food),
		op(l("Bye."), [l("{Npc}: See you!")]).exit(),
	])

func _food():
	dialog(l("{Npc}: Here, take this."))
	await next() # the item arrives after the player has read the line
	addItem(Item.maca)
```

If you come from eAthena or Hercules:

- `dialog()` is `mes`, and it does not pause. The dialog box splits the lines into pages by itself, so you only need `await next()` before an effect that must wait for the player to read.
- `next()`, `close()`, `select()`, `menu()`, `menuLoop()` and `sleep()` pause, and need `await`.
- `select()` and `menu()` return the index starting from **0**, not 1.
- `goto L_Menu` becomes `menuLoop()`, or a `while` loop. Do not make a function call itself to go back to a menu: that is recursion, not a jump.
- `l()` translates the text into the language of each player. Write the text in English, as a literal string.

The full list of commands, side by side with their eAthena equivalents, is in [docs/comandos.md](docs/comandos.md) (in Portuguese). For a complete NPC, see [narrator.gd](server-data/npcs/narrator.gd), ported from Evol Online, with the [original script](server-data/npcs/narrator.txt) next to it.

## Credits

The project uses code, scripts and art from **The Mana World**, **The Mana World Brasil (TMW-BR)**, **eAthena**, **tmwAthena**, **ManaVerse**, **Evol Online** and **Kenney**. The authors, origins and licenses of each part are in [CREDITS.md](CREDITS.md) (in Portuguese).

## License

Copyright (C) 2025-2026 Diogo RBG and the authors listed in [CREDITS.md](CREDITS.md).

This program is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License**, either version 3 or (at your option) any later version (`GPL-3.0-or-later`). It is distributed without any warranty. The full text is in [LICENSE](LICENSE).

**Exception:** the data that comes from TMW-BR (`client-data/` and, in `server-data/`, the `npcsTmwBr/` folder, the maps and the tables) remains under its original license, the GNU GPL version 2 ([client-data/COPYING](client-data/COPYING)).
