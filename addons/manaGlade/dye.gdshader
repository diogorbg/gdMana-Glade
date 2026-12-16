shader_type canvas_item;
// A tinta do TMW num sprite. A regra está no dye.gdshaderinc. Com o density
// abaixo de 1, o ser aparece ou some no padrão do fantasma (TmwSprite.fade).

#include "res://addons/manaGlade/dye.gdshaderinc"
#include "res://addons/manaGlade/dither.gdshaderinc"

// A parte dos pixels opacos pintados; os translúcidos (a sombra) só desbotam.
uniform float density : hint_range(0.0, 1.0) = 1.0;

varying vec2 mapPos;
varying vec4 vertexColor;

void vertex() {
	mapPos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vertexColor = COLOR;  // o modulate (ex.: o destaque do mouse em cima)
}

void fragment() {
	if (COLOR.a < 0.8) {
		COLOR.a *= density;
	} else if (!dithered(mapPos, density)) {
		discard;
	}
	applyDye(texture(TEXTURE, UV), vertexColor.rgb, COLOR.rgb);
}
