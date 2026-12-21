shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
// Exterior hardware and street equipment. Vertex colours specify the coating,
// not the incident light. Masked dirt and zinc come through at worn spots.
uniform sampler2D masonry_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D masonry_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D land_c : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap;
uniform sampler2D carnival : source_color, repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D motorway : source_color, repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D notice : source_color, repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D services : source_color, repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D bales : source_color, repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D bales_n : repeat_disable,filter_linear_mipmap_anisotropic;
uniform float wind_time=0.;
uniform float wet=0.;
uniform float night=0.;
varying vec3 world_p;
varying vec3 world_n;
varying vec2 variety;
varying float h;
void vertex(){
	float key=floor(UV2.x+.5);
	float flutter=wind_time*3.13+MODEL_MATRIX[3].x*.351+MODEL_MATRIX[3].z*.219;
	if(key==34.){
		float swing=(sin(flutter-3.628*VERTEX.x+VERTEX.y*1.472)+.46*sin(flutter*1.456+VERTEX.y*3.36))*(.107+.165*wet)*UV2.y;
		VERTEX.z+=swing;
		VERTEX.x-=swing*swing;
		NORMAL.x+=swing;
		NORMAL.y+=sin(flutter-3.6*VERTEX.x+VERTEX.y*1.472)*UV2.y*.077;
	}
	if(key==81.){
		float fold=sin(flutter*.739+VERTEX.y*2.186+VERTEX.z*.537);
		VERTEX.x+=(.069+.048*wet)*fold*UV2.y;
		NORMAL.z+=.129*UV2.y*fold;
	}
	if(key==82.){
		VERTEX.z+=.214*sin(flutter*1.641+VERTEX.x*5.73+VERTEX.y*3.71)*UV.x;
		NORMAL.x+=sin(flutter*1.65+VERTEX.x*6.168)*UV.x*.51;
	}
	if(key==39.){
		float glide=smoothstep(.12,.652,sin(flutter*.197));
		float flap=(.041+.42*glide)*sin(flutter*2.88);
		float a=abs(VERTEX.x);
		VERTEX.y+=flap*a*a;
		NORMAL.x-=flap*VERTEX.x;
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// The layer-8 camera looks up from under the water. Clamp submerged
	// edges to the water plane to keep the underside out of the reflection.
	if (CAMERA_VISIBLE_LAYERS==uint(8) && world_p.y<-.01){
		VERTEX.y+=(-.01-world_p.y)/max(.02,MODEL_MATRIX[1].y);
	}
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	variety=fract(MODEL_MATRIX[3].xz*vec2(.3621,.1873));
	h=VERTEX.y;
}
void fragment(){
	vec3 n=normalize(world_n);
	float key=floor(UV2.x+.5);
	vec3 dye=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 u_axis=abs(n.y)>.93?vec3(1.,0.,0.):normalize(cross(vec3(0.,1.,0.),n));
	vec3 v_axis=cross(u_axis,n);
	vec2 uv=vec2(dot(world_p,u_axis),dot(world_p,v_axis));
	vec2 sample_uv=(world_p.xz+world_p.y*vec2(.731,.572))*.203;
	vec3 scale=texture(fibres,sample_uv).rgb;
	vec3 grain=texture(fibres,sample_uv*9.39).rgb;
	vec3 runs=texture(patina,uv*vec2(.28,.164)+variety).rgb;
	float dirt=smoothstep(.397,.734,.391*runs.r+.242*scale.r+.127*runs.g+.24*grain.g);
	float warm=smoothstep(.283,.629,scale.g+.221*(variety.y-.5));
	float low=1.-smoothstep(.0,.781,h);
	vec3 base=dye;
	float spec=.304;
	float rough=.714;
	float metal=0.;
	vec3 light=vec3(0.);
	vec2 bump=(grain.rg-.5)*.11;
	float ao=1.;
	if(key<16.||key==27.){
		float id=key<16.?key:11.;
		vec2 repeat_uv=uv*(key==3.?.336:.457)+variety;
		vec3 texel=tile_fetch(masonry_c,id,repeat_uv).rgb;
		vec4 nr=tile_fetch(masonry_n,id,repeat_uv);
		ao=.411+.589*nr.a;
		base*=texel*1.17;
		float moss=smoothstep(.264,.867,.609*low+.317*dirt+.273*(scale.g-.5))*(1.-.763*max(n.y,.0));
		base=mix(base,base*vec3(.471,.518,.313),moss);
		bump+=(nr.rg-.5)*1.32;
		rough=.217+nr.b*.741;
		if(key==13.)metal=.36;
	}else if(key==16. || key==17. ||key==18. ||key==28. ||key==29.){
		float stain=smoothstep(.413,.71,dirt*.476+.463*runs.g+.061*grain.r);
		float raw=float(key==16.);
		bool paint=key==18.||key==17.||key==28.;
		float matte=key==17.?.763:(paint?.616:.258);
		vec3 old=tile_fetch(masonry_c,13.,uv*.42+variety).rgb;
		vec3 oxidized=mix(dye*vec3(.37,.329,.311),old,.872);
		base=mix(base,oxidized,stain*(.248+.332*warm+.14*low));
		base*=vec3(.871,.926,1.)*(.739+.392*scale.b+.264*grain.r);
		metal=mix(.851,.261,matte+stain*.381);
		rough=.121+.263*matte+.165*scale.g+.227*stain;
		spec=.447;
		bump*=.289+.857*stain+raw;
		if(key==29.)base*=.74+.241*sin((UV.x+.007)*52.);
	}else if(key==19.||key==23.){
		float angle=pow(clamp(dot(NORMAL,VIEW),0.,1.),6.);
		base*=1.-dirt*.38;
		base=mix(base,vec3(.213,.19,.177),smoothstep(.623,.891,grain.b)*dirt*.651);
		rough=.383+.256*dirt;
		spec=.323;
		light=dye*(.016+angle*(.085+.289*night));
		if(key==23.)light*=3.31;
		bump*=.167;
	}else if(key==20.||key==21.||key==22.){
		rough=.166;
		spec=.495;
		float active=key==20.?night:1.;
		if(key==22.)active=.071+.929*night*smoothstep(.73,.86,sin(TIME*3.976));
		light=dye*(.056+active*max(UV2.y,.613));
	}else if(key==24.||key==26.){
		bool beam=key==24.;
		vec2 along=beam?UV:vec2(UV.x*1.397,UV.y*.587);
		if(beam && abs(n.x)>.612)along=along.yx;
		vec3 wood=tile_fetch(land_c,beam?14.:12.,along*vec2(.628,.916)+variety).rgb;
		float washed=smoothstep(.312,.641,.717*scale.r+.283*grain.g);
		base=wood*dye*mix(vec3(.698,.754,.747),vec3(1.419,1.385,1.373),washed);
		if(beam)base=mix(base,dye*vec3(.466,.431,.384),smoothstep(.579,.758,scale.r*.556+.444*grain.r));
		rough=.793;
	}else if(key>=32.&&key<35.){
		vec2 art_uv=UV;
		if(key==34. && !FRONT_FACING){
			art_uv.y=(floor(art_uv.y*8.)+1.-fract(art_uv.y*8.))*.125;
		}
		vec3 image=texture(carnival,art_uv).rgb;
		float thread=mix(.732,1.08,grain.g);
		base=image*dye*thread;
		rough=.872;
		spec=.196;
		bump*=1.28;
		if(key==32.){
			float lamella=.92-.166*smoothstep(.12,.43,sin(art_uv.y*933.))*smoothstep(.0,.001,max(.0,.001-fwidth(art_uv.y)));
			base*=.48;
			light=image*lamella*(.416+1.174*night);
			rough=.279;
		}
	}else if(key==35.||key==38.||key==39.){
		float crosshatch=grain.r*.81+scale.b*.44;
		base*=.68+crosshatch*.488;
		if(key==38.){
			float burn=smoothstep(.523,.82,sin(wind_time*1.271+variety.x*25.343));
			light=base*night*(.219+burn*1.827)*(1.-smoothstep(3.,16.,h));
		}
		if(key==35.)light=base*max(0.,UV2.y)*night*.417;
		if(key==39.)base*=.814+.32*grain.g;
		rough=.823;
		spec=.238;
		bump*=.56;
	}else if(key==36.){
		float shade=smoothstep(.156,.34,length(fract(UV*94.)-.5));
		base*=mix(.54,mix(.08,.922,shade),1.-smoothstep(.012,.036,length(fwidth(UV))));
		metal=.44;
		rough=.488;
	}else if(key==37.){
		float amplitude=.35+.51*(.5+.34*sin(wind_time*5.36+UV2.y*1.251)+.221*cos(wind_time*6.37+UV2.y*2.857));
		float lit=1.-smoothstep(amplitude,amplitude+.018,1.-UV.y);
		float grid=1.-smoothstep(.72,.921,fract(UV.y*11.325));
		base*=.147+lit*grid*.46;
		light=dye*lit*grid*(.648+night*1.8);
	}else if(key>=40. && key<44.){
		float id=key-40.;
		vec3 ray=mat3(INV_VIEW_MATRIX)*VIEW;
		vec2 offset=vec2(dot(-ray,u_axis),dot(ray,v_axis));
		vec2 cell=vec2(mod(id,2.),floor(id*.5));
		vec2 local=(UV-.5)*.81+.5+offset*.091;
		vec3 room=texture(motorway,(cell+clamp(local,.008,.992))*.5).rgb;
		float sill=smoothstep(.0,.137,min(UV.y,1.-UV.y));
		sill*=smoothstep(.0,.061,min(UV.x,1.-UV.x));
		float sheen=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		base=vec3(.014,.019,.023)*dye+room*.039;
		light=room*dye*(.248+.86*night)*mix(.384,1.,sill)*(1.-.841*sheen)*UV2.y;
		rough=.094+.062*dirt;
		spec=.479;
		bump*=.147;
	}else if(key>=44. && key<76.){
		float id=mod(key-44.,16.);
		vec2 st=(vec2(mod(id,2.),floor(id*.5))+clamp(UV,.009,.991))*vec2(.5,.125);
		if(key<60.)base=texture(notice,st).rgb;
		else base=texture(services,st).rgb;
		base*=dye*(1.-dirt*.216);
		rough=.36+.278*dirt;
		spec=.389;
		metal=.227;
		light=base*max(0.,UV2.y)*(.218+night*1.15);
	}else if(key==76.){
		// Chipped road paint, just left of the raised reflectors.
		vec3 gravel=tile_fetch(masonry_c,14.,uv*.371).rgb;
		float wear=smoothstep(.57,.71,.437*grain.b+.259*scale.b+.304*runs.r);
		base=mix(dye*(.74+.418*grain.r),gravel*.779,wear);
		rough=.78;
		bump*=1.83;
	}else if(key==77.){
		base*=.887+.141*grain.r;
		metal=.912;
		rough=.172+.146*dirt;
		spec=.548;
		bump*=.193;
	}else if(key==78.){
		vec2 checker=uv*5.56;
		vec2 edge=abs(fract(checker)-.5);
		float seam=smoothstep(.467,.496,max(edge.x,edge.y));
		float black=mod(dot(floor(checker),vec2(1.)),2.);
		base*=mix(mix(1.,.075,black),.211,seam);
		bump+=vec2(.5-fract(checker))*seam*.33;
		rough=.381+.318*seam;
	}else if(key==79.){
		float active=.137+smoothstep(.773,.897,sin(wind_time*4.12+UV2.y*1.953));
		light=dye*active*mix(.83,3.8,night);
		rough=.183;
		spec=.583;
	}else if(key==80. || key==84.){
		// Flaked enamel and a more porous waterline on the fishing boats.
		float bare=smoothstep(.55,.843,.45*runs.r+.223*runs.g+.327*grain.r);
		float streak=smoothstep(.421,.782,.318*scale.b+.441*runs.g+.241*grain.b);
		vec3 oxide=tile_fetch(masonry_c,13.,uv*.68+variety).rgb;
		float maritime=key==80.?1.:.0;
		float age=key==80.?.441:.916;
		base=mix(dye*(.741+.331*grain.g+.263*scale.b),oxide,(streak*.632+bare*.361)*age);
		float tide=maritime*(1.-smoothstep(.0,.618,world_p.y-.274*(grain.g-.376)-.23*(scale.r-.5)));
		base=mix(base,base*vec3(.317,.382,.228),tide*.89);
		metal=.147+.273*age;
		rough=.353+.252*streak+.176*bare;
		bump*=.309+.841*bare;
		spec=.393;
	}else if(key==81. || key==82.){
		float cloth=.809+grain.b*.411;
		base*=cloth*(.858+scale.g*.199);
		BACKLIGHT=base*.476;
		spec=.221;
		rough=.871;
		bump*=.33;
	}else if(key==83.){
		base*=.627+grain.g*.529;
		rough=.773;
		spec=.233;
	}else if(key==85. || key==86.){
		vec2 along=UV*vec2(.497,.845);
		if(key==86.)along=UV*.361;
		vec3 wood=tile_fetch(land_c,14.,along+variety).rgb;
		base=dye*wood*(1.241+.272*grain.r+.384*scale.b);
		if(key==86.){
			float strip=abs(fract(UV.x*7.144)-.5);
			base*=1.-.77*smoothstep(.43,.492,strip);
		}
		float tide=1.-smoothstep(.091,.915,world_p.y-.238*(runs.r-.372));
		base=mix(base,base*vec3(.38,.435,.242),tide);
		spec=.222;
		rough=.745;
	}else if(key==88. || key==89.){
		// Different spiral cut ends and tangential, compressed stalks along
		// the roll. Fine shadowing travels with the model's UVs.
		vec2 sheet=vec2(step(.5,variety.x),key-88.);
		vec2 pos=(sheet+mix(vec2(.014),vec2(.986),clamp(UV,vec2(.0),vec2(1.))))*.5;
		vec3 sample_n=texture(bales_n,pos).rgb;
		vec3 crop=texture(bales,pos).rgb;
		base=mix(crop,vec3(dot(crop,vec3(.243,.654,.103))),.187)*dye;
		bump+=(sample_n.xy-.5)*1.01;
		float fade=clamp(variety.y*.53+scale.g*.341,.0,1.);
		base*=mix(vec3(.728,.633,.5),vec3(.95,.957,.826),fade);
		ao=.449+.654*sample_n.b;
		rough=.887;
		spec=.212;
	}else if(key==90.){
		// Horizontal corrugation on a galvanized grain bin.
		float wave=sin(UV.y*80.34)*exp(-23.*fwidth(UV.y));
		float seam=smoothstep(.935,.995,abs(sin(UV.x*1.632)));
		vec3 oxide=tile_fetch(masonry_c,13.,UV*.32+variety).rgb;
		float patina_mask=smoothstep(.385,.694,.641*runs.r+.168*scale.g+.191*grain.r);
		base=mix(dye*(.592+.362*grain.r+.429*scale.r+.073*wave),oxide,patina_mask*.438);
		base*=1.-seam*.271;
		rough=.322+.116*grain.r+.293*patina_mask;
		metal=.674-.251*patina_mask;
		spec=.531;
		bump.y+=.31*wave;
	}else if(key==91. || key==92.){
		vec2 wood_uv=UV*vec2(.411,.294)+variety;
		vec3 old=tile_fetch(masonry_c,12.,wood_uv).rgb;
		vec4 relief=tile_fetch(masonry_n,12.,wood_uv);
		float pigment=dot(old,vec3(.242,.696,.062));
		float wash=.483*abs(runs.g-.391)+.417*scale.g+.251*grain.b;
		float flake=smoothstep(.461,.727,wash+.135*(.3-pigment)+low*.231);
		base=mix(dye*(.52+1.932*pigment),old,flake*.721);
		if(key==92.)base=mix(base,vec3(.774,.788,.832),smoothstep(.59,.84,n.y+scale.g*.396));
		ao=.612+.388*relief.a;
		bump+=vec2(relief.xy-.5)*1.026;
		rough=.586+.238*flake;
		spec=.316;
	}else if(key==93.){
		float powder=.883+.207*scale.g-.042*grain.r;
		base=dye*vec3(.892,.921,.965)*powder;
		rough=.819;
		bump+=vec2(scale.rg-.5)*.136;
		spec=.391;
	}else if(key==94. || key==95.){
		// Cylindrical masonry uses developed coordinates, avoiding a seam
		// at the principal axis of a drum tower or tapered lighthouse.
		float id=key==94.?3.:6.;
		vec2 develop=vec2(-UV.x,UV.y)*(key==94.?.223:.276)+variety;
		vec3 surface=tile_fetch(masonry_c,id,develop).rgb;
		vec4 relief=tile_fetch(masonry_n,id,develop);
		vec3 runoff=texture(patina,UV*vec2(.149,.113)+variety).rgb;
		float growth=smoothstep(.418,.77,.245*scale.r+.241*grain.r+.351*runoff.r+.166*runoff.g);
		float aged=1.-.327*growth-.226*runoff.g;
		base=surface*dye*aged*(key==94.?1.13:1.291);
		if(key==94.)base=mix(base,base*vec3(.413,.563,.241),growth*.692);
		else base=mix(base,vec3(.157,.135,.117),smoothstep(.685,.897,growth)*.348);
		bump+=(relief.rg-.5)*(key==94.?1.713:1.036);
		ao=.429+.571*relief.a;
		spec=.341;
		rough=.747+.157*growth;
	}else if(key==96.){
		vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
		vec3 axis=vec3(-sin(wind_time*.728),-.053,-cos(wind_time*.728));
		float beam=pow(max(.0,dot(eye,axis)),53.);
		float ridge=.65+.35*cos(UV.y*65.);
		base*=vec3(.196,.228,.296)*ridge;
		light=dye*(.086+night*(.78+16.*beam)*ridge);
		rough=.143;
		spec=.779;
		metal=.473;
		bump.y+=.213*ridge;
	}else if(key==97.){
		float t=UV.y;
		float face=1.-smoothstep(.277,.389,abs(t-.5));
		float grooves=abs(fract(UV.x*38.+abs(t-.5)*1.388)-.5);
		float grip=1.-smoothstep(.049,.142,grooves);
		float bands=1.-smoothstep(.009,.027,abs(abs(t-.5)-.174));
		float tread=max(grip,bands)*face;
		float dust=.114+.681*scale.r+.163*grain.b;
		base=mix(dye*(.698+.841*grain.r),vec3(.078,.059,.041),dust*.212);
		base*=1.-.684*tread;
		rough=.751+.172*tread-.137*grain.g;
		bump+=vec2(.129*grip,.217*bands);
		spec=.229;
	}else if(key==98.){
		float oxide=smoothstep(.486,.818,.581*scale.r+.259*grain.g+.161*runs.b);
		float marks=texture(patina,UV*vec2(.716,1.911)+world_p.xz*.147).b;
		float damage=smoothstep(.714,.88,.633*marks+.367*grain.b);
		vec3 raw=tile_fetch(masonry_c,13.,uv*.588).rgb;
		base=mix(dye*(.721+.512*grain.r),raw,sat1(oxide*.612+damage*.641));
		metal=.137+.514*oxide;
		rough=.313+.326*oxide+.214*grain.b;
		spec=.369;
		bump+=vec2(oxide,damage)*.161;
	}else if(key==30.){
		rough=.149;
		spec=.696;
		metal=.324;
		CLEARCOAT=.861;
		CLEARCOAT_ROUGHNESS=.094;
	}else{
		rough=.813;
	}
	float wetness=wet*(.508+.492*max(.0,n.y));
	float bottom=low*(1.-step(19.,key)*step(key,23.));
	base*=1.-.301*bottom-.176*dirt-.173*wetness;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(bump.x*u_axis+bump.y*v_axis));
	ALBEDO=base*(.784+.214*grain.b+.233*scale.b);
	AO=ao*(1.-.32*bottom);
	AO_LIGHT_AFFECT=.391;
	SPECULAR=spec+wetness*.119;
	ROUGHNESS=clamp(rough*(1.-.368*wetness),.079,.962);
	METALLIC=metal;
	EMISSION=light;
}
