shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
uniform sampler2D masonry_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D masonry_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D land_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
uniform float wet=0.;
uniform int section=0;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float seam(float x,float w){
	float span=max(.00001,fwidth(x));
	return (1.-smoothstep(w-.48*span,w+.52*span,abs(fract(x+.5)-.5)))*min(1.,w*1.63/span);
}
void fragment(){
	vec3 n=normalize(world_n);
	bool underground=UV2.x>.5;
	float h=UV2.y;
	vec3 u_axis=abs(n.y)>.93?vec3(1.,0.,0.):normalize(cross(vec3(0.,1.,0.),n));
	vec3 v_axis=cross(u_axis,n);
	vec2 uv=underground?UV:vec2(dot(world_p,u_axis),dot(world_p,v_axis));
	vec2 st=uv*vec2(.293,.327);
	vec4 weather=texture(patina,uv*vec2(.218,-.122));
	vec3 mixfield=texture(fibres,(world_p.xz+world_p.y*.412)*.055).rgb;
	vec3 grit=texture(fibres,st*.477).rgb;
	float humidity=smoothstep(.316,.726,mixfield.g*.625+grit.r*.375);
	float stain=smoothstep(.35,.68,.39*weather.g+.32*weather.r+.19*mixfield.b+.1*grit.b);
	float waterline=1.-smoothstep(.15,2.34,world_p.y-.319*mixfield.g);
	float joint=seam(uv.x/3.988,.0032);
	float course=seam(uv.y/1.125,.008);
	float slot=section==2?13.:(section==1?11.:14.);
	vec3 base=tile_fetch(masonry_c,slot,st).rgb;
	vec4 encoded=tile_fetch(masonry_n,slot,st);
	float rough=.741;
	float spec=.236;
	float metal=0.;
	vec3 light=vec3(0.);
	vec2 bump=(encoded.rg-.5)*.737;
	float ao=mix(.66,1.,encoded.a);
	if(underground) {
		// Lower wall tiles, dirt stripes below the kerb, expansion seams,
		// soot above the emergency panels and galvanized steel arch ribs.
		float low=1.-smoothstep(.112,.512,h);
		float baked=.246+.213*humidity+.095*mixfield.g;
		float grime=clamp(.19*weather.g+stain*.37+.317*low,.0,1.);
		float soot=smoothstep(2.23,6.54,h);
		base*=mix(vec3(.943,.932,.876),vec3(.513,.474,.388),grime);
		if(section==0){
			base*=vec3(.446,.449,.467);
			base*=1.-course*.151;
			bump*=1.17;
			rough=.806-humidity*.36;
		}else if(section==1){
			vec2 cells=vec2(uv.x/.616,uv.y/.289);
			float grout=max(seam(cells.x,.0083),seam(cells.y,.019));
			float shade=hash_ground(floor(cells));
			base=mix(vec3(.293,.304,.278),base,.571);
			base*=.812+.178*shade;
			base=mix(base,vec3(.078,.074,.071),grout);
			base*=mix(vec3(1.),vec3(.483,.393,.291),grime);
			float cap=smoothstep(2.231,2.236,h);
			base=mix(base,vec3(.064,.112,.128),cap*.845);
			rough=.482-.216*humidity+.297*grout;
			spec=.391;
		}else if(section==2){
			vec3 paint=mix(vec3(.061,.108,.11),vec3(.07,.084,.085),smoothstep(.97,2.42,h));
			base=mix(paint,base,stain*.56);
			base*=.689+.48*grit.b;
			metal=.396;
			rough=.391+.261*stain;
		}else{
			float strip=1.-smoothstep(1.09,2.,h);
			float gap=seam(uv.x*.249,.033);
			base=vec3(.262,.186,.104);
			light=mix(vec3(2.32,1.966,1.529),vec3(.578,.359,.137),strip);
			light*=1.-.81*gap;
			rough=.253;
		}
		base*=1.-.614*joint-.14*humidity;
		ao*=max(.136,baked-.142*soot-.278*low)*(1.-.447*joint);
	}else{
		vec3 rock=tile_fetch(land_c,10.,uv*.209).rgb;
		float spray=max(wet,waterline);
		float dark=smoothstep(.0,.809,humidity*.514+stain*.486);
		rough=.747-.41*spray;
		if(section==2){
			base=mix(vec3(.082,.068,.054),base,.336+.517*stain);
			metal=.348;
		}else{
			base=mix(base,rock,.463);
			base*=1.-.396*course-.236*joint;
			bump*=1.62;
		}
		base*=mix(vec3(.855,.862,.814),vec3(.509,.417,.312),dark*.72);
		base*=mix(vec3(1.),vec3(.441,.557,.388),waterline);
		base*=1.-.326*spray;
	}
	base*=.757+.369*grit.b+.171*weather.r;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(bump.x*u_axis+bump.y*v_axis));
	ALBEDO=base;
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=spec;
	EMISSION=light;
	AO=ao;
	AO_LIGHT_AFFECT=underground?.277:.471;
}
