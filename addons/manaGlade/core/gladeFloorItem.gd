class_name GladeFloorItem
extends GladeBeing
## O item no chão ([GladeBeing]).

## O id do item no chão no servidor (o que o pedido de pegar leva).
var floorId := 0
## O id do item e a quantidade.
var item := 0
var amount := 1
## O tile em que ele está.
var cell := Vector2i.ZERO
