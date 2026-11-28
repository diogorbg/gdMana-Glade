## Põe um script (NPC ou uso de item) no mapa. O nome do nó é o `npcId`.
class_name ScriptNode extends Node2D

@export var npc: ScriptRes
## Aparência do NPC para o cliente: a classe do eAthena (o número depois do
## nome no cabeçalho do NPC, como o `160` de `script Gaspar 160,{`). Quem sabe
## que sprite é esse é o cliente. -1 = sem aparência (script de item, função).
@export var sprite := -1
