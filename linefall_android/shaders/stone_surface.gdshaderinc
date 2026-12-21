#include "res://shaders/margin.gdshaderinc"
uniform sampler2D ridge_c : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D ridge_n : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D talus_c : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D talus_n : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D ledge_c : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D ledge_n : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D basalt_c : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D deposits : filter_linear_mipmap,repeat_disable;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform float wet=0.;
uniform float reach=1.;
varying vec3 place;
varying vec3 tangent;
varying vec3 normal_world;
varying float mirror_axis;
varying float variant;
varying float warm;
varying float occluded;
varying float bedrock;
varying float wall;
#ifdef WEAR_SLOPE
varying vec3 seam_uv;
varying vec4 seam_tangent;
#endif
// The terrain is triangulated along the B--C diagonal. The right
// triangle's gradient provides the stone's distance to the actual bank.
uniform sampler2D rock_bed : repeat_disable, filter_nearest;
uniform bool grounded=false;
vec4 strata_plane(vec3 p){
	vec2 grid=clamp((p.xz+2000.)*.4,vec2(0.),vec2(1599.9998));
	ivec2 cell=ivec2(grid);
	vec2 uv=fract(grid);
	float a=texelFetch(rock_bed,cell,0).r;
	float b=texelFetch(rock_bed,cell+ivec2(1,0),0).r;
	float c=texelFetch(rock_bed,cell+ivec2(0,1),0).r;
	float e=texelFetch(rock_bed,cell+ivec2(1,1),0).r;
	float turn=a-b-c+e;
	vec2 incline=vec2(b-a,c-a);
	float t=uv.x+uv.y-1.;
	float top=a+dot(uv,incline)+max(t,0.)*turn;
	incline=(incline+turn*step(0.,t))*.4;
	vec3 up=normalize(vec3(-incline.x,1.,-incline.y));
	return vec4(up,up.y*(p.y-top));
}

