shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float wet=0.0;
uniform float night=0.0;
uniform float breeze=0.0;
varying vec3 worldpos;
void vertex() {
	worldpos=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	if(UV.x>2.5){
		VERTEX.y+=sin(breeze*3.68+worldpos.x*.062+worldpos.z*.024)*abs(VERTEX.x)*.51;
	} else if(UV.x>1.5) {
		float wave=breeze*1.47+worldpos.x*.19+worldpos.z*.225;
		float force=clamp(VERTEX.y*.074,0.0,.3);
		VERTEX.xz+=force*vec2(sin(wave)*.69+cos(wave*2.22)*.13,cos(wave*.67)*.42);
	}
}
void fragment(){
	vec3 colour=COLOR.rgb;
	#ifdef CURRENT_RENDERER
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		colour=pow(max(colour,vec3(0.)),vec3(.454545));
	#endif
	#endif
	if (UV.x>1.5 && UV.x<2.5){
		float w=clamp((NORMAL.y+.26)*.43,0.0,.46);
		colour*=.845+w;
	}
	ALBEDO=colour*(1.-wet*.155);
	ROUGHNESS=clamp(UV.y-wet*.19,.25,1.);
	if(UV.x>.01 && UV.x<1.5){
		EMISSION=colour*UV.x*(1.+night*2.);
	} else if (UV.x<-.5) {
		EMISSION=vec3(1.,.584,.191)*night*1.59;
	}
}

