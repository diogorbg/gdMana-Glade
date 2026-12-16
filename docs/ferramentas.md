# Plugins de editor (`tsvEditor` e `gdManaTools`)

## `addons/tsvEditor/`

### Aba TSV e importador

- Aba **TSV** na tela principal, que edita `.tsv` como tabela (`tsvData.gd` lê e grava, sem depender do editor). Ao salvar, reimporta o arquivo.
- Também é o importador **"Tabela TSV"** (`tableImporter.gd`, `tsveditor.table`): um `.tsv` qualquer vira um `TsvTable` (`tsvTable.gd`: `header`, `rows`, `comments`, `columnIndex()`, `value(linha, coluna)`, `toRows()`), que o jogo lê com `load()` ou `TsvTable.rowsOf(caminho)` (as linhas como `{coluna: texto}`, o formato que o gdMana lê) (o `.tsv` em si não vai na exportação). É o padrão dos `.tsv` novos (prioridade 2, acima da do importador de itens), e o `items.tsv` continua com o de itens porque o `.import` dele diz qual usar.
- **Enum gerado:** com a opção `enum_script` (um `.gd`; vazio = não gera) e o `enum_name`, ele grava um script com `enum <enum_name> { <key> = <id>, ... }`, na ordem do arquivo, pelas colunas `enum_key` (padrão `key`) e `enum_value` (padrão `id`). Nome que não serve de identificador, número que não é inteiro ou repetido faz a importação falhar, com `arquivo:linha` no Output. O script só é gravado se mudou (`writeEnum`, que o importador de itens também usa) e o editor o relê na hora. As opções ficam no `.import` (ex.: `server-data/db/skills.tsv.import`); a mudança nelas já reimporta.
- Só um `.tsv` importado abre com o duplo clique no FileSystem: com "Manter arquivo" (`keep`), a Godot recusa antes de perguntar aos plugins.

### Comentários e descrição das colunas

- Comentários são as linhas com `#` (ex.: uma linha de dados desativada) e ficam no topo, antes do cabeçalho (`TsvData.comments`). Achados no meio ou no fim, vão para o fim dos comentários do topo e são gravados lá (`movedComments`, avisado na barra de status). Fora isso, voltam iguais ao salvar.
- `# @coluna: texto` descreve a coluna (`columnDoc()`, várias linhas se juntam), e a aba mostra isso como dica no título dela. Os outros comentários aparecem como dica no nome do arquivo (com `(?)`).
- Se uma planilha regravou o arquivo, as aspas em volta da linha do comentário e os tabs do fim são tirados.
- A linha da tabela no arquivo lido é `lineOf(i)`, e não `i + 2`.

### Chaves únicas

- `# !unique: coluna, coluna` declara o que não pode se repetir (`uniqueKeys()`); com várias colunas, é a combinação delas (o `shops.tsv`: `shop, item, condition`). Uma linha por chave: o `items.tsv` tem `!unique: id` e `!unique: key`. Sem a declaração, nada é conferido.
- A aba pinta de vermelho, nas linhas repetidas, só as células das colunas da chave (`duplicates()`), com a dica e a lista na barra de status. A linha vazia em todas as colunas da chave não conta. Coluna citada que não existe aparece na barra de status (`uniqueProblems()`).

### Tipos das colunas

- A descrição também dá o tipo: `# @speed(int): texto` (`columnType()`/`columnTypeInfo()`, que devolve um `TsvData.ColumnType`; tipos em `TsvData.TYPES`: `int`, `float`, `bool` com os valores do importador de itens, `string`, `enum`, `key` e `flags`; vazio sempre vale).
- O `enum` e o `flags` levam as opções separadas por vírgula, com o valor gravado antes do `=` e o rótulo depois: `# @race(enum 0=sem forma, 1=morto-vivo): texto`, `# @mode(flags 1=anda, 2=pega itens): texto` (no flags, os valores são bits e a célula guarda a soma). Os rótulos não podem ter vírgula nem `):`.
- **Fonte das opções:** no lugar da lista, o `enum`, o `key` e o `flags` podem dar uma fonte (`resolveSource()`). O `enum` grava o número, e o `key` grava o nome. Fonte não achada aparece na barra de status, e a coluna fica sem conferência.
  - Uma tabela (termina em `.tsv`, relativa ao arquivo ou `res://`), pelas colunas `id`, `key` e `name`: `# @mob(enum mobs.tsv)` grava o `id` e `# @ovo(key items.tsv)` grava o `key`; o rótulo é o `name` (sem ele, o `key`). A tabela lida fica guardada até a data do arquivo mudar.
  - Um enum de script (`Classe.Enum`, pelo `class_name`; vale o `const` que guarda um enum, como o `Enums.Item`): `# @quest(key Enums.Quest)` grava o nome, `# @x(enum Enums.Effect)` e `# @mode(flags MobRes.Mode)` gravam o número. O rótulo é o nome no enum.
- Na aba, o enum e o key viram uma lista suspensa só com os rótulos (`CELL_MODE_RANGE`, com a opção `(vazio)` no fim). Com mais de `PICKER_MIN` (20) opções, a célula mostra o rótulo e abre uma lista com busca (`openPicker`), que procura pelo rótulo, pelo valor e pelo id ou key da tabela; as setas andam, Enter escolhe. O filtro da aba também acha a linha pelo rótulo. Se a fonte mudar, a aba se refaz ao voltar para ela (`refreshTypes`). O flags, uma célula com seta que abre um painel de caixas de marcar com o número embaixo (`CELL_MODE_CUSTOM`). A célula continua com o número, e a dica mostra as flags em texto.
- Célula fora do tipo fica como texto, laranja, com a contagem na barra de status. Com o mouse em cima de uma célula fora do tipo ou repetida, o problema dela aparece no começo da barra de status (`updateCellMessage`).
- Só têm dica as células com problema (o erro ou o repetido), as de flags e as listas cujo rótulo não é o valor (a dica mostra o valor). O `auto_tooltip` do `Tree` está desligado, senão a célula sem dica mostraria o próprio texto (no enum, a lista de opções inteira).
- As colunas `int`, `float` e `flags` ordenam como número.

