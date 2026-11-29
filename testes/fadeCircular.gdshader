shader_type canvas_item;
// O preto da troca de mapa do testePraiaPorto: um furo redondo em volta do
// jogador, que fecha (progresso de 0 a 1) ao entrar na porta e abre ao sair.
// Sem o circular, a tela toda só escurece.

uniform float progresso : hint_range(0.0, 1.0) = 0.0;
uniform bool circular = true;
// O centro do furo e o tamanho do retângulo, em pixels dele.
uniform vec2 centro = vec2(0.0);
uniform vec2 tamanho = vec2(1.0);

void fragment() {
	float alfa = progresso;
	if (circular) {
		// o raio que cobre a tela toda é o do canto mais longe do centro
		float raioMax = length(max(centro, tamanho - centro)) + 1.0;
		float raio = mix(raioMax, -1.0, progresso);
		alfa = smoothstep(raio - 1.0, raio + 1.0, length(UV * tamanho - centro));
	}
	COLOR = vec4(0.0, 0.0, 0.0, alfa);
}
