shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
uniform sampler2D land_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform float wet=0.;
uniform float night=0.;
varying vec3 place;
varying vec2 seed;
uniform sampler2D corten_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D corten_n : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 rail_axis;
varying float shade;
void vertex(){
	seed=fract(MODEL_MATRIX[3].xz*vec2(.41891,.32841));
	rail_axis=MODEL_MATRIX[2].xyz;
	// Adjacent ends turn to the same plane. The bearing blocks, centre
	// clamp and timber stay square to the original collision segment.
	if(UV2.x==15. && abs(VERTEX.z)>1.95){
		vec2 info=VERTEX.z<0.?INSTANCE_CUSTOM.xy:INSTANCE_CUSTOM.zw;
		if(info.x>0.){
			vec2 part=floor(info/256.);
			vec2 slope=(info-256.*part-128.)*.00005;
			vec3 q=vec3(slope.x,(part.x+8.*part.y-32.)*.001,slope.y);
			float w=sqrt(max(0.,1.-dot(q,q)));
			vec3 at=vec3(VERTEX.xy,.0);
			vec3 shift=2.*cross(q,cross(q,at)+w*at);
			shift.z/=max(length(rail_axis),.1);
			VERTEX+=shift;
			NORMAL+=2.*cross(q,cross(q,NORMAL)+w*NORMAL);
		}
	}
	if((UV2.x==14. && UV2.y>1.5) || UV2.x==16.){
		// Individual sawn ends settle as a unit. The block behind the
		// channel and the reflector both retain their exact seat.
		float right=step(.0,VERTEX.z);
		float tree=fract(seed.y+.453*right+.411*seed.x);
		float top=smoothstep(.622,.889,VERTEX.y);
		VERTEX.y+=top*((tree-.556)*.087+VERTEX.x*(seed.x-.5)*.144);
		VERTEX.z+=.013*(seed.x-.521)*top;
		VERTEX.x+=top*(tree-.41)*.013;
	}
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	shade=mix(.606,1.,smoothstep(-.05,.447,VERTEX.y));
}
void fragment(){
	float id=floor(UV2.x+.5);
	vec3 albedo=pow(COLOR.rgb,vec3(2.2));
	vec3 grain=texture(fibres,(place.xz+place.y*vec2(.71,1.))*1.12).rgb;
	vec3 fleck=texture(fibres,UV*3.13+seed).rgb;
	float rough=.784;
	float metal=0.;
	float ao=1.;
	if(id==14.){
		float board=fract(seed.x+.437*UV2.y);
		float edge=floor(board*9.);
		vec2 chart=vec2(.007+edge*.11+.079*UV.x,seed.y+.657*UV.y);
		vec3 texel=tile_fetch(land_c,14.,chart).rgb;
		vec4 relief=tile_fetch(land_n,14.,chart);
		vec3 fibre=texture(fibres,vec2(.358,.053)*UV+seed).rgb;
		float weather=smoothstep(.228,.748,.731*fibre.g+.269*fleck.g);
		float exposed=1.-smoothstep(.0,.52,UV.y+.053*(grain.b-.5));
		float hair=1.-smoothstep(.003,.011,abs(UV.x-.224-.328*board-.036*fibre.r));
		vec3 cedar=texel*vec3(1.233,1.374,1.387);
		cedar=mix(cedar,vec3(.143,.126,.112),weather*.37);
		cedar*=.764+weather*.237+.453*exposed+.366*(fibre.r-.5);
		albedo*=cedar*(.463+.511*board)*(1.-hair*(.321+.679*exposed));
		vec2 wave=(relief.rg-.5)*.467+(fibre.rb-.5)*.109;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(wave.x,wave.y,wave.x*.6));
		ao=relief.a;
		rough=.68+.22*relief.b;
	}else if(id==15.){
		// Z is a local coordinate aligned with the pressing. Its metric
		// length varies from one bend to the next. Keep the rust scale
		// independent of the segment length while placing washes directly
		// below the fasteners and the edges of the overlap.
		float k=length(rail_axis);
		float h=UV.y;
		float line=abs(UV.x);
		float s=UV.x*k;
		vec2 chart=vec2(s,h);
		vec2 uv=chart*vec2(.409,1.636)+seed;
		vec4 relief=texture(corten_n,uv);
		vec3 scab=texture(corten_c,uv).rgb;
		vec3 deposition=texture(fibres,chart*vec2(.39,.28)+seed.yx).rgb;
		vec3 streak=texture(fibres,chart*vec2(4.21,.482)+seed).rgb;
		vec3 drips=texture(fibres,chart*vec2(1.084,.146)+seed.yx).rgb;
		vec3 tool=texture(fibres,chart*vec2(.179,7.37)+seed).rgb;
		float ridge=smoothstep(.103,.216,h)*(1.-smoothstep(.268,.314,h));
		float rubbed=smoothstep(.237,.276,h)*(1.-smoothstep(.277,.323,h));
		float lip=1.-smoothstep(.006,.026,h);
		float offset=(streak.b-.5)*.021+(drips.g-.5)*.026;
		float along=(line-.115)*k;
		float main=(line-1.)*k;
		float buckle=length(vec2(along,min(abs(h-.08),abs(h-.288))));
		float seat=length(vec2(main,h-.19));
		float crust=(1.-smoothstep(.014,.047,buckle+offset))+
					(1.-smoothstep(.021,.071,seat+offset));
		float streaks=(1.-smoothstep(.011,.041,abs(along+offset)))*smoothstep(.066,.136,h);
		streaks+=(1.-smoothstep(.008,.066,abs(main-offset)))*smoothstep(.179,.276,h);
		float cut=k*abs(UV.x-(UV.x>0.?.163:-.173));
		float bleed=(.534+.47*drips.r)*streaks+.298*crust;
		bleed+=1.-smoothstep(.001,.024,cut+.69*offset);
		bleed=clamp(bleed*(.497+streak.r),.0,1.);
		float cutline=1.-smoothstep(.001,.009,cut);
		float wear=relief.a+.31*(tool.g-.5)+.237*(drips.r-.5);
		// Silver and yellow chromate below the upper rust line. Give the
		// painted face an irregular boundary where the surviving zinc ends.
		float abrasion=.402*ridge+.078*rubbed+.056*lip+.101*seed.x-.101;
		float clean=smoothstep(.386,1.022,wear*.798+abrasion-.376*bleed);
		float polished=smoothstep(.727,.986,relief.a+abrasion*.287-.791*bleed);
		float scavenged=.633+.496*drips.r+.537*(deposition.g-.477);
		vec3 zinc=mix(vec3(.082,.071,.047),vec3(.262,.227,.157),scavenged*.592);
		zinc*=.516+.472*relief.a;
		vec3 iron=mix(scab*vec3(.986,1.393,1.796),vec3(.121,.063,.041),.398);
		iron*=vec3(.976,.964,.976)+vec3(.318,.467,.537)*seed.y;
		iron*=.543+.426*deposition.r+.578*(grain.g-.439)+.386*tool.r;
		vec3 steel=mix(iron,zinc,clean);
		steel*=1.-.381*smoothstep(.087,.132,h)*(1.-smoothstep(.152,.204,h));
		steel*=1.-.328*bleed;
		steel*=1.-.443*cutline;
		float edge_line=1.-smoothstep(.0007,.008,abs(2.-line)*k);
		steel*=1.-edge_line*(.498+.273*streak.g);
		steel*=1.-.38*(1.-smoothstep(.01,.044,buckle));
		steel*=1.-.43*(1.-smoothstep(.019,.065,seat));
		steel*=.832+.297*fleck.g+.097*tool.r+.084*lip;
		albedo*=steel;
		vec3 axis=normalize(mat3(VIEW_MATRIX)*rail_axis);
		vec3 across=cross(axis,NORMAL);
		vec3 up=across/max(.001,length(across));
		vec2 wave=(relief.rg-.5)*.81+(streak.rb-.5)*.069;
		if(UV2.y<1.5)NORMAL=normalize(NORMAL+axis*wave.x+up*wave.y);
		metal=.153+clean*.216+polished*.094;
		rough=clamp(.329+.693*relief.b-.129*clean-.072*polished,.321,.907);
		ao=.914-.149*crust-.166*bleed;
	}else if(id==16.){
		// Several radial shrinkage checks in the exposed end grain,
		// with rain-darkened rims and a brighter bevel.
		float heart=fract(seed.y+UV2.y*.351);
		vec3 fibre=texture(fibres,UV*.861+seed.yx).rgb;
		vec2 warp=(fibre.rb-.5)*.014+(grain.rb-.5)*.029;
		vec2 d=UV-.5+warp+.42*(vec2(heart,seed.x)-.5);
		float r=length(d)+.007*(fleck.b-.5);
		float ring=sin(126.*r+2.146*sin(41.8*r)+2.17*fibre.r);
		float bands=.912+.127*ring+.197*(grain.g-.5)+.181*(fleck.r-.5);
		bands*=1.-.234*smoothstep(.61,.974,ring);
		vec2 rot=vec2(.133+heart*.329,1.);
		vec2 d2=UV-.5;
		float edge=max(abs(d2.x),abs(d2.y));
		float split=1.-smoothstep(.004,.016,abs(d.x+.3*d.y+.016*(fleck.b-.5)));
		split*=smoothstep(.073,.279,r);
		split=max(split,(1.-smoothstep(.002,.012,abs(dot(rot,d))))*smoothstep(.133,.421,r));
		float tone=1.-.67*smoothstep(.296,.496,edge+.07*(grain.g-.5));
		albedo*=vec3(.131,.107,.079)*bands*(1.-.856*split)*tone*(.692+.526*heart);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(warp.x*7.3,.0,warp.y*7.3));
		rough=.887;
		ao=.881-.47*split;
	}else if(id==17.){
		albedo*=.414+.315*grain.g;
		rough=.414;
		metal=.798;
	}else if(id==20.){
		float retro=pow(max(0.,dot(normalize(NORMAL),VIEW)),4.);
		rough=.214;
		EMISSION=albedo*(.103+(.198+night*1.599)*retro);
	}else if(id==18.){
		rough=.277;
		EMISSION=albedo*(.112+night*.386);
	}
	ALBEDO=albedo*(.843+grain.b*.243+fleck.r*.071)*shade*(1.-wet*.224);
	AO=ao*shade;
	ROUGHNESS=rough*(1.-wet*.48);
	SPECULAR=.35;
	METALLIC=metal;
}
