shader_type canvas_item;
// A tinta do TMW num sprite. A regra está no dye.gdshaderinc.

#include "res://addons/manaGlade/dye.gdshaderinc"

varying vec4 vertexColor;

void vertex() {
	vertexColor = COLOR;  // o modulate (ex.: o destaque do mouse em cima)
}

void fragment() {
	applyDye(texture(TEXTURE, UV), vertexColor.rgb, COLOR.rgb);
}
