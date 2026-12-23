// Lumière commune du décor : terminateur doux, ombres teintées par l'ambiance.
void light() {
	float d = smoothstep(-0.22, 0.72, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * 0.31831 * ATTENUATION * d;
}