void vertex(){
	float d=distance(CAMERA_POSITION_WORLD.xz,MODEL_MATRIX[3].xz);
#ifdef WEAR_SLOPE
	// Instances on the same streaming plot finish independently at
	// staggered distances. Leave time for one whole streaming interval
	// plus the length of the chase camera before replacing the batch.
	vec3 focus=MODEL_MATRIX[3].xyz;
	float phase=fract(dot(focus.xz,vec2(.33539,.7323)));
	float far_edge=reach*mix(111.,127.,phase);
	float t=smoothstep(far_edge*mix(.67,.781,phase),far_edge,d);
	VERTEX=mix(VERTEX,CUSTOM0.xyz,t);
	NORMAL=normalize(mix(NORMAL,CUSTOM1.xyz,t));
	seam_uv=vec3(CUSTOM1.w,CUSTOM2.w,t);
	seam_tangent.xyz=normalize(mat3(MODEL_MATRIX)*(CUSTOM2.xyz*2.-1.));
	seam_tangent.w=(1.-CUSTOM0.w*2.)*sign(determinant(mat3(MODEL_MATRIX)));
#endif
	float limit=UV2.y*reach;
	wall=grounded && (UV2.x>9.5 || UV2.x< -3.5 || abs(UV2.x)<.5)?1.:.0;
	if(limit>1.){
		vec3 toe=wall>.5?vec3(.0,-.572,-4.516):vec3(.0);
		VERTEX=mix(VERTEX,toe,smoothstep(.835*limit,limit,d));
	}
	bedrock=.0;
	if((UV2.x>.5 && UV2.x<7.5) || (UV2.x< -2.5 && UV2.x> -3.5)){
		vec3 root=MODEL_MATRIX[3].xyz;
		float scale_x=length(MODEL_MATRIX[0].xyz);
		float steep=length(textureLod(deposits,(root.xz+2001.25)/4002.5,.0).rg*2.-1.);
		float big=smoothstep(1.11,4.35,scale_x);
		bedrock=smoothstep(.213,.881,steep)*(.563+.437*big);
		float chip=fract(.6931*root.z+.571*root.x);
		float split=sin(VERTEX.x*3.23+chip*23.+VERTEX.z*2.176);
		float base=1.-smoothstep(-1.087,.664,VERTEX.y);
		VERTEX.y*=mix(1.,.594+.348*chip,big);
		VERTEX.y-=bedrock*(.259+.875*base-.162*split);
		VERTEX.xz*=1.+bedrock*(.154*split+.217*base);
		VERTEX.xz*=vec2(1.083-.271*chip,.84+.266*chip);
	}
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	tangent=normalize(mat3(MODEL_MATRIX)*(COLOR.rgb*2.-1.));
	mirror_axis=(1.-COLOR.a*2.)*sign(determinant(mat3(MODEL_MATRIX)));
	variant=fract(.3523*MODEL_MATRIX[3].x+.223*MODEL_MATRIX[3].z);
	warm=fract(.10897*MODEL_MATRIX[3].z-.23912*MODEL_MATRIX[3].x);
	occluded=UV2.x>.5 || (UV2.x< -2.5 && UV2.x> -3.5)?smoothstep(-.287,.753,VERTEX.y):1.;
	if(UV2.x>7.5)occluded=smoothstep(-.119,UV2.x>9.5?1.52:.23,VERTEX.y);
	if(wall>.5)occluded=.827+.173*occluded;
}
void fragment(){
	vec3 n=normalize(normal_world);
	vec4 nm;
	vec3 albedo;
	bool erratic=UV2.x>.5;
	float rock_type=UV2.x>3.5?UV2.x-4.:UV2.x;
	if(UV2.x>3.5){
		nm=texture(ridge_n,UV);
		albedo=texture(ridge_c,UV).rgb;
	}else if(erratic){
		nm=texture(talus_n,UV);
		albedo=texture(talus_c,UV).rgb;
	}else{
		nm=texture(ledge_n,UV);
		albedo=texture(ledge_c,UV).rgb;
	}
	vec2 stone_uv=vec2(dot(place.xz,vec2(.661,.749))+place.y*.131,place.y+dot(place.xz,vec2(-.236,.195)));
	vec3 wear=texture(fibres,stone_uv*.143).rgb;
	vec3 coarse=texture(basalt_c,stone_uv*.334).rgb;
	float arid=smoothstep(.0,538.,place.z-195.-.124*place.x)*smoothstep(.0,642.,135.-place.x);
	if(UV2.x<-.5){
		// The separate, unscanned back returns into the mountainside.
		vec3 w=pow(abs(n),vec3(3.));
		w/=max(.001,w.x+w.y+w.z);
		vec3 rockside=texture(basalt_c,vec2(place.z,-place.y)*.188).rgb*w.x+
				texture(basalt_c,vec2(place.x,-place.y)*.188).rgb*w.z+
				texture(basalt_c,place.xz*.2091).rgb*w.y;
		coarse=rockside;
		albedo=rockside*.871;
		nm=vec4(.5,.5,.882,.732);
		n=normalize(n+vec3(wear.rg-.5,wear.b-.5)*.216);
	}else{
		vec3 t=normalize(tangent-n*dot(n,tangent));
		vec3 b=normalize(cross(n,t))*sign(mirror_axis);
		vec2 m=(nm.rg*2.-1.)*(erratic?(UV2.x>3.5?.945:1.18):1.04);
		vec3 bump=t*m.x+b*m.y;
#ifdef WEAR_SLOPE
		if(seam_uv.z>.0001){
			vec4 natural;
			vec3 tint;
			if(UV2.x>3.5){
				natural=texture(ridge_n,seam_uv.xy);
				tint=texture(ridge_c,seam_uv.xy).rgb;
			}else{
				natural=texture(ledge_n,seam_uv.xy);
				tint=texture(ledge_c,seam_uv.xy).rgb;
			}
			vec3 target_t=normalize(seam_tangent.xyz-n*dot(n,seam_tangent.xyz));
			vec3 target_b=normalize(cross(n,target_t))*sign(seam_tangent.w);
			vec2 relief=(natural.rg*2.-1.)*(UV2.x>3.5?.945:1.04);
			bump=mix(bump,target_t*relief.x+target_b*relief.y,seam_uv.z);
			albedo=mix(albedo,tint,seam_uv.z);
			nm=mix(nm,natural,seam_uv.z);
		}
#endif
		n=normalize(n+bump);
	}
	float iron=rock_type>1.5 && rock_type<2.5?1.:arid;
	float shore=smoothstep(1049.,1350.,place.x);
	float spray=shore*(1.-smoothstep(.443,3.54,place.y+.877*wear.g));
	float glaze=smoothstep(.195,.831,wet);
	float weight=mix(.036,.612,warm);
	float mono=dot(albedo,vec3(.267,.653,.080));
	vec3 neutral=mix(vec3(mono)*vec3(.942,.992,1.01),albedo,weight);
	vec3 sienna=mix(albedo*vec3(1.397,1.074,.909),albedo*vec3(.897,.643,.478),warm);
	vec3 rock=mix(neutral,sienna,iron);
	if(UV2.x>3.5){
		// Blend the iron deposits with the surrounding mineral palette.
		float brightness=dot(rock,vec3(.252,.673,.075));
		float rust=mix(.381,.556,smoothstep(.327,.583,wear.g));
		vec3 foundation=mix(vec3(.981,1.005,1.018),vec3(1.165,.957,.776),iron)*brightness;
		rock=mix(rock,foundation,rust);
		rock*=UV2.x>9.5?.817:.842;
	}
	vec3 lichen=vec3(.471,.639,.349)*rock+vec3(.0051,.0074,.0042);
	float green=clamp(.188+.237*shore-.852*iron,.0,1.);
	rock=mix(rock,lichen,smoothstep(.368,.813,n.y+.78*(wear.r-.401))*green);
	rock*=clamp(.684+coarse*2.15+.364*wear.g,vec3(.641),vec3(1.626));
	rock*=(.565+.491*variant)*(.394+.606*occluded);
	if(bedrock>.005){
		float seams=sin(.954*place.y+.056*place.x+.042*place.z+wear.b*.982);
		vec3 tone=mix(vec3(.79,.837,.907),vec3(1.736,.951,.571),iron);
		vec3 local=coarse*tone*(.837+.185*seams+.323*(wear.b-.5));
		rock=mix(rock,local,bedrock*.548)*(.983-.203*bedrock);
	}
	if(shore>.01 && !erratic){
		// Rust-stained salt seams follow height and wind. Deep fissures
		// carry water, while broken edges collect scrub and pale lichen.
		vec3 v=texture(fibres,stone_uv*.0237+wear.gb*.057).rgb;
		float runoff=texture(fibres,vec2(stone_uv.x,place.y*.181)*.121+wear.rb*.021).r;
		float damp=smoothstep(.327,.782,.415*runoff+.611*v.r+.192*(.481-wear.g));
		float bush=smoothstep(.371,.74,v.g*.483+v.r*.194+wear.g*.307+n.y*.259);
		vec3 mineral=clamp(coarse*vec3(3.21,3.396,3.87),vec3(.11),vec3(.969));
		vec3 cliff=rock*mix(vec3(.755,.727,.714),mineral,.493)*(.859+.417*wear.b);
		cliff=mix(cliff,cliff*vec3(.41,.462,.488),damp);
		cliff=mix(cliff,cliff*vec3(.282,.456,.279)+vec3(.002,.004,.002),bush*.657);
		float edge=smoothstep(.231,.772,wear.g*.586+v.b*.244+v.r*.17)*(.48+.467*nm.a);
		float stain=smoothstep(.278,.674,.367*runoff+.483*v.g+.15*n.y);
		cliff*=mix(vec3(.443,.531,.503),vec3(2.139,1.89,1.566),edge)*(.692+.724*stain);
		cliff=mix(cliff,vec3(.012,.017,.007)+.173*cliff,bush*stain*.522);
		cliff=mix(cliff,cliff*vec3(1.194,.936,.745),smoothstep(.462,.721,v.b)*.56);
		// Weathering through the softer horizontal beds leaves
		// thin, slanted seams of lighter stone on exposed faces.
		float metre=place.y-.313*place.x+.214*place.z;
		float line=metre*2.761+v.g*2.57+wear.r*.654;
		float layers=1.-smoothstep(.007,.088,abs(fract(line)-.5));
		float mineral_band=layers*smoothstep(.367,.711,v.b*.484+wear.g*.516);
		float grain=smoothstep(.317,.716,.375*wear.b+.315*wear.r+.31*v.b);
		float colour=dot(cliff,vec3(.263,.66,.077));
		vec3 slate=vec3(1.038,1.022,.991)*colour;
		cliff=mix(cliff,slate,.507);
		cliff*=.886+.211*grain+mineral_band*.439;
		cliff+=vec3(.019,.017,.012)*edge*mineral_band;
		rock=mix(rock,cliff,shore*.931);
	}
	float seat=1.;
	if(grounded){
		vec4 floor_plane=strata_plane(place);
		float air=max(floor_plane.w,.0);
		float span=wall>.5?1.812:(UV2.x>7.5?.163:.638);
		float edge=1.-smoothstep(.0,span*(.594+.857*wear.r),air);
		float skirt=1.-smoothstep(.0,.287*span,air);
		seat=1.-.247*edge-.336*skirt;
		if(wall>.5){
			// A common direction of bedding ties the photographed seams
			// to the veining, scree and iron oxide of the surrounding bank.
			vec3 grit=coarse*mix(vec3(.924,.921,.891),vec3(1.621,.941,.758),iron);
			vec3 stone=rock;
			float beds=place.y+.032*place.x-.063*place.z+2.436*texture(fibres,place.xz*.00463).g;
			vec3 bedding_mask=texture(fibres,vec2(place.x+place.z*.714,beds)*.049).rgb;
			float split=smoothstep(.313,.636,bedding_mask.r+.216*(wear.g-.5));
			stone*=mix(.67,1.18,split);
			stone=mix(stone,grit,.064+.338*edge+.166*(1.-split));
			rock=stone;
		}
		float ground_norm=skirt*(.23+.257*edge)*max(.0,dot(n,floor_plane.xyz));
		n=normalize(mix(n,floor_plane.xyz,ground_norm));
	}
	rock*=1.-.276*wet-.428*spray;
	float frost=max(frost_zone(place),float(rock_type>2.5 && rock_type<4.5)*smoothstep(153.,221.,place.y));
	float snow=frost*smoothstep(.203,.623,n.y+.531*(wear.g-.501));
	if(snow>.007)rock=mix(rock,snowdrift(place.xz,wear.g),snow);
	ALBEDO=rock*mix(seat,1.,snow*.483);
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	AO=(nm.a*.811+.189)*(.381+.619*seat);
	AO_LIGHT_AFFECT=.505;
	ROUGHNESS=mix(clamp(.24+nm.b*.657-.19*glaze-.374*spray,.19,.914),.818,snow);
	SPECULAR=.172+.081*wet;
}
