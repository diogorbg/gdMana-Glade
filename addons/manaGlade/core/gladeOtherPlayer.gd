class_name GladeOtherPlayer
extends GladeBeing
## Outro jogador no mapa ([GladeBeing]).

## O nome dele, que é também o [member GladeBeing.displayName].
var playerName := '':
	set(value):
		playerName = value
		displayName = value
