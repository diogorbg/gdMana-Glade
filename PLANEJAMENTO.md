# Planejamento

O que falta fazer, em uma linha por tarefa. O feito fica em `docs/` e no git; os detalhes de cada tarefa ficam no histórico deste arquivo (versão longa no commit `662624a`).

## Ordem sugerida

1. **Fase 4** (salvar e carregar).
2. **Combate** e **Fase 3**, conforme o incômodo aparecer ao portar NPCs.
3. **Fases 6, 7 e 8**, quando o sistema sair do console.
4. **Fase 10**, depois da separação cliente/servidor da Fase 8.
5. **Fase 9**, só se o profiler mostrar gargalo.

## Separação em bibliotecas e dados

Cinco partes: **gdMana** e **Mana GlaDe** (bibliotecas em `addons/`), **server data** (o mundo, onde a comunidade trabalha), **client data** (público, baixado pelo jogador) e **testes**. Um projeto só para quem edita; repositórios separados só no fim, publicados daqui com `git subtree split`.

- Mudar só os dados não pode exigir outro servidor nem outro cliente.
- O client data é 100% compatível com o TMW: os extras do Mana GlaDe ficam numa pasta à parte, e sem eles tudo funciona.
- O cliente só baixa dados passivos (PNG, XML, TMX, OGG, GLB): `.pck`, `.tscn`, `.scn` e `.tres` podem trazer código.

- [ ] O cliente do `testePraiaPorto.gd` (1500 linhas) para o Mana GlaDe, com o `testeCliente` conferindo cada etapa. Ele já só conhece a `PlayerSession` e o `WorldView`.
  1. A interface (`ui/`: barras, inventário, aviso de morte), o fade (`TmwFade`) e os números (`TmwSplashText`).
  2. `TmwWorld`: NPCs, monstros e itens na tela, golpes e mortes.
  3. `TmwControl` (clique, mira, automático, ir até, pegar) e `TmwClient` (mapa, câmera, zoom, warp), com o ajuste da `testePraiaPorto3d`. No fim, o cliente abre num projeto sem o servidor, com uma sessão falsa.
  - As classes novas do Mana GlaDe têm a API em inglês. O teste fica com o servidor, os itens iniciais, o `--dados` e as medições.
- [ ] Conferir os ids do `items.tsv` com os do `items.xml`.
- [ ] Repositórios: primeiro o client data, depois o gdMana.

## Fase 4: dados do jogador (próxima)

- [ ] Salvar e carregar quests, itens e equipamento. ⚠️ O JSON da Godot lê números como `float`: use `ConfigFile`/`var_to_str`.
- [ ] Limite de itens no inventário.
- [ ] Equipamento: `equipScript`/`mbonus`, flechas, sprite da arma no ataque, equipar pela rede.

## Combate

- [ ] O `mob_ai_lazy`: o mapa sem jogador ainda pensa a cada 100 ms.

- [ ] Peso: o máximo, a vida que não volta com metade dele, o item do chão que não cabe.
- [ ] Nível da profissão e os pontos de habilidade.
- [ ] Interface: gastar os pontos de atributo (`statusUp`).

## Fase 3: conforto ao escrever NPC

- [ ] Toque ao chegar sem andar (o `pc_movepos` do eAthena).
- [ ] Comandos que faltam: `setcamnpc`/`restorecam`, `addtimer`/`deltimer`, `isLegacyAccount`, `displayBottom`, `npcTalk3`.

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
- [ ] Presets de exportação do cliente e do servidor, conferidos em `.zip`.
- [ ] Manter o modo "tudo junto" (listen server).
- [ ] Rede por módulos ([REDE.md](REDE.md)).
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
