// O padrão de pixels do fantasma e do ser que aparece ou some: preso ao mapa, e
// não ao desenho, e encaixado (os pixels de uma parte menor estão todos na maior).

// A ordem em que os pixels acendem (a matriz de Bayer 4 x 4).
const float BAYER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

// Se o pixel do mapa em mapPos é pintado com a parte density (0 a 1): 0.5 é o
// xadrez, 0.25 um pixel a cada quatro, 1 todos.
bool dithered(vec2 mapPos, float density) {
	ivec2 p = ivec2(floor(mapPos)) & ivec2(3);
	return BAYER[p.y * 4 + p.x] < density * 16.0;
}
