shader_type spatial;
render_mode unshaded, blend_add, depth_draw_opaque, fog_disabled, shadows_disabled;
// La Veilleuse : un corps fait de clarté, plus vif sur ses contours.
uniform vec3 clarte : source_color = vec3(1.0,0.82,0.5);
uniform float k = 1.0;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float f=pow(1.-abs(dot(NORMAL,VIEW)),1.6);
	float o=.5+.5*sin(w.y*22.-TIME*5.+sin(w.x*9.));
	ALBEDO=clarte*(.07+.85*f+.10*o)*k;
}
