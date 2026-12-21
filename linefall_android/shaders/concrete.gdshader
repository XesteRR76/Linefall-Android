shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D cement_c : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cement_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap;
uniform sampler2D slab : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_view : source_color,repeat_disable,filter_linear;
uniform bool polish=false;
varying vec2 position;
void vertex(){position=VERTEX.xz;}
void fragment(){
	vec2 p=position;
	float r=length(p);
	float center=UV2.x;
	vec4 footprints=texture(slab,p/28.+.5);
	vec4 marks=texture(patina,p*.416);
	vec4 grain=texture(fibres,p*.276);
	vec2 coord=p*.21+vec2(.815,.735)+.016*(grain.rg-.5);
	vec4 rough=texture(cement_n,coord);
	vec3 albedo=texture(cement_c,coord).rgb;
	float tyre=footprints.g;
	float soiled=footprints.b;
	float wear=.37*grain.g+.47*marks.r+.27*grain.b;
	float edge=1.-smoothstep(.0,.017,min(abs(fract(p*.421+.5).x-.5),abs(fract(p*.421+.5).y-.5)));
	albedo*=mix(vec3(.618,.667,.731),vec3(.483,.521,.547),center);
	albedo*=1.-.667*tyre-.453*soiled;
	albedo*=1.-.131*edge*(1.-center);
	albedo*=.831+.368*grain.r;
	float ink=(1.-smoothstep(.036,.054,abs(abs(p.x)-2.479)))*smoothstep(3.728,4.059,r);
	ink+=1.-smoothstep(.014,.019,abs(r-4.28));
	float crack=smoothstep(.615,.912,wear+.136*rough.b);
	ink=clamp(ink*(1.-crack*.96),0.,1.);
	albedo=mix(albedo,vec3(.58,.318,.08),ink*.738);
	float smoothness=smoothstep(.161,.682,wear);
	float floor_ao=footprints.r*rough.a;
	float shine=max(mix(.414,.849,center)*(.424+.609*smoothness),soiled);
	float ridged=.048*grain.a+.051*rough.b;
	vec2 normal=(rough.rg-.5)*(.783-.603*shine)+.045*(marks.rg-.5);
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(normal.x,1.,-normal.y));
	ROUGHNESS=mix(.552,.135,shine)+ridged;
	METALLIC=.082+.23*center;
	CLEARCOAT=shine*.217;
	CLEARCOAT_ROUGHNESS=.28-shine*.173;
	ALBEDO=albedo;
	AO=floor_ao;
	AO_LIGHT_AFFECT=.757;
	if(polish){
		vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
		uv+=vec2(normal.x*.059,normal.y*.096);
		vec2 scatter=vec2(.0021,.004)*(.92-shine*.557);
		vec3 c=texture(floor_view,uv).rgb*.4;
		c+=.15*(texture(floor_view,uv+scatter).rgb+texture(floor_view,uv-scatter).rgb
		       +texture(floor_view,uv+vec2(-scatter.x,scatter.y)).rgb+texture(floor_view,uv+vec2(scatter.x,-scatter.y)).rgb);
			RADIANCE=vec4(c*.891,smoothstep(.031,.379,shine)*.967);
		float angle=1.-clamp(dot(NORMAL,VIEW),0.,1.);
		EMISSION+=c*pow(angle,2.4)*shine*.561;
	}
}
