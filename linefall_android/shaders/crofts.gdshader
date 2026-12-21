shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/pools.gdshaderinc"
#include "res://shaders/rain_ring.gdshaderinc"
uniform sampler2D topsoil_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D topsoil_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D land_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ruts : repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D lots : filter_linear,repeat_disable;
uniform sampler2D shelter : filter_linear_mipmap,repeat_disable,hint_default_white;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float precipitation=0.;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=world.xz;
	float dist=distance(world,CAMERA_POSITION_WORLD);
	float lot=texture(lots,(p+vec2(2001.25))/4002.5).g;
	if(lot<.27 || dist>164.)discard;
	vec4 track=texture(ruts,UV);
	float gradient=smoothstep(.316,.951,lot)*(1.-smoothstep(74.,161.,dist));
	vec3 grain=texture(fibres,p*1.94).rgb;
	vec3 broad=texture(fibres,p*.217).rgb;
	vec3 micro=texture(fibres,p*6.341).rgb;
	vec3 gravel=tile_fetch(land_c,8.,p*.224).rgb;
	vec4 gn=tile_fetch(land_n,8.,p*.224);
	float sky=texture(shelter,p/4000.+.5).r;
	vec2 coord=mat2(vec2(.397,.918),vec2(-.918,.397))*p*.315+.019*(broad.gb-.5);
	vec3 mud=texture(topsoil_c,coord).rgb;
	vec4 mn=texture(topsoil_n,coord);
	float tire=smoothstep(.09,.681,track.r);
	float pressed=tire*(.39+.72*track.g+.213*grain.g);
	float soil=smoothstep(.311,.861,.341*broad.g+.218*grain.r+.451*track.a+.154*tire);
	float dust=smoothstep(.12,.781,.517*broad.b+.382*micro.g);
	vec3 c=mix(gravel*.76,mud,mix(.16,.929,soil));
	c*=clamp(.721-pressed*.392+.437*dust,.19,1.14);
	c*=.77+.34*broad.g+.186*grain.r;
	float straw=smoothstep(.04,.71,track.b*(.471+1.231*grain.r));
	c=mix(c,vec3(.474,.334,.142)*(.472+.816*micro.g),straw);
	vec4 soil_normal=mix(gn,mn,soil);
	vec2 d=(soil_normal.xy-.5)*.823;
	vec3 depression=normalize(cross(dFdx(world+vec3(0.,-.018*track.r-.012*track.g,.0)),
		dFdy(world+vec3(0.,-.018*track.r-.012*track.g,.0))));
	d+=depression.xz*sign(depression.y)*.486;
	float depth=.571*track.a+.25*broad.r+.171*grain.r+.189*tire;
	float puddle=wet*smoothstep(1.039-.412*wet,1.121-.392*wet,depth)*gradient;
	d*=1.-.987*puddle;
	if(precipitation>.01 && dist<35. && puddle>.01){
		vec3 wave=rain_impacts(p,dist,precipitation)*puddle;
		d+=wave.rg*vec2(.274,-.274);
		c+=wave.b*.079;
	}
	ALBEDO=mix(gravel,c,gradient)*(.261+.74*sky)*(1.-.356*wet-.303*puddle);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(d.x,.0,-d.y));
	ROUGHNESS=mix(max(.331,.553+.391*soil_normal.b-.271*wet),.058,puddle);
	AO=sky*(.74+.26*soil_normal.a);
	AO_LIGHT_AFFECT=.296;
	SPECULAR=.198+.227*wet;
	if(mirror_strength>.01 && dist<73.){
		RADIANCE=pool_light(world,grain.rg,d,dist,puddle);
	}
}
