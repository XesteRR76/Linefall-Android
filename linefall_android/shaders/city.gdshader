shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/street_glass.gdshaderinc"
#include "res://shaders/paving_shadows.gdshaderinc"
uniform sampler2D shelter : filter_linear_mipmap,repeat_disable,hint_default_white;
// METRES for material repeat, normalized face UVs for signs and windows.
// The second UV set selects a finish and the local lighting or wear amount.
uniform sampler2D parish_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D parish_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D civic_names : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D parish_names : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D masonry_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D masonry_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lettering : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D blades : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D rooms : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D marquees : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_paint : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D tar_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tar_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ghost_ink : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D abandoned : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D fractures : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D midtown : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D numbers : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D shop_rooms : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float wet=0.;
uniform float night=0.;
uniform float clock_hour=12.;
varying vec3 world_p;
varying vec3 world_n;
varying vec2 id;
varying float altitude;
varying float frontage;

void vertex(){
	if(UV2.x>=320. && UV2.x<330.){
		// Patio legs only. The table top, seats and tableware stay
		// level. The normal follows the inverse transpose of the shear.
		UV2.x-=300.;
		if(VERTEX.y<.389){
			vec3 line=INSTANCE_CUSTOM.rgb;
			float lift=dot(vec3(VERTEX.xz,1.),line);
			float u=clamp((.389-VERTEX.y)/.305,.0,1.);
			float influence=u*u*(3.-2.*u);
			float stretch=1.-6.*u*(1.-u)*lift/.305;
			NORMAL.y/=max(.391,stretch);
			NORMAL.xz-=NORMAL.y*influence*line.xy;
			NORMAL=normalize(NORMAL);
			VERTEX.y+=influence*lift;
		}
	}
	if(UV2.x>184.5 && UV2.x<186.5){
		// Side zero faces local +Z. One revolution per hour or twelve.
		float theta=UV2.y*1.57079633;
		vec3 lateral=vec3(cos(theta),0.,-sin(theta));
		float dial=clock_hour*(UV2.x<185.5?6.28318531:.52359878);
		mat2 spin=mat2(vec2(cos(dial),-sin(dial)),vec2(sin(dial),cos(dial)));
		vec2 change=vec2(dot(VERTEX,lateral),VERTEX.y-12.784);
		change=spin*change-change;
		VERTEX+=lateral*change.x+vec3(0.,change.y,0.);
		vec2 turn=vec2(dot(NORMAL,lateral),NORMAL.y);
		turn=spin*turn-turn;
		NORMAL+=lateral*turn.x+vec3(0.,turn.y,0.);
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	id=fract(MODEL_MATRIX[3].xz*vec2(.27843,.19782));
	altitude=VERTEX.y;
	frontage=VERTEX.x;
}

vec2 repeat_scale(float key) {
	if(key<3.)return vec2(.691,.696);
	if(key<4.)return vec2(.353);
	if(key<7.)return vec2(.287);
	if(key<8.)return vec2(.442);
	if(key<9.)return vec2(.178,.152);
	if(key<10.)return vec2(.155,.163);
	if(key<11.)return vec2(.234);
	if(key<12.)return vec2(.354);
	if(key<14.)return vec2(.379);
	return vec2(.416);
}

// Four full 2k tiles. Use unclipped derivatives around wrap seams.
// Distant texels are integrated to a single average within their own tile.
vec4 village_maps(sampler2D source_map,float idx,vec2 coord){
	vec2 uv=vec2(mod(idx,2.),floor(idx*.5))*.5;
	vec2 dx=dFdx(coord)*.484375;
	vec2 dy=dFdy(coord)*.484375;
	vec4 detail=textureGrad(source_map,uv+(fract(coord)*.96875+.015625)*.5,
		clamp(dx,vec2(-.008),vec2(.008)),clamp(dy,vec2(-.008),vec2(.008)));
	float area=max(length(dx),length(dy));
	return mix(detail,textureLod(source_map,uv+vec2(.25),10.),smoothstep(.007,.062,area));
}
void fragment(){
	float key=floor(UV2.x+.5);
	bool storefront=(key>=120. && key<128.) || (key>=224. && key<240.);
	vec3 tint=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 base=tint;
	vec3 normal=normalize(world_n);
	vec3 u_axis=abs(normal.y)>.96?vec3(1.,0.,0.):normalize(cross(vec3(0.,1.,0.),normal));
	vec3 v_axis=cross(normal,u_axis);
	vec2 surface=(world_p.xz+world_p.y*vec2(.627,.866));
	vec4 grit=texture(fibres,surface*.196);
	vec4 dust=texture(fibres,surface*2.293);
	vec4 decay=texture(patina,vec2(dot(world_p,u_axis)*.241,-world_p.y*.155)+id);
	float edge=1.-smoothstep(-.16,.66,altitude);
	float age=decay.r*.43+decay.g*.34+grit.r*.38+dust.g*.18;
	float ao=COLOR.a;
	float rough=.746;
	float metal=0.;
	float spec=.361;
	vec3 lit=vec3(0.);
	vec2 bump=vec2(0.);
	if(key<16.) {
		vec2 uv=UV*repeat_scale(key)+id;
		vec3 sample_col=tile_fetch(masonry_c,key,uv).rgb;
		vec4 relief=tile_fetch(masonry_n,key,uv);
		ao*=relief.a;
		rough=mix(.457,.962,relief.b);
		bump=(relief.rg-.5)*1.57;
		float distress=clamp(UV2.y,0.,1.);
		float stain=smoothstep(.463,.776,age)*(.174+.602*distress);
		base*=sample_col*mix(.889,1.104,id.x);
		base*=mix(vec3(1.),vec3(.241,.249,.143),stain);
		if(key==10.||key==13.)metal=.415;
		if(key==11.||key>=14.){
			edge=0.;
			float standing=wet*smoothstep(.279,.701,grit.r*.62+grit.g*.26+dust.r*.12);
			rough=mix(rough,.092,standing);
			bump*=1.-standing*.557;
		}
	}else if(key<24.) {
		float slot=key-16.;
		// Inset display: the interior moves behind the glass as the
		// observer passes. The sill, metal dividers and mouldings are meshes.
		vec3 ray=mat3(INV_VIEW_MATRIX)*VIEW;
		vec2 offset=vec2(dot(-ray,u_axis),dot(ray,v_axis));
		vec2 cell=vec2(mod(slot,4.),floor(slot*.25));
		vec2 local=(UV-.5)*.827+.5+offset*.077;
		local.x=mix(local.x,1.-local.x,step(.531,id.x));
		vec3 interior=texture(rooms,(cell+clamp(local,vec2(.013),vec2(.987)))*vec2(.25,.5)).rgb;
		float occ=smoothstep(.0,.121,min(UV.y,1.-UV.y));
		occ*=smoothstep(.0,.071,min(UV.x,1.-UV.x));
		float glass=slot==6.?.536:.891;
		float reflection=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		float film=smoothstep(.437,.768,age);
		base=(vec3(.012,.017,.021)+film*(1.-glass)*vec3(.097,.076,.055))*tint;
		lit=interior*tint*mix(.412,1.,occ)*(.312+1.141*night*UV2.y)*(1.-reflection*.693);
		lit*=mix(vec3(.771,.887,.954),vec3(1.,.875,.677),id.y);
		base+=interior*.052;
		edge=0.;
		rough=.072+.116*film+(1.-glass)*.512;
		spec=.53;
		bump=(decay.rg-.5)*(.012+.031*wet);
	}else if(key==24.) {
		base*=.701+.312*grit.b+.172*dust.g;
		bump=(dust.rg-.5)*.086;
		rough=.571;
	}else if(key==25.){
		base*=.73+.43*grit.r;
		metal=.673;
		rough=.314+.29*decay.g;
	}else if(key==26.) {
		lit=base*(.058+night*UV2.y);
		rough=.181;
	}else if(key==27.) {
		float band=1.-smoothstep(.334,.442,abs(fract(UV.x*.5)-.5)*2.);
		base=mix(tint,vec3(.773,.683,.536),band*UV2.y);
		base*=.74+.263*dust.g+.207*grit.r;
		rough=.88;
	}else if(key==28.){
		rough=.602;
		base=mix(base,base*vec3(.471,.362,.283),smoothstep(.664,.891,age));
		bump=(dust.gr-.5)*.163;
	}else if(key==29.){
		// Side streets and small parking bays. Coordinates in UV are
		// signed metres from each driveway centre and the boulevard.
		vec2 chart=world_p.xz*.346;
		vec4 relief=texture(tar_n,chart);
		base*=texture(tar_c,chart).rgb*vec3(1.61,1.451,1.282)*(.674+.493*grit.b+.148*dust.g);
		bump=(relief.rg-.5)*1.458;
		rough=mix(.627,.898,relief.b);
		float side=abs(UV.x);
		float offset=(grit.r-.5)*.045;
		float line=1.-smoothstep(.067,.098,side+offset);
		line*=smoothstep(12.54,12.64,UV.y)*(1.-smoothstep(33.,33.1,UV.y));
		float stop=1.-smoothstep(.172,.201,abs(UV.y-11.61+offset));
		stop*=smoothstep(.06,.13,UV.x)*(1.-smoothstep(3.83,3.98,side));
		float rail=1.-smoothstep(.087,.113,abs(abs(UV.y-8.74+offset)-1.046));
		rail*=1.-smoothstep(4.68,4.91,side);
		float brush=smoothstep(.22,.543,.593*dust.r+.274*grit.b+.133*decay.g);
		base=mix(base,vec3(.62,.397,.121),line*brush*.61);
		base=mix(base,vec3(.694,.628,.529),max(stop,rail)*brush*.688);
		rough=mix(rough,.088,wet*smoothstep(.25,.65,grit.r));
		edge=0.;
	}else if(key==30.){
		vec2 r=(UV-.5)*2.;
		float lambert=1.-smoothstep(.48,1.,length(r));
		lit=tint*(4.345+night*1.481)*(.497+.503*lambert)*UV2.y;
		rough=.217;
		edge=.0;
	}else if(key==31.){
		base*=.736+.371*dust.r;
		base=mix(base,vec3(.552,.354,.178),smoothstep(.636,.761,age));
		metal=.28;
		rough=.463;
	}else if(key==189.){
		// Tool marks, worn colour variation and damp along the basal course.
		vec2 chart=vec2(dot(world_p.xz,vec2(.647,.542)),world_p.y*.819)+id;
		if(abs(normal.y)>.71)chart=world_p.xz*.766;
		vec3 rock=village_maps(parish_c,0.,chart).rgb;
		vec4 relief=village_maps(parish_n,0.,chart);
		base*=.15+.77*rock;
		float lime=smoothstep(.57,.819,dust.g*.277+grit.r*.342+decay.g*.381);
		base*=mix(vec3(1.),vec3(.541,.612,.47),lime);
		float moss=1.-smoothstep(.15,.43,altitude+.1*decay.g);
		base*=1.-.482*moss;
		rough=mix(.481,.798,relief.b);
		bump=(relief.rg-.5)*.972+(dust.rg-.5)*.127;
	}else if(key==187.){
		// Moving caustics and wind ripples in the two stone basins.
		vec2 drift=vec2(.284,.164)*TIME;
		vec2 uv=world_p.xz*.715;
		vec4 a=texture(fibres,uv*.981-drift*.359);
		vec4 b=texture(fibres,uv*1.237+drift*.476);
		vec2 flow=(a.rg+b.gr-1.);
		float pattern=(1.-smoothstep(.0,.036,length(flow)*.48));
		base*=.34+pattern*.48;
		bump=flow*.224;
		spec=.381;
		metal=.193;
		rough=.117;
		edge=0.;
	}else if(key==188.){
		vec4 bubbles=texture(fibres,vec2(surface.x*1.371,(world_p.y+TIME*2.369)*.834));
		bump=(bubbles.rg-.5)*.564;
		base*=.347+.527*bubbles.g;
		rough=.103;
		spec=.479;
		metal=.397;
	}else if(key==184.){
		// Non-repeating leaded glass. Four luminous petals and coloured
		// lozenges between them, bandlimited at street distance.
		vec2 glass_pt=(UV-.5)*vec2(4.,8.);
		vec2 cell=fract(glass_pt)-.5;
		vec2 idx=floor(glass_pt);
		float limit=max(.0004,min(.31,fwidth(glass_pt.y)*.45));
		float petal=length(abs(cell)-vec2(.169,.171));
		float lead=abs(petal-.177);
		lead=min(lead,.5-max(abs(cell.x),abs(cell.y)));
		lead=smoothstep(.011-limit,.024+limit,lead);
		float hue=fract(dot(idx,vec2(.283,.613))+UV2.y);
		vec3 piece=hue<.225?vec3(.52,.079,.062):hue<.48?vec3(.049,.247,.54):hue<.742?vec3(.158,.33,.239):vec3(.469,.231,.054);
		piece=mix(piece,vec3(.51,.28,.107),smoothstep(.247-limit,.257+limit,petal));
		piece*=mix(.053,1.,lead);
		base=piece*.232;
		lit=piece*(.041+night*1.271);
		rough=.217;
	}else if(key==185. || key==186.){
		rough=.52;
	}else if(key==222. || key==223. || (key>=240. && key<280.)){
		float side=key-222.;
		float group=step(365.,world_p.z);
		float board=key>=240.?key-240.:mod(floor(3.999*id.x)+side,4.)+4.*group;
		vec2 tile=board<4.?vec2(4.+mod(board,2.),floor(.5*board)):vec2(mod(board-4.,6.),2.+floor((board-4.)/6.));
		vec2 uv=tile+.007+UV*.986;
		base*=texture(numbers,uv/vec2(6.,8.)).rgb*(.84+.36*grit.b);
		bump=(dust.rg-.5)*.117;
		rough=.783;
	}else if((key>=168. && key<184.) || (key>=190. && key<222.)){
		bool civic=key>=190.;
		float slot=key-(civic?190.:168.);
		vec2 uv=vec2(mod(slot,4.),floor(slot*.25));
		vec2 signs=(uv+vec2(.009,.027)+UV*vec2(.982,.946))*.25;
		vec3 painted=civic?texture(civic_names,signs*vec2(1.,.5)).rgb:texture(parish_names,signs).rgb;
		base*=painted*(.846+.319*grit.b);
		bump=(dust.rg-.5)*.069;
		rough=.412+grit.r*.375;
		lit=base*(.035+UV2.y*night);
	}else if(key>=161. && key<=167.){
		// Local limestone, flecked limewash, lichen-stained clay slate
		// and waxed chestnut. Keep the stone courses level across reveals.
		bool tile=key==163.;
		bool wood=key==164.;
		bool bare=key==162. || key==167.;
		vec2 chart=vec2(dot(world_p,u_axis),-world_p.y);
		vec2 uv=chart*(bare?vec2(.327,.385):vec2(.416,.384))+id;
		float idx=1.;
		if(tile){
			idx=2.;
			uv=UV*vec2(.302,.258)+id;
		}else if(wood){
			idx=3.;
			uv=UV.yx*vec2(.606,.977)+id+grit.gb*.005;
		}
		vec3 colour=village_maps(parish_c,idx,uv).rgb;
		vec4 material=village_maps(parish_n,idx,uv);
		float tone=dot(colour,vec3(.269,.598,.133));
		float marks=smoothstep(.637,.862,age);
		if(tile){
			float moss=smoothstep(.59,.77,grit.r*.523+decay.r*.29+dust.g*.16);
			base*=colour*1.013*mix(vec3(1.),vec3(.477,.586,.337),moss);
			bump=(material.rg-.5)*1.828;
			rough=mix(.394,.892,material.b);
		}else if(wood){
			base*=mix(colour*vec3(3.21,4.271,5.88),vec3(.853),.247);
			base*=1.-marks*.417;
			bump=(material.gr-.5)*.98;
			rough=mix(.321,.848,material.b);
		}else{
			vec2 dry=chart*.277+grit.rg*.039+id;
			vec3 fissure=village_maps(parish_c,0.,dry).rgb;
			vec4 cracks=village_maps(parish_n,0.,dry);
			float patina_weight=clamp(.304*grit.r+.417*decay.g+.423*grit.b+.07*dust.g,.0,1.);
			float fiss=smoothstep(.565,.822,patina_weight);
			if(bare){
				vec2 st=chart*vec2(.378,.427)+id;
				vec3 stones=tile_fetch(masonry_c,3.,st).rgb;
				vec4 var_n=tile_fetch(masonry_n,3.,st);
				float mortar=smoothstep(.536,.819,patina_weight+.119*(grit.g-.5))*(key==167.?.923:.273);
				base*=mix(stones*1.227,colour,mortar);
				material=mix(var_n,material,mortar);
				bump=(material.rg-.5)*1.826;
			}else{
				float wear=key==161.?.672:.352;
				vec3 wall=mix(vec3(tone),colour,.341)*1.159+.328;
				wall=mix(wall,fissure*1.613,fiss*wear*.551);
				base*=wall*(.873+.206*grit.g+.065*dust.r);
				bump=(material.rg-.5)*.903+(cracks.rg-.5)*(.165+fiss*.591);
				if(key==166.)base*=.63+.341*grit.b;
			}
			base*=1.-.202*marks;
			bump+=(dust.rg-.5)*.081;
			rough=.799+.125*material.b;
		}
		ao*=material.a;
	}else if(key==281.){
		// Fused paint on cast municipal fittings. The scuff band is
		// stronger at the feet and around upturned rolled edges.
		vec2 chart=vec2(dot(world_p,u_axis),-world_p.y)+world_p.zx*.253;
		vec4 steel=texture(patina,chart*1.987);
		vec4 chips=texture(fibres,chart*5.218);
		float low=1.-smoothstep(.078,.352,altitude);
		float exposed=smoothstep(.587,.763,steel.b*.412+chips.r*.428+.16*grit.b+.084*low+.03*normal.y);
		float copper=smoothstep(.389,.689,.613*steel.g+.387*chips.g);
		vec3 oxide=mix(vec3(.132,.049,.016),vec3(.367,.306,.237),copper);
		base=mix(tint*(.741+.488*steel.r+.123*grit.b),oxide,exposed*(.348+.519*low));
		base=mix(base,vec3(.118,.095,.073),low*dust.g*.413);
		rough=mix(.316+.246*steel.b,.737,exposed);
		spec=.432;
		metal=.124+.656*exposed*copper;
		bump=(chips.rg-.5)*(.076+.21*exposed);
		edge=low;
	}else if(key==280.){
		// Clinker strip. Headers at the edges lock in two staggered
		// running courses. Preserve true metre spacing through road bends.
		float side=step(4.,UV2.y);
		float angle=UV2.y-8.*side;
		u_axis=vec3(cos(angle),0.,sin(angle));
		v_axis=normalize(cross(normal,u_axis))*(1.-2.*side);
		bool stretch=UV.y>=.2 && UV.y<.4;
		vec2 stride=stretch?vec2(.2,.1):vec2(.1,.2);
		vec2 cell=UV/stride;
		if(stretch)cell.x+=.5*mod(floor(cell.y),2.);
		vec2 footprint=max(fwidth(UV),vec2(.0001));
		float extent=max(footprint.x,footprint.y);
		float detail=1.-smoothstep(.028,.113,extent);
		vec2 brick=floor(cell);
		float change=fract(dot(brick,vec2(.34674,.5132))+grit.r*.074+id.x);
		float nick=smoothstep(.57,.823,.317*grit.b+.683*dust.g);
		vec2 towards=fract(cell)-.5;
		vec2 limit=(.5-abs(towards))*stride;
		float roundness=.0035+.0072*nick;
		vec2 core=min(vec2(.0),limit-roundness);
		float d=min(limit.x,limit.y)-.0024;
		d=mix(d,roundness-length(core)-.0024,step(min(limit.x,limit.y),roundness));
		float width=min(.017,.00075+.371*extent);
		float joint=mix(.072,1.-smoothstep(-width,width,d),detail);
		float bevel=(1.-smoothstep(.0001,.0065+width,d))*(1.-joint)*detail;
		vec2 slope=sign(towards)*max(vec2(0.),1.-limit/.012);
		vec3 hue=mix(vec3(.673,.721,.759),vec3(1.197,1.128,1.079),mix(.5,change,detail));
		vec3 pigment=tint*hue*(.548+.29*grit.b+.24*dust.g+.166*grit.g);
		pigment=mix(pigment,vec3(.454,.296,.203),.37*nick+.11*decay.g);
		base=mix(pigment,vec3(.258,.197,.132),joint);
		float damp=wet*smoothstep(.237,.779,.477*grit.r+.523*dust.g);
		ao*=1.-.497*joint-.089*bevel;
		edge=0.;
		rough=mix(.765+.15*joint,.196,damp);
		bump=(slope*.61*bevel+(dust.rg-.5)*.216)*(1.-.615*damp);
	}else if(key==118. || key==119.){
		// 16 brick courses in just over 1.25 m. Use world metres for the
		// elevations so mortar joints line up past the window reveals.
		vec2 chart=vec2(dot(world_p,u_axis),-world_p.y);
		float finish=mod(floor(UV2.y+.5),2.);
		bool red=key==118.;
		float index=red ? finish : 4.+2.*finish;
		vec2 uv=chart*(red ? vec2(.788,.794) : vec2(.309,.284))+id;
		vec3 sample_col=tile_fetch(masonry_c,index,uv).rgb;
		vec4 relief=tile_fetch(masonry_n,index,uv);
		float luma=dot(sample_col,vec3(.269,.597,.134));
		float leach=smoothstep(.587,.858,age*.667+grit.r*.436);
		float lime=smoothstep(.429,.685,.21*decay.g+.61*grit.b+.146*grit.r);
		float baked=smoothstep(.742,.977,age);
		if(red){
			// Hand-fired red, biscuit and dark hard-burnt faces share
			// natural variations in the colour of the lime mortar.
			base*=mix(sample_col,vec3(luma),.073+lime*.13);
			base*=mix(vec3(1.671,1.379,1.286),vec3(1.724,1.443,1.387),finish);
			base*=.876+grit.r*.31;
			base=mix(base,vec3(luma*1.52),lime*.156+leach*.167);
		}else{
			vec3 pigment=mix(vec3(luma),sample_col,.46);
			base*=vec3(.302)+pigment*1.511;
			base*=.907+.173*grit.r;
			base=mix(base,sample_col*vec3(.724,.678,.62),.041+.26*baked);
		}
		base*=1.-leach*.19;
		ao*=relief.a;
		rough=mix(.538,.924,relief.b);
		bump=(relief.rg-.5)*(red?1.016:1.291)+(dust.rg-.5)*.043;
	}else if(storefront){
		// The sales floor has one continuous panoramic backing across all
		// panes. Refraction through glass keeps the sightline bounded as
		// the view passes almost parallel to the façade.
		float width=max(1.,(UV2.x-key)*64.);
		float room_index=key-(key>=224.?216.:120.);
		vec3 ray=mat3(INV_VIEW_MATRIX)*VIEW;
		float face=clamp(dot(NORMAL,VIEW),0.,1.);
		vec2 angle=vec2(-dot(ray,u_axis),dot(ray,v_axis));
		float shift=.965*inversesqrt(.536+.464*face*face);
		// Glass and door panes share their original shop coordinates,
		// even on a pair of houses joined into one mesh. Preserve the
		// orientation of workshop lettering and clock faces.
		vec2 chart=(vec2(UV2.y,1.749-altitude)+angle*shift)/vec2(width+2.03,3.073)+.5;
		if(id.x>.541 && room_index<12.)chart.x=1.-chart.x;
		chart=clamp(chart,vec2(.003,.019),vec2(.997,.98));
		vec2 box=vec2(floor(room_index/12.),mod(room_index,12.));
		vec2 paper=(box+mix(vec2(.009,.018),vec2(.991,.982),chart))/vec2(2.,12.);
		vec3 room=texture(shop_rooms,paper).rgb;
		float edge_shade=smoothstep(.0,.087,min(UV.y,1.-UV.y));
		edge_shade*=smoothstep(.0,.062,min(UV.x,1.-UV.x));
		float spec_mix=pow(1.-face,2.1);
		float coat=smoothstep(.471,.747,.371*age+.359*decay.r+.267*grit.g);
		float lamp=dot(room,vec3(.238,.691,.071));
		base=(vec3(.009,.013,.014)+coat*vec3(.021,.017,.013))*tint+room*.079;
		lit=room*tint*(.641+(.875+1.714*lamp)*night);
		lit*=mix(.54,1.,edge_shade)*(1.-spec_mix*.61);
		lit*=mix(vec3(.884,.927,.949),vec3(1.,.945,.794),id.y);
		rough=.067+.171*coat;
		spec=.402;
		edge=.0;
		bump=(decay.rg-.5)*(.012+.031*wet);
	}else if(key>=128. && key<=160.){
		bool ouvert=key==156. && world_p.z>365.;
		bool small=key>159.5 || ouvert;
		float idx=ouvert?31.:(small ? floor(UV2.y+.5) : key-128.);
		vec2 cells=small ? vec2(8.,4.) : vec2(4.,8.);
		vec2 cell=vec2(mod(idx,cells.x),floor(idx/cells.x));
		vec2 uv=(cell+vec2(.005,.011)+UV*vec2(.99,.978))/cells;
		vec3 ink=small?texture(numbers,uv*vec2(.66666667,.25)).rgb:texture(midtown,uv).rgb;
		float rub=smoothstep(.636,.813,age);
		base*=ink*(.929+.159*grit.b);
		base=mix(base,base*vec3(.427,.351,.269),rub*.516);
		lit=base*(small?.013:(.018+UV2.y*night));
		metal=small?.678:.154;
		rough=.307+.342*decay.g;
		bump=(dust.rg-.5)*.069;
	}else if(key==116.){
		// Thin fractured flags. Dark silt follows the grain of the slab
		// while a fairly still surface of water sits over sunken patches.
		vec2 chart=UV*.391+id;
		vec3 rock=tile_fetch(masonry_c,14.,chart).rgb;
		vec4 relief=tile_fetch(masonry_n,14.,chart);
		vec4 micro=texture(fibres,world_p.xz*.513);
		float moss=smoothstep(.469,.708,micro.b*.663+grit.r*.319+.067*UV2.y);
		float puddle=smoothstep(.418,.54,.474*micro.g+.389*grit.b+.124*dust.g+.062*UV2.y)*wet;
		base=tint*rock*mix(vec3(.919,.876,.744),vec3(.439,.516,.229),moss);
		base*=.732+.286*relief.a;
		ao*=relief.a;
		rough=mix(.851,.091,puddle);
		bump=(relief.rg-.5)*(1.33-1.177*puddle);
		edge=0.;
	}else if(key==117.){
		// Wet leaf blades, central rib and paired veins.
		float main=1.-smoothstep(.0,.049,abs(UV.y-.5));
		float side=1.-smoothstep(.0,.109,abs(fract(UV.x*6.-abs(UV.y-.5)*2.)-.5));
		base=tint*(.768+.129*dust.a+.315*main+.109*side);
		rough=.579-.236*wet+.08*grit.g;
		bump=(dust.rg-.5)*.136;
		edge=.0;
	}else if(key==115.) {
		// Historically soft red bricks with soot along the parapet and
		// darker mortar in the recesses of the hand-laid courses.
		float which=mod(floor(UV2.y+.5),2.);
		vec2 uv=UV*vec2(.61,.569)+id;
		vec3 clay=tile_fetch(masonry_c,which,uv).rgb;
		vec4 relief=tile_fetch(masonry_n,which,uv);
		ao*=relief.a;
		float trickle=smoothstep(.417,.816,age);
		// Soot and a thin film left by the years soften the colour
		// difference between the fired edge and the unglazed centre.
		vec3 brick=mix(clay,vec3(dot(clay,vec3(.27,.586,.144))),.466);
		brick=mix(brick,vec3(.231,.134,.091)*(.767+grit.r*.381),.251);
		base*=brick*vec3(1.219,1.052,.974)*(.944+id.x*.269);
		base*=1.-trickle*.468;
		float damp=smoothstep(.477,.671,grit.r*.62+decay.r*.471);
		base=mix(base,base*vec3(.417,.681,.466),damp*edge);
		rough=mix(.47,.883,relief.b);
		bump=(relief.rg-.5)*1.241;
	}else if(key>=112. && key<=114.) {
		// Chipped joinery. The chip scale follows the grain of the plank,
		// while traces of metal oxide and damp follow gravity in world space.
		bool metal_sheet=key==114.;
		float index=metal_sheet?10.:12.;
		vec2 uv=UV*(key==112.?vec2(.287,.417):vec2(.523,.376))+id;
		vec3 bare=tile_fetch(masonry_c,index,uv).rgb;
		vec4 relief=tile_fetch(masonry_n,index,uv);
		vec2 grain_uv=mix(UV,UV.yx,float(key==113.))*vec2(.347,2.77);
		vec4 splits=texture(fibres,grain_uv+id);
		float raw=.47*age+.193*grit.b+.281*splits.b+.132*dust.a;
		float chips=smoothstep(.534,.691,raw+.033*UV2.y);
		float lift=metal_sheet?1.:.726;
		chips*=lift;
		if(!metal_sheet){
			// Old timber turns silver where the grain is exposed.
			// The longer boards keep their warmer, sheltered undersides.
			vec3 silver=vec3(.279,.219,.153)*(.624+.673*grit.b);
			bare=mix(bare,silver,.384);
		}
		float curl=1.-smoothstep(.019,.084,abs(raw-.529));
		ao*=mix(.524,1.,relief.a)*(1.-.122*curl);
		base=tint*(vec3(.732+.362*splits.b)+.892*bare);
		base=mix(base,bare*vec3(1.071,.938,.878),chips);
		base*=mix(1.091,.617,smoothstep(.551,.821,age))*mix(.907,1.,splits.r);
		if(metal_sheet)metal=.623-.429*chips;
		rough=.323+.347*relief.b+.173*chips;
		bump=(relief.rg-.5)*.564+(splits.rg-.5)*(.042+.137*curl);
	}else if(key>=96. && key<112.) {
		float idx=key-96.;
		vec2 cell=vec2(mod(idx,4.),floor(idx*.25));
		vec2 uv=(cell+vec2(.004,.012)+UV*vec2(.992,.976))*.25;
		vec3 patina_ink=texture(ghost_ink,uv).rgb;
		base*=patina_ink*(.841+.213*grit.b);
		lit=base*.019;
		rough=.397+.247*decay.g;
		metal=.128;
		bump=(dust.rg-.5)*.177;
	}else if(key>=92. && key<96.) {
		float shop=key-92.;
		vec2 cell=vec2(mod(shop,2.),floor(shop*.5));
		vec3 eye=mat3(INV_VIEW_MATRIX)*VIEW;
		float head_on=max(.0,dot(NORMAL,VIEW));
		vec2 through=vec2(dot(-eye,u_axis),dot(eye,v_axis));
		// One interior across the whole façade, including the front door.
		// Upper bits encode the building width in 1/16 metre increments.
		float width=floor(UV2.y*.25)*.0625;
		float state=mod(round(UV2.y),4.);
		vec2 inset=vec2(frontage/max(1.,width),(.0-altitude+1.673)*.314);
		inset=inset*vec2(.772,.916)+.5+through*vec2(.123,.134);
		if(id.x>.592)inset.x=1.-inset.x;
		vec3 room=texture(abandoned,(cell+clamp(inset,vec2(.016),vec2(.985)))*.5).rgb;
		vec4 flaw=texture(fractures,(cell+vec2(.007)+UV*.986)*.5);
		float broken=step(1.5,state);
		float missing=broken*flaw.g;
		float script=step(.5,mod(state,2.))*flaw.b*(1.-missing);
		float stain=clamp(.541*decay.r+.247*flaw.a+.31*grit.g,.0,1.);
		float reflected=pow(1.-head_on,2.);
		float open=1.-reflected*.758*(1.-missing);
		base=vec3(.006,.011,.014)+vec3(.049,.04,.027)*stain*stain;
		base=base*(1.-.929*missing)+room*vec3(.198,.211,.184)*open;
		base=mix(base,vec3(.369,.347,.279),script);
		base+=vec3(.177,.196,.185)*flaw.r*broken;
		float frame=smoothstep(.003,.149,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
		lit=room*(.114+.442*frame)*open*(1.-.922*night)*(1.-script)*tint;
		spec=(.403-.361*missing)*(1.-script*.91);
		rough=.141+.284*stain+.432*missing;
		bump=(decay.rg-.5)*(.021+.053*wet);
	}else if(key>=88.){
		float idx=key-88.;
		vec2 uv=(vec2(mod(idx,2.),floor(idx*.5))+clamp(UV,vec2(.004),vec2(.996)))*.5;
		vec3 painted=texture(wall_paint,uv).rgb;
		vec2 surface_uv=vec2(dot(world_p,u_axis),-world_p.y)*.276;
		vec3 lime=tile_fetch(masonry_c,6.,surface_uv).rgb;
		vec4 relief=tile_fetch(masonry_n,6.,surface_uv);
		float scuffs=smoothstep(.553,.817,.47*dust.g+.26*grit.b+.269*decay.g);
		base*=lime*mix(painted,vec3(1.),.014+.487*scuffs);
		bump=(relief.rg-.5)*1.813;
		rough=mix(.591,.872,relief.b);
	}else if(key>=72.){
		float idx=key-72.;
		vec2 cell=vec2(mod(idx,4.),floor(idx*.25));
		vec3 ink=texture(marquees,(cell+UV*vec2(.991,.978)+vec2(.0045,.011))*.25).rgb;
		base*=ink*(.934+.131*dust.r);
		lit=base*(.038+night*UV2.y);
		bump=(dust.rg-.5)*.08;
		rough=.263+.318*grit.b;
		metal=.113;
	}else if(key>=32.){
		// Text is printed in a texture atlas. Leave margins at low mips.
		if(key<64.){
			float idx=key-32.;
			vec2 cell=vec2(mod(idx,4.),floor(idx*.25));
			base*=texture(lettering,(cell+UV*vec2(.989,.962)+vec2(.0055,.019))*vec2(.25,.125)).rgb;
		}else{
			base*=texture(blades,vec2((key-64.+.019+.962*UV.x)*.125,UV.y)).rgb;
		}
		lit=base*(.034+night*UV2.y);
		rough=.305+decay.g*.282;
		metal=.088;
		bump=(dust.rg-.5)*.045;
	}
	float sky=texture(shelter,world_p.xz/4000.+.5).r;
	float near_ground=mix(.174,.892,1.-smoothstep(.064,4.217,altitude));
	ao*=mix(1.,sky,near_ground)*(1.-.269*edge);
	base*=mix(1.,sky,near_ground*.626);
	base*=mix(1.,.682,edge);
	float rain=wet*(.166+.387*max(0.,normal.y)+.392*edge);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(u_axis*bump.x+v_axis*bump.y));
	float footing=smoothstep(.72,.941,normal.y);
	if(footing>.0 && (key==11. || key==14. || key==15. || key==29. || key==116. || key==165. || key==166. || key==280.)){
		float shadow=street_contact(world_p.xz,distance(world_p,CAMERA_POSITION_WORLD))*footing;
		base*=1.-.647*shadow;
		ao*=1.-.734*shadow;
		spec*=1.-.57*shadow;
	}
	float basin=footing*wet*smoothstep(.168,.714,.377*grit.b+.623*dust.g);
	base*=mix(vec3(1.),vec3(.493,.437,.368),basin);
	rough*=1.-basin*.611;
	ALBEDO=base*(1.-.356*rain)*(.887+.189*grit.b+.068*dust.g);
	ROUGHNESS=clamp(rough*(1.-.487*rain),.062,1.);
	METALLIC=metal;
	SPECULAR=spec+rain*.043;
	EMISSION=lit;
	AO=ao;
	AO_LIGHT_AFFECT=.384;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// Smooth wet flags still see a thin strip of overcast between
		// façades. Preserve their seams below the glancing sky reflection.
		float occluded=wet*footing*(1.-smoothstep(.413,.628,ROUGHNESS));
		ROUGHNESS+=occluded*(.057+.109*grit.b);
		SPECULAR*=1.-.556*occluded;
		vec4 sheltered=vec4(vec3(.096,.117,.123),occluded*(.42+.342*(1.-sky)));
		RADIANCE=sheltered;
	#endif
	if(street_visible && ROUGHNESS<.541 && ((key>=16. && key<24.) || (key>=92. && key<96.) || storefront || footing>.5)){
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			// Skip recursion in the orthographic cameras themselves.
			if(PROJECTION_MATRIX[3].w<.5){
				vec4 mirror=opposite_side(world_p,ray,ROUGHNESS);
				mirror.a*=.672-.221*occluded;
				float horizon=(1.-mirror.a)*sheltered.a;
				float total=mirror.a+horizon;
				RADIANCE=vec4((mirror.rgb*mirror.a+sheltered.rgb*horizon)/max(.001,total),total);
			}
		#else
			RADIANCE=opposite_side(world_p,ray,ROUGHNESS);
		#endif
	}
}
