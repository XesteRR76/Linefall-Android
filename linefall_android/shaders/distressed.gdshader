shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/reflection.gdshaderinc"
#include "res://shaders/enamel.gdshaderinc"
uniform vec3 offset=vec3(0.);
uniform bool strained=false;
varying vec3 local;
varying vec3 upright;
void vertex(){
	local=VERTEX+offset;
	upright=NORMAL;
}
void fragment(){
	vec2 ripple;
	vec3 hue;
	float rough;
	float metal;
	float coat;
	float ao;
	enamel(local,normalize(upright),strained?COLOR.r:0.,hue,rough,metal,coat,ao,ripple);
	ALBEDO=hue;
	ROUGHNESS=rough;
	METALLIC=metal;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.219-.136*wet;
	AO=ao;
	AO_LIGHT_AFFECT=.31;
	SPECULAR=.42;
	NORMAL=normalize(NORMAL+vec3(ripple,0.));
	if(scenery && ROUGHNESS<.586) {
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		RADIANCE=surrounding(ray,ROUGHNESS);
	}
}
