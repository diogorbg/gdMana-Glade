shader_type canvas_item;
// O preto do TmwFade: progress vai de 0 (aberto) a 1 (tudo preto). Com o
// circular, um círculo (do diâmetro da altura da tela) fecha até sumir no
// center, enquanto fora dele escurece de transparente a opaco. Sem o circular,
// a tela toda só escurece.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool circular = true;
// O centro do círculo e o tamanho do retângulo, em pixels dele.
uniform vec2 center = vec2(0.0);
uniform vec2 rectSize = vec2(1.0);
// A borda do círculo, que vai de transparente a opaco, em fração do raio
// inicial.
uniform float border : hint_range(0.0, 1.0) = 0.15;

void fragment() {
	float alpha = progress;
	if (circular) {
		float startRadius = rectSize.y * 0.5;
		float radius = mix(startRadius, 0.0, progress);
		float dist = length(UV * rectSize - center);
		alpha *= smoothstep(radius - startRadius * border, radius, dist);
	}
	COLOR = vec4(0.0, 0.0, 0.0, alpha);
}
