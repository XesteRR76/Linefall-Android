shader_type spatial;
render_mode cull_disabled,depth_draw_never,diffuse_lambert;
uniform sampler2D fibres: repeat_enable,filter_linear_mipmap;
uniform float clock;
varying float life;
varying float substrate;
varying vec3 world;
varying float along;
void vertex(){
	life=1.-smoothstep(12.,17.,clock-INSTANCE_CUSTOM.x);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	along=INSTANCE_CUSTOM.y+(.5-VERTEX.z)*INSTANCE_CUSTOM.w;
	substrate=INSTANCE_CUSTOM.z;
}
void fragment(){
	vec3 grain=texture(fibres,world.xz*.728).rgb;
	float x=UV.x+.0163*(grain.r-.5);
	float lateral=abs(x-.5)*2.;
	float cut=abs(fract(x*4.52+.239)-.5);
	float rib=smoothstep(.094,.159,cut);
	float tread=abs(fract(along*11.+abs(x-.5)*1.927)-.5);
	float sharp=1.-smoothstep(.013,.083,fwidth(along));
	float groove=(1.-smoothstep(.072,.14,tread))*sharp;
	float inside=mix(.369,1.,rib)*(1.-.682*groove);
	float streak=mix(.764,1.,rib);
	float rubber=mix(streak,inside,substrate);
	float fade=1.-smoothstep(54.,114.,length(VERTEX));
	float gradient=1.-smoothstep(.689,1.,lateral+.24*(grain.r-.5));
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.813+.116*grain.r;
	ALPHA=life*COLOR.a*gradient*rubber*fade*(.537+.881*grain.b);
}
