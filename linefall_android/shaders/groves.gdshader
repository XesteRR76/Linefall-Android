shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/winter.gdshaderinc"
// Each spray has its own UV island and a curved normal field. Bark, palm
// pinnae and evergreen sprays can share a single instanced draw.
uniform sampler2D blue_rank : repeat_enable, filter_nearest;
uniform sampler2D leaves : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D woodland : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D spruce : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D saltbush : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D needles : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D specimens : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D frond : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D land_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float reach=1.;
uniform float wet=0.;
uniform float breeze=0.;
uniform vec2 observer;
varying float leaf_gate;
varying vec3 tint;
varying vec3 canopy_normal;
varying float depth;
varying float shade;
varying float frosting;
void vertex(){
	// Shape the lowest branches where a tree borders the driving corridor.
	// The same plane is used for the detailed tree and its shadow silhouette.
	if(INSTANCE_CUSTOM.w<-.5){
		float excess=max(0.,dot(VERTEX.xz,INSTANCE_CUSTOM.xy)-INSTANCE_CUSTOM.z);
		float cut=excess*(1.-smoothstep(-INSTANCE_CUSTOM.w,2.713-INSTANCE_CUSTOM.w,VERTEX.y));
		VERTEX.xz-=.899*cut*INSTANCE_CUSTOM.xy;
		VERTEX.y+=cut*.54;
	}
	vec3 origin=MODEL_MATRIX[3].xyz;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 seed=fract(origin.xz*.23771+origin.zx*.5187);
	float phase=seed.y*6.2831853;
	float d=distance(CAMERA_POSITION_WORLD.xz,origin.xz);
	float h=VERTEX.y;
	float id=UV2.x;
	float ring=UV2.y;
	leaf_gate=1.;
	bool invisible_leaf=false;
	if(ring< -256.){
		// The driver-relative distance stays stable for both the camera
		// and its reflection. A plot switches only after its last close
		// plant has reached the same proxy as the ordinary far mesh.
		float radius=floor(-ring/1024.);
		ring=-ring-radius*1024.;
		bool proxy=id>96.;
		if(proxy){id-=128.;UV2.x=id;}
		float span=max(3.2,radius*reach-.91-1.06*seed.x);
		float edge=max(2.1,span-clamp(span*.393,3.98,15.637));
		float nearby=1.-smoothstep(edge,span,length(origin.xz-observer));
		invisible_leaf=proxy?(nearby>.99997):(nearby<.00003);
		leaf_gate=proxy?-1.-nearby:nearby;
		if(proxy && nearby<.00003)leaf_gate=1.;
	}
	// Wild carrot prefers the verges below the snow line. Break up
	// patches with airier seed culms on dry or high banks.
	if(abs(id-40.)<.47 && (origin.y>145.||seed.y>.317)){
		id=44.;
		UV2.x=id;
	}
	float limit=ring*reach;
	if(limit>1.){
		float fade=1.-smoothstep(.747*limit,limit,d+seed.x*4.);
		if(limit<274.)VERTEX.y=VERTEX.y*fade-(1.-fade)*.361;
		else VERTEX*=fade;
	}
	if(id>=0. || id< -7.5){
		float low=1.-smoothstep(1.05,3.,h);
		float wave=sin(phase+breeze*1.637+p.x*.537+p.z*.195);
		float fine=sin(p.x*3.47+p.y*1.1+p.z*1.816+breeze*3.11);
		float sway=(.038+.094*wet)*((1.-UV.y)*(.63+.29*low)+.73*smoothstep(.04,8.,h));
		// Hanging twigs start at the trunk, at U = 0. Match the sway
		// of the upper side of this branch at the same height.
		if(id>36.5)sway=(.058+.126*wet)*(1.-UV.y);
		else if(id>32.5)sway=(.038+.094*wet)*(.63*UV.x+.73*smoothstep(.04,8.,h));
		if(id< -7.5 || (id>28.5 && id<32.5)){
			// A needle fan and its supporting twig share a displacement.
			// The finer oscillation at the outer tips follows the trunk.
			sway=(.028+.071*wet)*smoothstep(.0,.723,h);
		}
		sway*=smoothstep(.012,.83,h);
		VERTEX.xz+=sway*vec2(wave+.24*fine,sin(wave*1.81+breeze)*.37);
	}
	canopy_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	tint=(vec3(.76,.792,.705)+vec3(seed.x*.33,seed.y*.247,(1.-seed.x)*.286));
	if(origin.x>1110.&&origin.z> -875.&&origin.z<1177.&&id>=.0){
		float island=smoothstep(.193,.631,seed.y)*.159;
		tint*=vec3(.692-island,.819-island,.795-island);
		if(id<8.)tint*=vec3(.917,1.04,.968);
		if(id>20.5&&id<32.5)tint*=vec3(.836,.94,.914);
		if(id>8.5&&id<9.5)tint*=vec3(.834,.954,1.04);
		float bluff=smoothstep(1514.,1796.,origin.x)*smoothstep(122.,216.,origin.z)*(1.-smoothstep(543.,706.,origin.z));
		if(id<28.5 && (id<3.51 || id>16.5)){
			float salt=.72+.412*seed.y;
			vec3 silver=vec3(.816,.627,.857)*salt;
			if(id>22.5 && id<23.5)silver*=.73;
			tint*=mix(vec3(1.),silver,bluff);
			if(id<3.51){
				// Cool fill in the hollows, warmer reflected light where low
				// branches extend over exposed stone on the outer slope.
				float saltwind=smoothstep(.021,.978,h+.097*seed.x);
				float summit=smoothstep(13.,33.,origin.y);
				vec3 tint_bush=mix(vec3(1.047,.995,.876),vec3(1.372,1.228,1.131),saltwind*summit);
				tint*=mix(vec3(1.),tint_bush,bluff);
			}
		}
	}
	tint*=pow(max(COLOR.rgb,vec3(.0001)),vec3(1.77));
	shade=mix(.512,1.,smoothstep(-.075,limit>350.?3.19:1.04,h));
	if((id>7.5&&id<11.5)||id>36.5) {
		// In the open, an entire bank yellows together; individual culms
		// still pick up different soil colour and trapped light.
		float dry=.5+.233*sin(origin.x*.664+origin.z*.578)+.21*cos(origin.x*.083-origin.z*.193);
		dry=smoothstep(.35,.91,dry+seed.x*.204);
		tint*=mix(vec3(.759,.947,.742),vec3(1.278,1.076,.819),dry);
		shade=mix(.221,1.035,smoothstep(-.097,id>40.5?.312:.493,h));
		tint*=1.24;
	}
	if(id>20.5 && id<32.5) {
		float flowers=smoothstep(.342,.952,h);
		tint*=vec3(1.+flowers*.116,.995,.962);
		shade=mix(.194,.947,smoothstep(.006,id>24.5?.517:.794,h));
		tint*=vec3(.928,.898,.786);
		if(id>28.5){
			float bleach=.28+.64*seed.y;
			float shell=smoothstep(.153,1.171,h+.347*length(VERTEX.xz));
			vec3 moss=mix(vec3(1.241,1.154,1.259),vec3(.864,.813,.878),seed.x);
			tint*=moss;
			if(abs(id-31.)<.5)tint*=vec3(1.035,.752,.996);
			if(id>31.5)tint*=vec3(.947,1.089,1.207)*(.591+bleach*.671);
			shade=mix(.117,1.071,shell*shell);
		}
		if(abs(id-24.)<.47) {
			float height_ratio=smoothstep(.18,.49,seed.y);
			VERTEX.y*=mix(.48,.91,height_ratio);
			tint*=.62+.294*height_ratio;
		}
	}
	frosting=.0;
	if(id>=0.&&origin.y>170.){
		float winter=frost_zone(origin);
		float grass=1.-smoothstep(.0,1.34,h);
		frosting=winter*(.21+.53*grass)*(.558+.412*seed.y);
		if((id>11.5 && id<15.5)||(id>32.5 && id<36.5))frosting*=.15;
		if(limit<164.)VERTEX.y-=winter*(.059+.098*seed.x);
	}
	if(invisible_leaf)VERTEX=vec3(.0);
	depth=d;
}
void fragment(){
	vec3 base=tint;
	float coverage=1.;
	float id=UV2.x;
	vec3 normal=normalize(canopy_normal);
	if(id>=0.){
		vec4 texel;
		if(id<15.5){
			vec2 uv=tile_base(floor(id+.5))+(.002+.996*UV)*.25;
			texel=texture(leaves,uv,-.37);
		}else if(id>36.5){
			float key=floor(id-36.5);
			vec2 local=(vec2(mod(key,4.),floor(key*.25))+clamp(UV,vec2(.004),vec2(.996)))*vec2(.25,.5);
			texel=texture(woodland,local,-.674);
		}else if(id>32.5){
			vec2 local=vec2(UV.x,(floor(id-32.5)+UV.y)*.25);
			texel=texture(spruce,local,-.557);
		}else if(id>28.5){
			float key=floor(id-28.5);
			vec2 local=(vec2(mod(key,2.),floor(key*.5))+clamp(UV,vec2(.004),vec2(.996)))*.5;
			texel=texture(needles,local,-.476);
		}else if(id>20.5){
			float key=floor(id-20.5);
			vec2 local=(vec2(mod(key,4.),floor(key*.25))+clamp(UV,vec2(.004),vec2(.996)))*vec2(.25,.5);
			texel=texture(saltbush,local,-.683);
		}else if(id>16.5){
			float key=floor(id-16.5);
			vec2 local=(vec2(mod(key,2.),floor(key*.5))+clamp(UV,vec2(.004),vec2(.996)))*.5;
			texel=texture(specimens,local,-.389);
		}else{
			texel=texture(frond,UV,-.51);
		}
		coverage=texel.a;
		base*=texel.rgb*mix(.806,.985,smoothstep(2.,11.,id));
		if(id>16.5 && id<18.5)base*=vec3(1.364,1.421,1.196);
		SPECULAR=.151;
		ROUGHNESS=.785-wet*.245;
		BACKLIGHT=base*vec3(.228,.304,.177);
		if(id>15.5 && id<16.5){
			// Sunlit pinnae transmit more light than leathery broad leaves.
			BACKLIGHT=base*vec3(.635,.694,.367);
			ROUGHNESS=.641-wet*.272;
		}
	}else if(id>-3.){
		vec2 uv=id< -1.5?UV:vec2(UV.x,UV.y)*vec2(.744,.553);
		float bark=id< -1.5?13.:12.;
		base*=tile_fetch(land_c,bark,uv).rgb;
		if(depth<43.){
			vec2 relief=tile_fetch(land_n,bark,uv).rg-.5;
			vec3 lateral=cross(normal,vec3(.0,1.,.0));
			vec3 upward=cross(lateral,normal);
			normal=normalize(normal+(.683*(1.-smoothstep(24.,43.,depth)))*(lateral*relief.x+upward*relief.y));
		}
		SPECULAR=.118;
		ROUGHNESS=.917-.24*wet;
	}else{
		SPECULAR=.19;
		base*=1.374;
		ROUGHNESS=.76-.18*wet;
	}
	if(leaf_gate<.99995){
		// Complementary screen samples. No translucent pass or changing
		// fragment order, and neither representation owns the same ray.
		// A stable, toroidally distributed ordering avoids diagonal bands
		// where a crown crosses a bright sky. A half-step keeps both
		// end values strictly inside (0,1).
		float mask=textureLod(blue_rank,FRAGCOORD.xy*(1./128.),0.).r*(255./256.)+.5/256.;
		// Follow the temporal jitter in four phases. A non-jittered
		// perspective view has zero phase. Both levels keep exactly
		// the same threshold for each pixel, even in a still photo.
		#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
			float phase=floor(PROJECTION_MATRIX[2].x*VIEWPORT_SIZE.x*2.);
			mask=fract(mask+phase*.25);
		#endif
		if((leaf_gate>=0. && mask>=leaf_gate)||(leaf_gate<0. && mask< -1.-leaf_gate))coverage=.0;
	}
	ALPHA=coverage;
	ALPHA_SCISSOR_THRESHOLD=mix(.396,.295,smoothstep(23.,123.,depth));
	if(id>7.5&&id<11.5)ALPHA_SCISSOR_THRESHOLD=.304;
	if(id>36.5){
		ALPHA_SCISSOR_THRESHOLD=mix(.374,.223,smoothstep(8.,36.,depth));
		base*=vec3(1.274,1.242,1.176);
		if(abs(id-40.)<.46)base*=vec3(.785,.779,.727)*(.92-.347*smoothstep(.193,.674,base.r));
		BACKLIGHT=base*vec3(.513,.588,.369);
	}else if(id>32.5){
		ALPHA_SCISSOR_THRESHOLD=mix(.331,.245,smoothstep(8.,67.,depth));
		base*=vec3(.912,1.176,1.177);
	}else if(id>28.5){
		ALPHA_SCISSOR_THRESHOLD=mix(.312,.219,smoothstep(8.,34.,depth));
		base*=id<31.5?vec3(1.235,1.212,1.384):vec3(1.393,1.384,1.476);
	}else if(id>20.5) {
		base*=id<22.5?vec3(1.34,1.114,.918):vec3(1.376,1.239,1.14);
		ALPHA_SCISSOR_THRESHOLD=mix(.41,.288,smoothstep(7.,54.,depth));
	}else if(id>18.5) {
		base*=1.616;
		ALPHA_SCISSOR_THRESHOLD=.301;
	}
	// Interpolated canopy normals point towards the outside of each spray,
	// independent of which side of a leaflet happens to be visible.
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	if(frosting>.011) {
		float surface=smoothstep(.096,.522,normal.y+base.r*.216-.121*UV.y);
		base=mix(base,vec3(.598,.645,.692)*(.686+.612*base.r),surface*frosting);
	}
	ALBEDO=mix(base,vec3(dot(base,vec3(.263,.661,.076))),.126)*shade*(1.-wet*.225);
	AO=mix(.63,1.,shade);
	AO_LIGHT_AFFECT=.31;
}
