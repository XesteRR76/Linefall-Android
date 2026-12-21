shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/margin.gdshaderinc"
#include "res://shaders/brushwood.gdshaderinc"
uniform sampler2D deposits : filter_linear_mipmap,repeat_disable;
uniform sampler2D verges : filter_linear_mipmap,repeat_disable,hint_default_black;
uniform sampler2D shelter : filter_linear_mipmap,repeat_disable,hint_default_white;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform sampler2D land_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://shaders/courts.gdshaderinc"
uniform sampler2D basalt_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D basalt_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lots : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D littoral : filter_linear_mipmap,repeat_disable;
uniform float wet=0.;
uniform vec4 pool_plane=vec4(0.,1.,0.,0.);
uniform float precipitation=0.;
uniform float far_land=0.;
varying vec3 place;
varying vec4 biomes;
varying vec3 world_n;
void vertex() {
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	vec2 p=place.xz;
	float alpine=smoothstep(0.,805.,-p.y+170.-.18*p.x)*smoothstep(0.,801.,366.-p.x);
	float arid=smoothstep(0.,538.,p.y-195.-.124*p.x)*smoothstep(0.,642.,135.-p.x);
	float coast=smoothstep(889.,1462.,p.x);
	float ice=frost_zone(place);
	biomes=vec4(alpine,arid,coast,ice);
}
void fragment(){
	// Reflection camera is the only one with mask 128 | 8 | 2.
	if(CAMERA_VISIBLE_LAYERS==uint(138) && dot(pool_plane,vec4(place,1.))<.153)discard;
	vec3 n=normalize(world_n);
	float d=distance(CAMERA_POSITION_WORLD,place);
	vec2 p=place.xz;
	vec2 map_uv=(p+vec2(2001.25))/4002.5;
	vec4 vicinity=texture(littoral,map_uv);
	vec4 geology=texture(deposits,map_uv);
	float steep=1.-abs(n.y);
	// The derivative of the visible face catches a sharp road cut even
	// when its smoothed vertices belong to a shallow upper terrace.
	vec3 face_normal=abs(normalize(cross(dFdx(place),dFdy(place))));
	steep=mix(steep,max(steep,1.-face_normal.y),.412);
	vec3 a=texture(fibres,p*.00496).rgb;
	vec3 b=texture(fibres,p*.026).rgb;
	vec3 micro=texture(fibres,p*.248).rgb;
	float m=a.r*.47+a.b*.286+b.g*.244;
	float moss=1.-smoothstep(.31,.52,a.r*.51+b.r*.33+micro.r*.16);
	float beach=1.-smoothstep(2.4,6.6,place.y+(m-.5)*8.71);
	float stony=smoothstep(.094,.379,steep+(m-.5)*.51+.067*biomes.x+.051*biomes.z);
	float arid=biomes.y;
	vec3 col=vec3(0.);
	vec3 bump=vec3(0.);
	float rough=.892;
	// Stony macrotint from a 90 m survey varies separately from metre-scale ground.
	vec3 aerial=tile_fetch(land_c,3.,p*.0112).rgb;
	vec3 dry=tile_fetch(land_c,0.,p*.231).rgb;
	vec3 leafy=tile_fetch(land_c,1.,p*.413).rgb;
	float fall=smoothstep(.18,.72,m+.14*biomes.x-.22*biomes.z+.296*moss);
	vec3 green=mix(dry,leafy,fall);
	green*=mix(vec3(1.266,1.047,.816),vec3(.495,.678,.62),smoothstep(.258,.735,m+.165*biomes.x));
	green*=mix(vec3(1.),vec3(.674,.724,.789),biomes.z);
	col=mix(green,green*(.52+3.46*aerial),.68);
	float scree=sat1(arid+beach+.53*biomes.x*(1.-fall));
	if(scree>.01) {
		vec3 rock=tile_fetch(land_c,7.,p*.31).rgb;
		vec3 ochre=tile_fetch(land_c,8.,p*.134).rgb;
		vec3 sand=tile_fetch(land_c,9.,p*.289).rgb;
		vec3 soil=mix(rock,ochre*vec3(1.266,.957,.784),arid*(.41+.51*a.r));
		col=mix(col,mix(soil,sand,beach),scree);
	}
	float nearby=1.-smoothstep(63.,147.,d);
	if(d<147.){
		vec4 detail=tile_fetch(land_n,1.,p*.413);
		bump.xz+=(detail.rg-vec2(.5))*nearby*.811;
		col*=.838+.352*micro.g;
	}
	if(geology.b>.071&&d<506.){
		float fan=smoothstep(.117,.817,geology.b+.469*(micro.g-.5)+.37*(b.r-.5))*
			(1.-smoothstep(329.,506.,d));
		vec3 fragments=tile_fetch(land_c,7.,p*.426).rgb;
		vec3 rubble=tile_fetch(land_c,3.,p*.183).rgb;
		vec3 debris=mix(fragments,rubble,.512+.469*(b.g-.5));
		debris*=mix(vec3(.836,.843,.821),vec3(1.619,.915,.604),arid);
		col=mix(col,debris,fan*.884);
		stony=max(stony,.77*fan*smoothstep(.071,.369,steep));
		bump.xz+=fan*(micro.rg-.5)*.428;
	}
	if(stony>.016){
		// Side projections prevent the texture from stretching on vertical cuts.
		vec3 weights=pow(mix(abs(n),face_normal,.316),vec3(4.));
		weights/=max(.001,weights.x+weights.y+weights.z);
		vec2 side=vec2(place.z,-place.y)*.18;
		vec2 face=vec2(place.x,-place.y)*.18;
		vec2 top=p*.23;
		vec3 cliff=texture(basalt_c,side).rgb*weights.x+texture(basalt_c,face).rgb*weights.z+texture(basalt_c,top).rgb*weights.y;
		float bedding=place.y+.032*place.x-.063*place.z+2.436*texture(fibres,p*.00463).g;
		float beds=mix(.84,1.173,smoothstep(.328,.736,texture(fibres,vec2(.0013*place.x,.043*bedding)).g));
		float index=arid>.485?6.:5.;
		vec2 layer=vec2(place.z,-bedding)*.081;
		vec2 grain=vec2(place.x,-bedding)*.081;
		vec3 slabs=tile_fetch(land_c,index,layer).rgb*weights.x+
			tile_fetch(land_c,index,grain).rgb*weights.z+
			tile_fetch(land_c,index,p*.103).rgb*weights.y;
		vec3 warm=cliff*vec3(2.07,1.066,.706);
		cliff=mix(cliff,warm,arid);
		float ledge=.161+smoothstep(.248,.814,m)*.369;
		cliff=mix(cliff,slabs,ledge+arid*.147);
		cliff*=mix(.823,1.256,texture(fibres,vec2(place.x+place.z*.714,bedding)*.049).r);
		cliff*=mix(.93,beds,arid);
		vec2 rx=texture(basalt_n,side).rg-.5;
		vec2 rz=texture(basalt_n,face).rg-.5;
		vec3 rock_norm=vec3(rz.x,rz.y,0.)*weights.z+vec3(0.,rx.y,rx.x)*weights.x;
		bump=mix(bump,rock_norm*1.18,stony);
		col=mix(col,cliff,stony);
		rough=mix(rough,.76,stony);
	}
	// Wheel-compacted margins continue onto the actual height field.
	float margin_level=0.;
	if(d<234.){
		vec3 clearance=texture(verges,p/4000.+.5).rgb;
		float road=max(clearance.r,clearance.g);
		float noise=.122*(a.r-.5)+.185*(micro.b-.5)+.217*(b.g-.5);
		float fade=1.-smoothstep(152.,234.,d);
		if(road>.029){
			float margin=smoothstep(.187,.512,road+noise)*fade;
			margin_level=margin;
			vec3 grit=grit_colour(p,step(clearance.r,clearance.g),micro.g);
			col=mix(col,grit,margin);
			bump.xz+=margin*(micro.rg-.5)*.436;
		}
		if(clearance.b>.16){
			float gravel=smoothstep(.336,.666,clearance.b+noise)*fade;
			vec3 shoulder=tile_fetch(land_c,7.,p*.64).rgb;
			col=mix(col,shoulder*(.366+.473*micro.g),gravel*.726);
		}
	}
	vec3 lot=texture(lots,map_uv).rgb;
	if(max(lot.r,max(lot.g,lot.b))>.005) {
		col=mix(col,tile_fetch(land_c,7.,p*.373).rgb,smoothstep(.076,.782,lot.b+.198*(micro.r-.5)));
		col=mix(col,tile_fetch(land_c,8.,p*.224).rgb,smoothstep(.079,.79,lot.g+.137*(micro.g-.5)));
		col=mix(col,tile_fetch(land_c,10.,p*.173).rgb,smoothstep(.144,.64,lot.r+.078*(micro.b-.5)));
	}
	float open_sky=texture(shelter,p/4000.+.5).r;
	float snowline=max(biomes.w,geology.a*.691*smoothstep(151.,224.,place.y));
	float snow=smoothstep(.258,.721,snowline+(a.r-.52)*.831-steep*1.33+(micro.g-.5)*.247);
	float powder=precipitation*biomes.x*smoothstep(138.,198.,place.y);
	// Precipitation melts first near the slush line, on the exposed
	// shelf and below the forest canopy. Retain islands of dark rock,
	// grass and gravel in the transition instead of a uniform grey film.
	float drift=.524*(b.b-.5)+.582*(a.r-.5)+.419*(micro.g-.5);
	float settling=powder+.079+drift-.687*steep+.224*(open_sky-.711);
	snow=max(snow,smoothstep(.551,.824,settling)*smoothstep(.046,.362,powder));
	snow*=mix(.48+.52*open_sky,1.,smoothstep(.424,.869,snowline));
	if(snow>.007){
		vec3 snow_c=snowdrift(p,b.b);
		col=mix(col,snow_c,snow);
		if(nearby>.001){
			vec4 flake=strata(upland_n,.0,p*.219);
			bump.xz=mix(bump.xz,(flake.rg-.5)*.838,nearby*snow);
		}
		rough=mix(rough,.692,snow);
	}
	vec3 paving=court_floor(p,col);
	bump.xz=mix(bump.xz,paving.xy,paving.z);
	rough=mix(rough,.746,paving.z);
	float shade=mix(1.,vicinity.b*mix(.249,1.,open_sky),smoothstep(-5.,6.,place.y));
	// Cool volcanic stone in the sea cliffs catches moss below scrub.
	float bluff=biomes.z*smoothstep(-748.,-631.,p.y)*(1.-smoothstep(1004.,1253.,p.y));
	float lichen=bluff*smoothstep(.288,.619,.572*moss+.869*(1.-open_sky));
	col*=mix(vec3(1.),vec3(.503,.549,.606),bluff*stony);
	float exposed=smoothstep(.138,.485,steep);
	col=mix(col,green*vec3(.613,.802,.757),lichen*(.791-.671*exposed));
	shade=mix(shade,max(shade,.715),exposed*bluff);
	shade=mix(shade,max(shade,.522),exposed*(1.-bluff));
	shade=max(shade,snow*.546);
	shade=mix(shade,.443+.557*open_sky,margin_level);
	if(place.y>1. && p.x>1110.)shade*=mix(1.,leaf_litter(p),.692*(1.-exposed));
	if(place.y>1. && d<112.){
		float roots=stem_shade(p,d);
		// Darken the moist litter following actual clusters, preserving
		// high frequency variations in the grass and its own normal field.
		float layer=roots*(1.-snow*.379);
		float leaf=clamp(layer*(.899+.582*(micro.r-.5)+.284*(b.b-.5)),0.,1.);
		shade*=1.-.831*leaf;
		col*=mix(vec3(1.),vec3(.958,.812,.697),leaf);
	}
	float damp=max(wet*.69,vicinity.a)*(1.-snow);
	col*=.682+.291*b.r+.341*a.g;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*bump);
	ALBEDO=col*shade*(1.-.346*damp);
	AO=mix(.142,1.,shade);
	AO_LIGHT_AFFECT=.29;
	ROUGHNESS=rough-.348*damp;
	SPECULAR=.205+.195*damp;
}