### Seleção e colunas escondidas

- No modo de seleção múltipla, o `Tree` só pinta a célula clicada: o fundo da linha selecionada (cor de destaque do editor) e o da linha sob o mouse (discreto) são pintados pelo `paintItem` do painel.
- O botão direito num título abre a lista das colunas (caixas de marcar, com a descrição na dica, e "Mostrar todas"), e a última visível não sai. As escondidas ficam por arquivo nos metadados do projeto (`tsv_editor/hidden:<caminho>`).
- O `Tree` não esconde coluna, então ele só tem as visíveis: no painel, `c`/`col` é a coluna do arquivo e `k` a do `Tree` (`shown[k]` e `treeCol(c)`).

## `addons/gdManaTools/`

Plugin de editor do gdMana (`gdManaTools.gd`; antes `itemImporter`). Não depende do jogo; usa o `tsvData.gd` do `tsvEditor` (a pasta precisa existir, o plugin não precisa estar ativo).

- Em **Projeto > Ferramentas**, "Gerar POT do servidor" chama o `ScriptLang.exportPotFromSettings()` (aviso no Output, toast no editor) e dá o tipo das configurações `gdmana/translation/*` (os valores ficam no `project.godot`, sem `set_initial_value`, senão o valor igual ao inicial não é gravado e o comando de terminal não o veria).
- Importador de `.tsv` → `ItemTableRes` (o nome do importador continua `gdmana.item_table`). As colunas são as propriedades exportadas do `ItemRes`, pelo nome (`itemTsv.gd`). Valida a tabela (erros com `arquivo:linha`) e gera o enum das keys (opção `enum_script`, padrão `res://server-data/db/itemIds.gd`), gravado pelo `writeEnum` do `tableImporter.gd`.
- **importItemDb** (`importItemDb.gd`, fora do plugin; a conversão fica no `itemDb.gd`): traz itens de um item_db para uma tabela de itens. `godot --headless --path . --script res://addons/gdManaTools/importItemDb.gd -- server-data/db/items.tsv <item_db.txt>...` (caminho relativo é do projeto). Lê o formato do eAthena do TMW-BR (com o `Label`) e o do tmwa (`tmw-serverdata/world/map/db/item_db_*.txt`, com o `Mode`), pela terceira coluna, linha a linha. O libconfig do Hercules (`item_db.conf` do ML) ainda não.
  - **Só acrescenta** os ids que faltam, na ordem dos ids, sem mexer nas linhas que já estão lá (o que foi editado à mão fica). Tabela que não existe é criada com as colunas do `ItemRes`.
  - O `type`, o `loc` e o `Mode` (→ `locks`) passam pelos de/para do `itemDb.gd` (`TYPES`, `LOCS`, `MODES`). O que não tem par (carta, equipamento de pet, bit desconhecido) vira aviso.
  - `key`: o `Name` em camelCase, sem acento; se já existe, ganha `_<id>`. `name`: o `Label`; sem ele, o do cliente (`--client=<items.xml>`, seguindo os `<include>`), ou o `Name` com espaços.
  - `useScript`: `itemheal`/`heal` → `itemHeal`, `getitem` → `addItem` (o item precisa estar na tabela). Com qualquer outro comando (ou o `Mode` 16, que não gasta o item), fica vazio e entra na lista "Precisam de um script ITEM_*", com o original. O `equipScript` não se converte (só a contagem; `--verbose` lista).
  - Antes de gravar, confere a tabela com o `itemTsv.gd` (como a importação do editor): com erro, nada é gravado. Depois, o `--import` (ou o editor) gera o enum.
  - Opções: `--ids=501-599,3000` (só estes), `--lock-equip` (arma, armadura e companheiro com `Lock.DROP`, a regra do TMW-BR), `--check-client=<items.xml>` (lista os novos que faltam no cliente do jogo: o item, o ícone e o sprite são outra etapa), `--dry-run` e `--verbose` (lista também os ids que já estavam).
- **installSqlite** (`installSqlite.gd`, fora do plugin): baixa o `godot-sqlite` da release do GitHub para `addons/godot-sqlite/`, que fica fora do git (49 MB por versão, que o histórico guardaria para sempre). Confere o SHA-256 do zip, extrai só o Windows e o Linux x86_64 (debug e release) e roda o `--import`, que registra a extensão no `.godot/extension_list.cfg`. Uma vez por clone: `godot --headless --path . --script res://addons/gdManaTools/installSqlite.gd` (`-- <arquivo.zip>` usa um zip já baixado; `-- --force` instala de novo). No Windows, rode com o editor fechado, porque ele segura o `.dll`. Para atualizar, troque `VERSION` e `SHA256` no script (o `digest` da release na API do GitHub). Quem usa: o `SqlitePlayerStore` (`docs/gdmana.md`, "Salvar e carregar").
- Registra o `EditorTranslationParserPlugin` (`itemParser.gd`) que extrai `name`/`desc` da tabela de itens para o POT, e o `name` de uma Tabela TSV com `id`, `key` e `name` (o `skills.tsv`), se ela está em `translations_pot_files`, e avisa se algum `.tsv` importado por ele ficou fora de `translations_pot_files`.
