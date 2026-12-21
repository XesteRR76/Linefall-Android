shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/pools.gdshaderinc"
#include "res://shaders/rain_ring.gdshaderinc"
// Aprons are part of the near road layer. A matte finish remains underneath
// for low-detail landscape captures and the local paint reflection probes.
uniform sampler2D aprons : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D lots : filter_linear,repeat_disable;
uniform sampler2D shelter : filter_linear_mipmap,repeat_disable,hint_default_white;
uniform sampler2D land_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D tar_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D tar_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wear_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wear_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D repairs : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float precipitation=0.;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=world.xz;
	float dist=distance(world,CAMERA_POSITION_WORLD);
	float lot=texture(lots,(p+vec2(2001.25))/4002.5).r;
	if(lot<.526 || dist>245.) discard;
	float exposure=texture(shelter,p/4000.+.5).r;
	vec4 marks=texture(aprons,UV);
	vec3 broad=texture(fibres,p*.032).rgb;
	vec3 middle=texture(fibres,p*.199).rgb;
	vec3 fine=texture(fibres,p*1.72).rgb;
	float seed=floor(UV2.x+.5);
	float test=step(4.5,seed);
	float gradient=smoothstep(.546,.92,lot)*(1.-smoothstep(122.,235.,dist));
	vec3 slab=tile_fetch(land_c,10.,p*.173).rgb;
	vec4 sn=tile_fetch(land_n,10.,p*.173);
	vec2 d=vec2(dot(p,vec2(.762,.647)),dot(p,vec2(-.647,.762)))*.099;
	vec2 damage=d*vec2(.73,.41)+.082*(broad.gb-.5);
	vec4 defect=texture(repairs,damage);
	vec4 pit=texture(relief,damage);
	float expansion=smoothstep(.467,.726,.55*middle.r+.45*broad.g);
	float hand=smoothstep(.189,.673,defect.g+middle.b*.174);
	float point=smoothstep(.227,.587,defect.b+middle.r*.192)*(1.-test*.51);
	vec2 binder=p*.253+vec2(.227,.511);
	vec3 film=texture(tar_c,binder).rgb;
	vec4 tn=texture(tar_n,binder);
	vec3 bed=texture(wear_c,d).rgb;
	vec4 wn=texture(wear_n,d);
	float asphalt=clamp(.24+.54*(1.-expansion)+.14*test+.58*hand,.11,.986);
	vec3 c=mix(slab*.82,mix(bed*.92,film,max(.612,hand)),asphalt);
	vec4 nr=mix(sn,mix(wn,tn,.774),asphalt);
	float split=defect.r*(.293+expansion*.613+point*.157);
	c*=1.027-.174*hand-.569*split-.282*point;
	float cut=1.-sat1(.69*split+.67*point);
	float paint=smoothstep(.024,.79,max(marks.g,marks.b));
	paint*=cut*sat1(.924+1.57*(fine.b-.5)+.444*(middle.r-.5));
	vec3 tint=mix(vec3(.474,.245,.031),vec3(.558,.541,.477),smoothstep(-.037,.04,marks.b-marks.g));
	c=mix(c,tint*(.62+fine.g*.506),paint*.949);
	float rubber=smoothstep(.024,1.034,marks.r);
	c*=vec3(1.-rubber*.688,1.-rubber*.693,1.-rubber*.703);
	c*=.676+middle.b*.321+broad.r*.268;
	float snow=precipitation*smoothstep(164.,229.,world.y)*smoothstep(220.,540.,-world.z)*(1.-smoothstep(90.,324.,world.x));
	c=mix(c,vec3(.664,.717,.811)*(.716+.184*fine.r),snow*.827);
	float runoff=smoothstep(.106,.371,marks.a);
	float depth=marks.a*.386+.273*broad.b+.194*middle.r+.097*fine.r+.164*hand+.118*point;
	float damp=wet*mix(.267,1.,runoff)*(1.-snow);
	float mirror=wet*smoothstep(.914-.482*wet,.996-.489*wet,depth)*runoff*gradient*(1.-snow);
	vec2 n=(nr.rg-.5)*.711+(pit.rg-.5)*(.076+.486*point+.468*split);
	n*=1.-.978*mirror;
	if(precipitation>.01 && dist<35. && mirror>.01){
		vec3 wave=rain_impacts(p,dist,precipitation)*mirror;
		n+=wave.rg*vec2(.298,-.298);
		c+=wave.b*.097;
	}
	c*=exposure*(1.-.388*damp-.197*mirror);
	ALBEDO=mix(slab*exposure*(1.-wet*.257),c,gradient);
	AO=exposure*mix(1.,.839+.161*nr.a-.159*rubber,gradient);
	AO_LIGHT_AFFECT=.339;
	SPECULAR=mix(.245,.55,sat1(mirror+damp*.557));
	ROUGHNESS=mix(max(.304,.526+.371*nr.b-.201*damp-.083*rubber-.094*paint),.047+.038*middle.b,mirror);
	CLEARCOAT=mirror*.118;
	CLEARCOAT_ROUGHNESS=.25-.18*mirror;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(n.x,.0,-n.y));
	if(mirror_strength>.01 && dist<107.){
		RADIANCE=pool_light(world,middle.rg,n,dist,mirror);
	}
}
