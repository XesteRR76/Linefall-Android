shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/reflection.gdshaderinc"
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform vec4 finish : source_color=vec4(1.);
uniform bool brake=false;
varying vec3 axle;
varying float shade;
void vertex(){
	axle=VERTEX;
	float rise=(mat3(MODEL_MATRIX)*VERTEX).y;
	shade=1.-.526*smoothstep(.082,.27,rise)-.206*(1.-smoothstep(-.264,-.173,rise));
}
void fragment(){
	float radius=length(axle.yz);
	vec2 uv=axle.zy+axle.x*vec2(.073,.243);
	vec4 dust=texture(patina,uv*vec2(4.418,1.836));
	vec4 grit=texture(patina,uv*vec2(9.542,16.716));
	float streak=smoothstep(.336,.836,dust.r*.396+dust.g*.461+grit.a*.143);
	float arc=radius*3174.;
	float line=sin(arc+1.463*dust.a)*.681+sin(arc*1.38)*.318;
	line*=1.-smoothstep(.616,2.38,fwidth(arc));
	float deposit=(.066+.19*streak+.174*(1.-smoothstep(.11,.193,radius)))*(1.-wet*.427);
	vec3 silver=finish.rgb;
	if(brake) {
		silver=vec3(.243,.228,.209)*(.806+.159*line+.343*(grit.a-.5));
		silver=mix(silver,vec3(.123,.068,.046),smoothstep(.169,.192,radius)*.488*streak);
		deposit*=.787;
	}
	float illum=(.784+.443*dust.a)*shade;
	ALBEDO=mix(silver,vec3(.041,.032,.026),deposit)*illum;
	METALLIC=.923-.43*deposit;
	ROUGHNESS=clamp((brake?.398-.061*line:.207)+.469*deposit+.14*(grit.r-.5)-wet*.122,.141,.812);
	AO=shade*(1.-deposit*.455);
	AO_LIGHT_AFFECT=.462;
	vec3 n=normalize(NORMAL+.039*vec3(grit.ga-.5,.0));
	NORMAL=n;
	SPECULAR=.46;
	if(!brake){
		float graphite=1.-smoothstep(.018,.114,dot(finish.rgb,vec3(.25,.651,.099)));
		CLEARCOAT=.479-.291*graphite;
		ROUGHNESS+=graphite*.081;
		AO*=1.-.19*graphite;
		CLEARCOAT_ROUGHNESS=.194-.117*wet;
		if(scenery) {
			vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
			RADIANCE=surrounding(ray,ROUGHNESS);
		}
	}
}
