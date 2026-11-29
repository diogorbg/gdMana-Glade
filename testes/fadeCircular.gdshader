shader_type canvas_item;
// O preto da troca de mapa do testePraiaPorto (progresso de 0 a 1 ao entrar
// na porta e de 1 a 0 ao sair). Com o circular, um círculo em volta do
// jogador (do diâmetro da altura da tela) fecha até sumir, enquanto fora dele
// escurece de transparente a opaco; ao sair, o contrário. Sem o circular, a
// tela toda só escurece.

uniform float progresso : hint_range(0.0, 1.0) = 0.0;
uniform bool circular = true;
// O centro do círculo e o tamanho do retângulo, em pixels dele.
uniform vec2 centro = vec2(0.0);
uniform vec2 tamanho = vec2(1.0);
// A borda do círculo, que vai de transparente a opaco, em fração do raio
// inicial.
uniform float borda : hint_range(0.0, 1.0) = 0.15;

void fragment() {
	float alfa = progresso;
	if (circular) {
		float raioInicial = tamanho.y * 0.5;
		float raio = mix(raioInicial, 0.0, progresso);
		float distancia = length(UV * tamanho - centro);
		float fora = smoothstep(raio - raioInicial * borda, raio, distancia);
		alfa = fora * progresso;
	}
	COLOR = vec4(0.0, 0.0, 0.0, alfa);
}
