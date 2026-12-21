shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/reflection.gdshaderinc"
#include "res://shaders/street_glass.gdshaderinc"
#include "res://shaders/enamel.gdshaderinc"
uniform sampler2D casing : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D plates : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D registry : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D instruments : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D upholstery : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D transit : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool parked=false;
uniform bool charred=false;
instance uniform vec3 panel_pivot=vec3(0.);
// Traffic only. Accumulated metres, steering, half track and vehicle number.
uniform vec4 rolling=vec4(0.);
uniform vec3 lamps=vec3(1.,1.,0.);
varying vec3 local;
// In fragment(), MODEL_MATRIX is common to the entire MultiMesh. Carry
// each car's own parking space across the vertex boundary instead.
varying flat vec2 car_base;
varying flat vec4 car_style;
varying vec3 upright;
varying vec3 sight;
varying vec2 drum;
varying vec3 belt_axis;
mat2 axle(float theta){
	float c=cos(theta),s=sin(theta);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
	car_base=MODEL_MATRIX[3].xz;
	car_style=INSTANCE_CUSTOM;
	// The driver shares a draw with the carriage only while in traffic.
	if(parked && abs(UV2.x-12.5)<.081)VERTEX=vec3(0.,.511,.0);
	drum=vec2(.0);
	belt_axis=vec3(.0);
	if(UV2.x>7. && UV2.x<7.9 && UV.x<.0){
		drum=VERTEX.yz-vec2(UV2.x-7.,UV2.y);
		vec2 angle=drum;
		if(rolling.z>.01)angle=axle(-rolling.x/(UV2.x-7.))*drum;
		vec3 forward=vec3(.0,-angle.y,angle.x);
		if(rolling.z>.01 && UV2.y<0.)forward.xz=axle(-rolling.y)*forward.xz;
		belt_axis=mat3(MODELVIEW_MATRIX)*forward;
	}
	if(UV2.x>7. && UV2.x<7.9 && rolling.z>.01){
		float radius=UV2.x-7.;
		vec3 hub=vec3(sign(VERTEX.x)*rolling.z,radius,UV2.y);
		vec3 p=VERTEX-hub;
		mat2 spin=axle(-rolling.x/radius);
		p.yz=spin*p.yz;
		NORMAL.yz=spin*NORMAL.yz;
		if(hub.z<0.){
			mat2 turn=axle(-rolling.y);
			p.xz=turn*p.xz;
			NORMAL.xz=turn*NORMAL.xz;
		}
		VERTEX=p+hub;
	}
	sight=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX)-VERTEX;
	local=VERTEX+panel_pivot;
	upright=NORMAL;
}
void fragment(){
	vec3 col=COLOR.rgb;
	if(!OUTPUT_IS_SRGB)col=mix(col/12.92,pow((col+.055)/1.055,vec3(2.4)),step(vec3(.04045),col));
	float code=UV2.x;
	float lamp=UV2.y;
	if(abs(code-12.5)<.081){
		code=0.;
		float tint=fract(rolling.w*.431);
		col*=mix(vec3(.71,.741,.815),vec3(1.13,1.04,.931),tint);
	}
	if(charred && abs(code-.25)<.04)col=vec3(.014,.01444,.0168);
	bool tire=code>7. && code<7.9 && UV.x<.0;
	if(code>7. && code<7.9){
		lamp=0.;
		code=UV.y>.59?3.:0.;
	}
	vec3 p=local;
	// Select a stable, hand-mixed local livery for each parking place.
	float abandoned=0.;
	float lacquer=.0;
	bool registered=parked && car_style.a>.125 && car_style.a<.999;
	vec4 residue=vec4(.0);
	if(parked){
		vec2 location=car_base;
		lacquer=fract(dot(location,vec2(.1627,.21729)));
		abandoned=smoothstep(1192.,1296.,location.x)*smoothstep(-1084.,-1026.,location.y)*(1.-smoothstep(-806.,-713.,location.y));
		vec2 outside=vec2(p.x*.563+p.z*.341,-p.y*.738)+vec2(1.71,2.77)*lacquer;
		residue=texture(patina,outside);
	}
	float footing=mix(.279,1.,smoothstep(.105,.715,p.y));
	float trim_ao=mix(footing,1.,.251);
	vec3 tag_lamp=vec3(0.);
	ROUGHNESS=UV.x;
	METALLIC=UV.y;
	ALBEDO=col*trim_ao;
	SPECULAR=.393;
	AO=trim_ao;
	AO_LIGHT_AFFECT=.31;
	if(tire){
		float phase=atan(drum.y,drum.x)*.159154943+.5;
		float section=UV.x+2.;
		float band=section*.239+sign(section)*clamp((1.-UV.y)*.663-.005,.0,.247);
		vec2 chart=vec2(phase,.5+band);
		vec2 a=dFdx(chart);
		vec2 b=dFdy(chart);
		a.x-=round(a.x);
		b.x-=round(b.x);
		vec4 stamp=textureGrad(casing,chart,a*.84,b*.84);
		vec3 t=normalize(belt_axis);
		vec3 across=normalize(cross(NORMAL,t));
		NORMAL=normalize(NORMAL+.987*t*(stamp.x-.5)-.961*across*(stamp.y-.5));
		float edge=smoothstep(.152,.338,abs(band));
		float soil=smoothstep(.16,.586,stamp.a)*(.061+.095*edge);
		vec3 rubber=mix(vec3(.0161,.0165,.0178),vec3(.0104,.0112,.0123),edge);
		rubber=mix(rubber,vec3(.091,.077,.068),soil*(1.-wet*.66));
		float valley=smoothstep(.112,.772,stamp.b);
		float contact=.549+.451*smoothstep(.0,.118,p.y);
		ALBEDO=rubber*contact*(.221+1.273*stamp.b)*(1.-wet*.383);
		ROUGHNESS=mix(.941,.642,valley)+.061*(stamp.a-.3)-wet*.284;
		METALLIC=.0;
		SPECULAR=.246+.147*wet;
		AO=(.345+.655*valley)*contact;
		AO_LIGHT_AFFECT=.543;
	}else if(code>.5&&code<1.5){
		vec2 ripple;
		vec3 hue;
		float rough;
		float metal;
		float coat;
		float ao;
		enamel(p,normalize(upright),0.,hue,rough,metal,coat,ao,ripple);
		if(parked){
			float t=lacquer;
			vec3 pigment=vec3(.123,.192,.218);
			if(t<.134) pigment=vec3(.455,.367,.247);
			else if(t<.211) pigment=vec3(.302,.046,.023);
			else if(t<.374) pigment=vec3(.56,.538,.474);
			else if(t<.486) pigment=vec3(.141,.051,.035);
			else if(t<.567) pigment=vec3(.073,.092,.096);
			else if(t<.716) pigment=vec3(.218,.264,.307);
			else if(t<.795) pigment=vec3(.222,.207,.174);
			else if(t<.884) pigment=vec3(.556,.54,.477);
			if(registered)pigment=car_style.rgb;
			if(length((car_base-vec2(-121.,698.))*vec2(.004,.0038))<1.){
				// Period enamels, in cream, celadon, ochre, oxblood and
				// deep blue. Their solid pigments retain body colour in shade.
				pigment=t<.026?vec3(.172,.186,.171):t<.157?vec3(.133,.251,.223):
					t<.278?vec3(.33,.214,.096):t<.423?vec3(.105,.058,.046):
					t<.519?vec3(.442,.362,.209):t<.583?vec3(.202,.057,.032):
					t<.79?vec3(.069,.099,.154):vec3(.341,.332,.287);
				metal*=.476;
				rough+=.039;
				coat*=.684;
			}
			float patinated=abandoned;
			vec3 flaking=texture(patina,p.xy*vec2(.781,1.58)+p.z*.319).rgb;
			vec3 faded=t<.194?vec3(.344,.258,.139):t<.438?vec3(.133,.073,.043):t<.579?vec3(.046,.073,.057):t<.777?vec3(.092,.075,.05):vec3(.134,.039,.022);
			pigment=mix(pigment,faded,patinated);
			float wicking=1.-smoothstep(.036,.512,abs(p.y-.477));
			float bubble=abs(abs(p.z)-1.449);
			float arch=1.-smoothstep(.331,.526,length(vec2(bubble,p.y-.38)));
			float decay=smoothstep(.423,.788,.573*residue.g+.376*residue.b+.22*flaking.r+.16*residue.a);
			decay*=patinated*clamp(.238+.719*wicking+.713*arch,.0,1.);
			pigment=mix(pigment,vec3(.126,.045,.009),decay);
			float streaks=clamp(.611+.411*residue.r-.193*residue.g+.223*flaking.b,.24,1.);
			hue*=pigment*mix(1.,streaks,patinated);
			coat*=1.-patinated*(.525+.297*decay);
			metal*=1.-patinated*(.553+.322*decay);
			rough=clamp(rough+.069*t+patinated*(.187+.231*decay),.16,.91);
		}
		ALBEDO=hue;
		ROUGHNESS=rough;
		METALLIC=metal;
		CLEARCOAT=coat;
		CLEARCOAT_ROUGHNESS=.219-.136*wet;
		AO=ao;
		SPECULAR=.42;
		NORMAL=normalize(NORMAL+vec3(ripple,0.));
	}else if(code>1.5&&code<2.5){
		vec2 uv=vec2(p.x/.309+.5,(.381-p.y)/.151+.5);
		ALBEDO=code>2.125?texture(plates,UV).rgb*.578:texture(registry,uv).rgb*.646;
		if(p.z>.5 && lamps.x>1.3){
			// Two small pools of reflected tungsten light on the rear tag.
			float spot=(abs(uv.x-.5)-.296)*2.63;
			float lamp_distance=dot(vec2(spot,uv.y),vec2(spot,uv.y));
			tag_lamp=ALBEDO*vec3(.373,.313,.239)/(1.+lamp_distance*1.374);
		}
		ROUGHNESS=.491;
		METALLIC=.28;
	}else if(code>3.5&&code<4.5){
		col=texture(instruments,UV).rgb;
		ALBEDO=col*.18;
		METALLIC=.051;
		ROUGHNESS=.351;
		SPECULAR=.137;
	}else if(code>13.5){
		float choice=parked?floor(fract(sin(dot(car_base,vec2(4.752,7.194)))*472.41)*24.):rolling.w;
		if(registered)choice=floor(256.*car_style.a);
		float key=round(code)-14.;
		bool number=key>7.5;
		vec2 chart=.012+.976*clamp(UV,vec2(0.),vec2(1.));
		vec2 atlas;
		if(number){
			vec2 tile=vec2(mod(choice,16.),floor(choice/16.));
			atlas=(tile+chart)*vec2(.0625,.0546875)+vec2(0.,.125);
		}else{
			if(key<5.)key+=mod(choice,2.);
			atlas=(vec2(key,0.)+chart)*.125;
		}
		col=texture(transit,atlas).rgb;
		float road_salt=texture(patina,p.xy*vec2(2.136,.743)+p.z*.419).r;
		ALBEDO=col*mix(.786,1.052,road_salt);
		ROUGHNESS=.414-.155*wet;
		METALLIC=.146;
		if(key==4. || key==5.){
			lamp=1.556;
			ALBEDO*=.123;
			ROUGHNESS=.152;
		}else if(number)lamp=.023;
	}else if(code>7.9){
		float window=round(code)-8.;
		vec3 dir=normalize(sight);
		float sideview=window<1.5?dir.z:(dir.x*sign(p.z));
		vec2 offset=vec2(-sideview,dir.y)*vec2(.159,.153);
		vec2 uv=vec2(.5)+(UV-.5)*(window==0.?vec2(.896,.633):vec2(.918,.852))+offset;
		bool occupied=!parked&&(window!=1.||mod(floor(p.z*2.+4.),3.)>0.);
		vec2 page=vec2(mod(window,2.)+(occupied?2.:0.),floor(window*.5));
		vec3 interior=texture(upholstery,(page+clamp(uv,vec2(.015),vec2(.985)))/vec2(4.,2.)).rgb;
		float rim=clamp(min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y))*19.,.0,1.);
		float far=1.-clamp(dot(NORMAL,VIEW),.0,1.);
		col=interior*vec3(.824,.903,.876)*(.246+.74*rim);
		ALBEDO=col*.628+vec3(.004,.006,.007);
		ROUGHNESS=.148-.058*wet;
		SPECULAR=.463;
		METALLIC=.082;
		lamp=(.138+.366*float(window==1.))*(1.-far*far);
	}else if(code>4.5){
		vec2 grain_uv=p.xy*vec2(4.21,6.391)+p.z*vec2(.842,4.087);
		vec4 grain=texture(patina,grain_uv);
		ROUGHNESS=UV.x+.24*(grain.a-.5);
		ALBEDO*=.723+.445*grain.a+.143*grain.r;
		NORMAL=normalize(NORMAL+.075*vec3(grain.a-.5,grain.r-.5,.0));
		if(code>5.5){
			vec2 bands=grain_uv*vec2(.073,1.8);
			float rings=texture(patina,bands+.139*grain.r).g;
			ALBEDO*=mix(vec3(.516,.39,.272),vec3(1.472),rings);
			CLEARCOAT=.44;
			CLEARCOAT_ROUGHNESS=.304;
		}
	}else{
		vec4 wear=texture(patina,p.xy*vec2(1.06,2.57)+p.z*vec2(.531,.347));
		float dust=(.181+.42*(1.-footing))*(.39+wear.r+.29*wear.g);
		float metal=smoothstep(.61,.872,UV.y);
		float soot=1.-smoothstep(.19,.331,p.y);
		ALBEDO*=1.-dust*.57;
		ALBEDO*=1.-metal*.56*soot;
		if(p.z>2.079 && p.y<.34 && heritage>.5)ALBEDO*=.39;
		ROUGHNESS=clamp(UV.x+.137*(wear.a-.5)+dust*.249-.169*wet,.079,.97);
		if(code>2.5){
			CLEARCOAT=.44;
			if(p.z>2.079 && p.y<.34 && heritage>.5){
				ROUGHNESS+=.163;
				ALBEDO*=.541;
				AO*=.629;
			}
			CLEARCOAT_ROUGHNESS=.146;
		}
	}
	// Recessed hexagonal air screens. The microstructure averages out at
	// distance to avoid a shimmering grill in the chase and mirror views.
	if(code>3.055 && code<3.19){
		vec2 chart=vec2(p.x*52.8,p.y*48.72);
		vec2 cell=vec2(1.,1.73205);
		vec2 a=mod(chart,cell)-.5*cell;
		vec2 b=mod(chart+.5*cell,cell)-.5*cell;
		vec2 q=abs(dot(a,a)<dot(b,b)?a:b);
		float edge=max(q.x,dot(q,vec2(.5,.866025)));
		float detail=1.-smoothstep(.24,.764,max(fwidth(chart.x),fwidth(chart.y)));
		float fillet=mix(.286,smoothstep(.372,.463,edge),detail);
		ALBEDO=col*mix(.086,1.35,fillet);
		ROUGHNESS=mix(.814,.334,fillet);
		METALLIC=fillet*.572;
		CLEARCOAT=fillet*.311;
		AO*=mix(.287,.981,fillet);
	}
	// Red retroreflectors are not light emitters. A moulded lenticular
	// array under the clear face breaks up reflections at grazing angles.
	if(code>3.218 && code<3.49){
		vec3 eye=normalize(sight);
		float facing=clamp(dot(NORMAL,VIEW),0.,1.);
		float rib=p.x*128.+p.y*6.893+.642*eye.x;
		float grain=p.y*173.-p.x*16.43+.501*eye.y;
		vec2 flute=vec2(rib,grain);
		vec2 detail=(1.-smoothstep(vec2(.147),vec2(.521),fwidth(flute)))*cos(flute*6.283185);
		float facets=1.+dot(detail,vec2(.228,.173));
		ALBEDO=col*mix(.362,.967,facing*facing)*vec3(1.079,.801,.792)*facets;
		ROUGHNESS=.215+.082*abs(detail.x);
		METALLIC=.146;
		CLEARCOAT=.766;
		CLEARCOAT_ROUGHNESS=.121;
		SPECULAR=.459;
		if(heritage>.5){
			// Polished moulded reflectors return more light head on.
			float high=smoothstep(.479,.619,p.y);
			ALBEDO*=mix(vec3(1.894,1.48,1.39),vec3(1.876,1.382,1.34),high);
			ALBEDO+=vec3(.004,.001,.0008)*facets*facing;
			CLEARCOAT=.361+high*.074;
			METALLIC=.28;
		}
	}
	float glow=lamp<-.5?(lamp< -2.5?lamps.z:(lamp< -1.5?lamps.y:lamps.x)):max(lamp,0.);
	if(lamp< -1.5&&lamp> -2.5){
		glow*=.866+.091*cos(p.x*285.);
		float facing=clamp(dot(NORMAL,VIEW),0.,1.);
		float running=smoothstep(.314,1.61,glow);
		glow*=mix(1.,.243+.659*running,heritage);
		ALBEDO*=mix(.25,.072+.037*facing,heritage);
		ROUGHNESS=.194;
		CLEARCOAT=.467;
		CLEARCOAT_ROUGHNESS=.072;
	}
	if(lamp< -2.5) {
		ALBEDO*=mix(vec3(.143,.276,.336),vec3(.486,.659,.724),heritage);
		SPECULAR=.139;
		ROUGHNESS=.184;
	}
	if(heritage>.5 && p.z>2.047){
		// Dark peened steel and smoked bezels. The narrow glass
		// strips and the actual lamp emission are still independent.
		float edge=1.-smoothstep(.0,.017,abs(p.y-.7)-.066);
		if(code<.4 || (code>2.64 && code<3.49)){
			SPECULAR*=1.-.379*edge;
			METALLIC*=1.-.367*edge;
			ROUGHNESS+=.073*edge;
			ALBEDO*=1.-.19*edge;
		}
		float shade=1.-smoothstep(.332,.411,p.y);
		float cut=shade*smoothstep(.29,.418,abs(p.x));
		ALBEDO*=1.-.417*cut;
		SPECULAR*=1.-.433*cut;
	}
	// Darken the recessed brightwork. A shallow rolled edge catches
	// the sky, while the pipes remain in the shadow of the valance.
	if(heritage>.5 && p.z>2.066 && p.y<.323){
		float radius=length(vec2(abs(abs(p.x)-.538)-.059,p.y-.227));
		float bore=1.-smoothstep(.039,.047,radius);
		float edge=smoothstep(.042,.046,radius)*(1.-smoothstep(.05,.055,radius));
		float mask=1.-smoothstep(.305,.323,p.y);
		float light=.786-.413*bore+.112*edge;
		AO*=mix(1.,light,mask);
		ALBEDO*=mix(1.,light,mask);
		ROUGHNESS=mix(ROUGHNESS,.668,bore*mask);
		SPECULAR*=1.-.776*bore*mask;
		CLEARCOAT*=1.-mask*.473;
	}
	if(abandoned>.006 && (code<.5 || code>1.5)){
		// Cloudy glazing, oxidised plated trim, dim lenses, chalked rubber.
		bool glass=code>7.9&&code<13.5;
		float face=glass?1.-smoothstep(.01,.327,min(min(UV.y,1.-UV.y),min(UV.x,1.-UV.x))):.314;
		float runoff=clamp(.129+.416*face+.269*residue.g+.192*residue.b+.196*(residue.a-.5),0.,.935);
		float dirt=runoff*abandoned;
		if(glass){
			ALBEDO=mix(ALBEDO,vec3(.061,.053,.04),.802*dirt);
			ROUGHNESS+=dirt*.284;
			METALLIC=.181;
		}else{
			float oxidised=smoothstep(.519,.794,.511*residue.r+.609*residue.g);
			float scale=1.-smoothstep(.1,.803,p.y);
			ALBEDO*=1.-dirt*(.741+.233*scale);
			vec3 brown=mix(vec3(.038,.03,.021),vec3(.104,.048,.019),residue.b);
			float rust=clamp((METALLIC+.224)*oxidised*abandoned+.379*dirt*scale,0.,.831);
			ALBEDO=mix(ALBEDO,brown,rust);
			ROUGHNESS=clamp(ROUGHNESS+dirt*.496+rust*.277,.142,.933);
			METALLIC*=1.-rust;
			CLEARCOAT*=1.-.884*abandoned;
		}
		glow*=1.-abandoned*.715;
		SPECULAR*=1.-dirt*.737;
	}
	EMISSION=col*glow+tag_lamp;
	if(scenery && ROUGHNESS<.586) {
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		RADIANCE=surrounding(ray,ROUGHNESS);
	}else if(street_visible && ROUGHNESS<.547){
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		RADIANCE=opposite_side((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,ray,ROUGHNESS);
	}
}
