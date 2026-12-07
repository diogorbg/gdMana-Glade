## Onde o servidor guarda os jogadores entre uma sessão e outra. O resto do
## gdMana só conhece esta interface: guardar em texto (TextPlayerStore), num
## banco (SQLite) ou na memória é escolha de quem cria o servidor.
## Os dados de um jogador são o Dictionary do PlayerServer.toData(), pelo nome
## do personagem (ver docs/gdmana.md, "Salvar e carregar").
##   var store := TextPlayerStore.new('user://players')
##   if store.loadPlayer(p) == ERR_DOES_NOT_EXIST: ... # personagem novo
##   map.add_child(p)
##   store.savePlayer(p)
@abstract class_name PlayerStore extends RefCounted

## Versão do formato do toData(): sobe quando um campo muda de sentido, para o
## fromData() saber converter os dados antigos.
const VERSION := 1

## Se há dados salvos do jogador.
@abstract func hasPlayer(playerName: String) -> bool

## Os dados salvos do jogador ({} se não há, ou se não deu para ler: ver loadPlayer).
@abstract func loadData(playerName: String) -> Dictionary

## Guarda os dados do jogador, no lugar dos anteriores.
@abstract func saveData(playerName: String, data: Dictionary) -> Error

## Apaga os dados do jogador.
@abstract func erasePlayer(playerName: String) -> Error

## Os nomes dos jogadores salvos.
@abstract func playerNames() -> PackedStringArray

## Guarda vários jogadores de uma vez (nome → dados), como os dois lados de uma
## troca. Aqui, um por um: quem consegue guardar tudo junto (uma transação)
## sobrescreve. Devolve o último erro (OK se todos foram salvos).
func saveMany(datas: Dictionary[String, Dictionary]) -> Error:
	var result := OK
	for playerName in datas:
		var err := saveData(playerName, datas[playerName])
		if err: result = err
	return result

## Guarda o jogador (toData), pelo playerName dele.
func savePlayer(player: PlayerServer) -> Error:
	return saveData(player.playerName, player.toData())

## Guarda vários jogadores de uma vez (ver saveMany).
func savePlayers(players: Array[PlayerServer]) -> Error:
	var datas: Dictionary[String, Dictionary] = {}
	for player in players:
		datas[player.playerName] = player.toData()
	return saveMany(datas)

## Carrega no jogador (fromData) os dados salvos com o playerName dele, antes
## de ele entrar no mapa. ERR_DOES_NOT_EXIST = personagem novo; outro erro =
## os dados existem, mas não deu para usá-los (não deixe entrar, senão o
## próximo save apaga o que estava lá).
func loadPlayer(player: PlayerServer) -> Error:
	var data := loadData(player.playerName)
	if data.is_empty():
		return ERR_FILE_CORRUPT if hasPlayer(player.playerName) else ERR_DOES_NOT_EXIST
	return OK if player.fromData(data) else ERR_INVALID_DATA
