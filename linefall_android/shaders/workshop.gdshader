shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
uniform sampler2D masonry_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D masonry_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sundries_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sundries_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap;
uniform sampler2D notice : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 local;
varying vec3 n;

vec4 equipment(sampler2D source_map,float which,vec2 coord){
	vec2 start=floor(vec2(mod(which,2.),which*.5))*.5;
	return textureGrad(source_map,start+(fract(coord)*.96875+.015625)*.5,
		clamp(dFdx(coord)*.484375,vec2(-.008),vec2(.008)),
		clamp(dFdy(coord)*.484375,vec2(-.008),vec2(.008)));
}
void vertex(){
	local=VERTEX;
	n=NORMAL;
}
void fragment(){
	vec3 p=local;
	vec3 normal=normalize(n);
	vec3 u_axis=abs(normal.y)>.96?vec3(1.,0.,0.):normalize(cross(vec3(0.,1.,0.),normal));
	vec3 up=cross(normal,u_axis);
	float key=floor(UV2.x+.5);
	vec3 base=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec2 coord=vec2(dot(p,u_axis),-p.y+.067*dot(normal,p));
	vec4 grit=texture(fibres,(p.xz+p.y*.593)*.348);
	vec4 dust=texture(patina,coord*vec2(.497,.295));
	float stain=sat1(.39*dust.r+.46*grit.b+.37*dust.g);
	float grime=smoothstep(.479,.857,stain);
	vec2 bump=vec2(.0);
	float rough=.679;
	float metal=0.;
	float ao=COLOR.a;
	vec3 lit=vec3(0.);
	if(key<16.) {
		vec2 repeat_uv=UV*(key<3.?.633:key==10.?.31:.422)+vec2(.132,.73);
		vec4 relief=tile_fetch(masonry_n,key,repeat_uv);
		base*=tile_fetch(masonry_c,key,repeat_uv).rgb*(1.07-grime*.466);
		bump=(relief.rg-.5)*1.727;
		ao*=relief.a;
		rough=mix(.532,.97,relief.b);
		if(key==10.||key==13.)metal=.416;
	}else if(key<20.){
		base*=equipment(sundries_c,key-16.,UV).rgb;
		vec4 relief=equipment(sundries_n,key-16.,UV);
		ao*=relief.a;
		rough=clamp(.127+.736*relief.b,.238,.852);
		metal=.472-.373*grime;
		bump=(relief.rg-.5)*.81;
	}else if(key==20.||key==21.||key==26.){
		vec3 oxide=vec3(.089,.037,.019);
		float crust=smoothstep(.315,.825,grime)*.72;
		if(key==26.)crust*=.17;
		base=mix(base*(.861+.32*dust.a),oxide,crust);
		metal=(key==21.?.273:key==20.?.632:.854)*(1.-crust*.816);
		rough=(key==26.?.184:key==21.?.38:.468)+.24*grime+.072*grit.r;
		bump=(dust.rg-.5)*.174;
	}else if(key==22.){
		base*=.682+.55*grit.b;
		rough=.72+.236*dust.a;
	}else if(key==23.){
		// Ribbed translucent workshop panes with grime collected along
		// the putty. Their area lights are represented by the HDR panorama.
		vec2 frame=min(UV,1.-UV)*vec2(.86,1.);
		float edge=1.-smoothstep(.0,.121,min(frame.x,frame.y));
		float glass=.861+.24*grit.r+.106*dust.a+.09*sin(p.x*5.27+p.z*2.813);
		glass*=1.-edge*.471-grime*.12;
		glass*=1.-.058*sin(UV.x*134.);
		lit=base*glass*UV2.y*1.713;
		base*=.25;
		rough=.294;
	}else if(key==24.){
		lit=base*UV2.y*4.818;
		rough=.245;
	}else if(key==25.){
		float stripe=fract(UV.x*3.556+UV.y*3.64);
		base=mix(vec3(.016),vec3(.642,.349,.067),smoothstep(.0,.024,stripe)*(1.-smoothstep(.46,.484,stripe)));
		base*=1.-grime*.626;
		metal=.384;
	}else if(key==27.){
		base*=.794+.332*grit.g;
	}else if(key==28.){
		float hole=length(fract(UV*27.)-.5);
		base*=.131+.869*smoothstep(.081,.174,hole);
		metal=.173;
	}else if(key==29.){
		vec2 repeat_uv=UV*.633+vec2(.121,.3);
		vec4 brick=tile_fetch(masonry_c,1.,repeat_uv);
		vec4 relief=tile_fetch(masonry_n,1.,repeat_uv);
		base=mix(base*(.814+brick.r*.76),brick.rgb,grime*.442);
		ao*=relief.a;
		bump=(relief.rg-.5)*1.339;
	}else if(key>=32.){
		float k=key-32.;
		vec2 uv=(vec2(mod(k,2.),floor(k*.5))+clamp(UV,.008,.992))*vec2(.5,.125);
		base=texture(notice,uv).rgb;
		base*=1.-.236*grime;
		lit=UV2.y*base;
		rough=.349+.391*grime;
		metal=.184;
	}
	float height=smoothstep(.0,.872,p.y+.029);
	ao*=mix(.41,1.,height);
	ao*=1.-.241*smoothstep(12.05,13.69,max(abs(p.x),abs(p.z)));
	if(p.y<.279 && key!=26.)base*=mix(.694,.916,height);
	vec3 mapped=normalize(normal+u_axis*bump.x+up*bump.y);
	NORMAL=normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*mapped);
	ALBEDO=base;
	EMISSION=lit;
	ROUGHNESS=rough;
	METALLIC=metal;
	AO=ao;
	AO_LIGHT_AFFECT=.447;
}
