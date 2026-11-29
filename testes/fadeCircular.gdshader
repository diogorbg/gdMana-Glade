shader_type canvas_item;
// O preto da troca de mapa do testePraiaPorto (progresso de 0 a 1 ao entrar
// na porta e de 1 a 0 ao sair): a tela toda escurece e, com o circular, fora
// de um círculo em volta do jogador (do diâmetro da altura da tela) escurece
// no dobro da velocidade, ficando opaco na metade do fade.

uniform float progresso : hint_range(0.0, 1.0) = 0.0;
uniform bool circular = true;
// O centro do círculo e o tamanho do retângulo, em pixels dele.
uniform vec2 centro = vec2(0.0);
uniform vec2 tamanho = vec2(1.0);
// A borda do círculo, que vai de transparente a opaco, em fração do raio.
uniform float borda : hint_range(0.0, 1.0) = 0.15;

void fragment() {
	float alfa = progresso;
	if (circular) {
		float raio = tamanho.y * 0.5;
		float distancia = length(UV * tamanho - centro);
		float fora = smoothstep(raio * (1.0 - borda), raio, distancia);
		alfa = max(alfa, fora * min(progresso * 2.0, 1.0));
	}
	COLOR = vec4(0.0, 0.0, 0.0, alfa);
}
