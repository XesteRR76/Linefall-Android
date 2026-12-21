shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
uniform sampler2D basalt_c : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D land_c : source_color, repeat_enable, filter_linear_mipmap;
uniform float wet=0.;
varying vec3 place;
varying vec3 slope;
void vertex(){
	place=VERTEX;
	slope=normalize(NORMAL);
}
void fragment(){
	vec3 n=normalize(slope);
	vec2 p=place.xz;
	vec4 band=texture(fibres,p*.00094);
	vec3 grain=texture(fibres,p*.01537+place.y*.00318).rgb;
	vec3 weights=abs(n*n);
	weights*=weights;
	weights/=max(.001,weights.x+weights.y+weights.z);
	// Rock foliation on the drum and scarp. Light and shade on small ribs
	// are independent of the baked, hemispherical crevice term.
	vec3 q=place*vec3(.0147,-.0188,.0157);
	vec3 clean=texture(basalt_c,q.xy).rgb*weights.z+texture(basalt_c,q.zy).rgb*weights.x+texture(basalt_c,q.xz).rgb*weights.y;
	vec3 stone=clean*mix(vec3(.718,.819,.916),vec3(1.122,1.035,.856),band.r);
	float bed=place.x*.0083+place.z*.0051-place.y*.042;
	float sunburn=sin(bed*4.11+band.r*7.68+grain.b*2.351);
	float deposition=.65*grain.r+.35*band.b;
	vec2 strata=vec2(dot(p,vec2(.749,.714)),bed*9.73)*.011;
	vec3 sandstone=tile_fetch(land_c,6.,strata).rgb*(.758+.43*band.g+.152*sunburn);
	float bare=smoothstep(.15,.43,1.-n.y+.69*(band.b-.45)+.49*(grain.r-.527));
	float treeline=1.-smoothstep(269.,434.,place.y+137.*(deposition-.4));
	float alpine=smoothstep(.0,738.,-p.y+191.-.18*p.x)*(1.-smoothstep(-193.,451.,p.x));
	float dry=COLOR.g;
	vec3 earth=mix(tile_fetch(land_c,7.,p*.00421).rgb,vec3(.033,.044,.024)*(1.+grain.r*.91),treeline*(.33+.614*band.g));
	earth*=mix(vec3(1.27,1.071,.91),vec3(.672,.787,.804),alpine);
	earth=mix(earth,sandstone*(.597+.816*band.b),dry);
	stone=mix(stone,sandstone,dry);
	vec3 col=mix(earth,stone,bare*.914);
	float frost=COLOR.b+alpine*(.62*(1.-COLOR.a)+.237*wet);
	float powder=smoothstep(.294,.623,n.y+frost*.892+(grain.r-.523)*.794+(band.g-.5)*.417-.551);
	powder*=smoothstep(.017,.614,frost);
	col=mix(col,vec3(.642,.711,.742)*(.613+.616*grain.g),powder);
	float shade=COLOR.r;
	col*=mix(.264,1.21,shade)*(.668+.717*deposition);
	float wetting=wet*(1.-powder)*(.526+.364*bare);
	ALBEDO=col*(1.-.311*wetting);
	AO=shade;
	AO_LIGHT_AFFECT=.581;
	SPECULAR=.237;
	ROUGHNESS=.893-.21*wetting;
}
