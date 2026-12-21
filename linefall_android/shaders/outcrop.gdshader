shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/margin.gdshaderinc"
uniform sampler2D land_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
#include "res://shaders/swell.gdshaderinc"
uniform sampler2D froth : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float reach=1.;
varying vec3 point;
varying vec3 wn;
void vertex(){
	float d=distance(CAMERA_POSITION_WORLD.xz,MODEL_MATRIX[3].xz);
	float limit=UV2.y*reach;
	if(limit>1.)VERTEX*=1.-smoothstep(.817*limit,limit,d);
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float id=floor(-UV2.x-9.5);
	vec3 n=normalize(wn);
	vec3 weight=pow(abs(n),vec3(5.));
	weight/=max(weight.x+weight.y+weight.z,.0001);
	vec3 p=point/5.78;
	p.y*=-1.24;
	vec3 rock=tile_fetch(land_c,id,p.xy).rgb*weight.z+tile_fetch(land_c,id,p.zy).rgb*weight.x+tile_fetch(land_c,id,p.xz).rgb*weight.y;
	vec4 nx=tile_fetch(land_n,id,p.zy);
	vec4 ny=tile_fetch(land_n,id,p.xz);
	vec4 nz=tile_fetch(land_n,id,p.xy);
	vec3 dent=vec3(nz.x-.5,nz.y-.5,0.)*weight.z+vec3(0.,nx.y-.5,nx.x-.5)*weight.x+vec3(ny.x-.5,0.,.5-ny.y)*weight.y;
	float cavity=dot(weight,vec3(nx.a,ny.a,nz.a));
	vec3 grain=texture(fibres,point.xz*.172+point.y*.068).rgb;
	n=normalize(n+dent*1.49);
	float snow=smoothstep(.373,.767,n.y+grain.g*.344-.167)*float(id==5.)*smoothstep(149.,232.,point.y);
	vec3 base=rock*(.83+.397*grain.r)*COLOR.rgb;
	float foam=0.;
	float slip=0.;
	float spray=1.-smoothstep(.297,3.98+grain.g*1.35,point.y);
	if(point.x>1130.) {
		float crowning=smoothstep(.373,.78,n.y+.42*(grain.r-.5))*smoothstep(6.,19.,point.y);
		base=mix(base,base*vec3(.475,.674,.417),crowning*.738);
		float d=distance(CAMERA_POSITION_WORLD.xz,point.xz);
		if(point.y<5.6 && d<429.){
			float scale=(.078+.922*smoothstep(960.,1390.,point.x))*(1.+.374*wet);
			float level;
			vec2 slope;
			vec2 address=point.xz-surface_wave(point.xz,TIME,scale,d,level,slope).xz;
			vec3 wave=surface_wave(address,TIME,scale,d,level,slope);
			float crest=smoothstep(.376,.963,level);
			float tilt=clamp(slope.x*2.7+.53,.0,1.);
			vec3 old=surface_wave(address,TIME-.671,scale,d,level,slope);
			// Foam curls where the incoming face of the wave meets a rock.
			// Water briefly remains on the rock after the crest retreats.
			vec2 vertical=vec2(dot(point.xz,vec2(.526,.517)),(point.y+TIME*1.737)*.148);
			vec3 trickle=texture(froth,vertical*.42+grain.bg*.048).rgb;
			vec3 spume=texture(froth,(point.xz+vec2(.753,.219)*TIME)*.13+point.y*.068).rgb;
			// Split the wet sheets into narrowing vertical streams.
			vec2 drain=vec2(dot(point.xz,vec2(.924,.724)),(point.y+TIME*2.9)*.081);
			vec3 rivulet=texture(froth,drain*.389+.013*(grain.gb-.5)).rgb;
			float cascade=.118*grain.b+.292*trickle.g+.174*trickle.r+.238*rivulet.g+.178*rivulet.r;
			float lacing=.488*spume.r+.213*spume.b+.299*spume.g;
			float y=point.y-(grain.g-.51)*.947;
			float rim=wave.y+tilt*crest*.812+(lacing-.49)*1.75;
			float fall=old.y+.713*level+.52+(cascade-.485)*2.12+(rivulet.r-.5)*.844;
			float fringe=1.-smoothstep(.0,.582+.74*crest,y-rim);
			float runoff=1.-smoothstep(-.044,.891,y-fall);
			float fade=1.-smoothstep(185.,419.,d);
			slip=max(fringe,runoff)*fade;
			foam=max(fringe*smoothstep(.163,.671,lacing+.134*crest),runoff*smoothstep(.392,.692,cascade+.314*(rivulet.g-.461))*.993)*fade;
			spray=max(spray,slip);
		}
		base*=1.-.592*spray;
		base=mix(base,vec3(.692,.798,.821)*(.78+.46*grain.g),foam);
	}
	if(id>5.5){
		vec3 bed=texture(fibres,point.xz*.023+point.y*vec2(.003,.052)).rgb;
		float grainline=sin(point.y*2.704+point.x*.139+bed.g*2.842+grain.b*1.217);
		float layer=clamp(.142+.579*bed.r+.393*grain.b+.109*grainline,.0,1.);
		base*=mix(vec3(.598,.534,.514),vec3(1.257,1.195,1.093),layer);
	}
	if(snow>.01)base=mix(base,snowdrift(point.xz,grain.g),snow);
	ALBEDO=base*(1.-wet*.255*(1.-snow));
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	AO=.42+.58*cavity;
	AO_LIGHT_AFFECT=.324;
	ROUGHNESS=mix(max(.128,.896-.341*wet-.33*spray-.214*slip),.624,foam);
	SPECULAR=.196+slip*.239*(1.-foam);
}
