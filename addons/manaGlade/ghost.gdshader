shader_type canvas_item;
// O fantasma do que o cenário encobre (TmwGhost): pinta só uma parte dos pixels,
// num padrão, e esses opacos. O padrão é preso ao mapa, e não ao desenho: onde
// dois se encostam, o fantasma do da frente cobre o do de trás, sem misturar as
// cores. Com paletas, leva também a tinta.

#include "res://addons/manaGlade/dye.gdshaderinc"
#include "res://addons/manaGlade/dither.gdshaderinc"

// A parte dos pixels pintados: 0.5 é o xadrez, 0.25 um pixel a cada quatro.
uniform float density : hint_range(0.0, 1.0, 0.0625) = 0.5;

varying vec2 mapPos;
varying vec4 vertexColor;

void vertex() {
	mapPos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vertexColor = COLOR;
}

void fragment() {
	// o pixel translúcido (sombra, borda) fica de fora: pintado duas vezes, escureceria
	if (COLOR.a < 0.8 || !dithered(mapPos, density)) {
		discard;
	}
	applyDye(texture(TEXTURE, UV), vertexColor.rgb, COLOR.rgb);
}
