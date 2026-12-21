// The same aggregates cross the seam on both sides of the collision ribbon.
// uv is in world metres. Gravel is grey shale, dirt is compacted clay.
uniform sampler2D upland_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D upland_n : repeat_enable, filter_linear_mipmap_anisotropic;
vec4 strata(sampler2D samples,float key,vec2 p) {
	vec2 step_uv=vec2(.25,.5);
	vec2 base=floor(vec2(mod(key,4.),key*.25))*step_uv;
	vec2 dx=dFdx(p)*.96875*step_uv;
	vec2 dy=dFdy(p)*.96875*step_uv;
	vec2 uv=base+(fract(p)*.96875+.015625)*step_uv;
	vec4 sharp=textureGrad(samples,uv,clamp(dx,vec2(-.004),vec2(.004)),clamp(dy,vec2(-.004),vec2(.004)));
	float d=max(length(dx),length(dy));
	return mix(sharp,textureLod(samples,base+step_uv*.5,9.),smoothstep(.007,.059,d));
}
vec3 grit_colour(vec2 uv, float gravel, float rough) {
	vec3 gravel_c=strata(upland_c,7.,uv*.299).rgb;
	vec3 clay_c=strata(upland_c,5.,uv*.347).rgb;
	return mix(clay_c,gravel_c,smoothstep(.103,.824,.236+.497*gravel+(rough-.5)*.546))*(.634+.643*rough);
}
#include "res://shaders/winter.gdshaderinc"
vec3 snowdrift(vec2 uv,float noise){
	vec3 snow=strata(upland_c,.0,uv*.219).rgb;
	vec3 distant=strata(upland_c,2.,uv*.01311).rgb;
	return mix(snow,distant,.41)*(.696+.41*noise);
}
