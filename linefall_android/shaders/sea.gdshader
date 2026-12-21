shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, fog_disabled;
#include "res://shaders/horizon.gdshaderinc"
#include "res://shaders/pools.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
uniform sampler2D froth : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D filaments : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D breakers : repeat_disable, filter_linear_mipmap;
uniform float wet=0.;
const vec4 sea_grade=vec4(.094,.896,1.463,.856);
uniform float harbour_time=0.;
varying float berth;
float basin(vec2 p){
	vec2 delta=abs(p-vec2(1746.,-1256.));
	vec2 edge=smoothstep(vec2(32.,58.),vec2(84.,106.),delta);
	return (1.-edge.x)*(1.-edge.y);
}
uniform float mist_length=550.;
varying vec3 place;
varying vec2 tilt;
varying float swell;
varying vec2 incoming;
varying float marine;

void vertex(){
	// Metre grid at the observer, with stretching outer rings. The displacement
	// uses a deep water dispersion relation and stays anchored when driving.
	vec2 grid=VERTEX.xz;
	vec2 edge=max(abs(grid)-vec2(85.),vec2(0.))*.03558;
	VERTEX.xz=grid*.86+sign(grid)*pow(edge,vec2(7.))+floor(CAMERA_POSITION_WORLD.xz);
	vec2 p=VERTEX.xz;
	marine=smoothstep(960.,1390.,p.x);
	float distance_fade=length(p-CAMERA_POSITION_WORLD.xz);
	float scale=(.078+.922*marine)*(1.+.374*wet);
	vec2 deriv_sea;
	float peaks;
	vec2 curl;
	VERTEX+=swell_field(p,TIME,scale,distance_fade,peaks,deriv_sea,curl);
	incoming=curl;
	swell=peaks;
	tilt=deriv_sea;
	berth=basin(p);
	if(berth>.0){
		// Lower-energy waves within the breakwater. Same amplitudes
		// and frequencies as the moored hulls in Villages.update.
		vec2 local=p-vec2(1746.,-1256.);
		vec2 f=vec2(dot(local,vec2(.236,.137))+1.641*harbour_time,dot(local,vec2(.121,-.387))+1.991*harbour_time+1.74);
		vec2 l=vec2(.114,.047)*(1.+.654*wet);
		vec2 deriv=cos(f)*l;
		vec2 fall=vec2(.236,.137)*deriv.x+vec2(.121,-.387)*deriv.y;
		VERTEX.y=mix(VERTEX.y,dot(sin(f),l),berth);
		VERTEX.xz=mix(VERTEX.xz,p-.29*fall,berth);
		tilt=mix(tilt,fall,berth);
	}
	place=VERTEX;
}
void fragment(){
	vec2 p=place.xz;
	vec3 ray=normalize(place-CAMERA_POSITION_WORLD);
	float d=length(place-CAMERA_POSITION_WORLD);
	float offshore=smoothstep(169.,544.,d);
	vec2 branch=vec2(.946,.337);
	vec4 a=texture(chop,(p+branch*TIME*1.424)*vec2(.00663,.00481));
	vec4 b=texture(chop,(p.yx+TIME*vec2(-.421,.689))*.0228);
	vec4 c=texture(chop,(p+branch*TIME*.413)*vec2(.083,.064));
	vec4 threads=texture(chop,vec2(-p.y,p.x)*.177+vec2(.041,.094)*TIME);
	vec2 rim_uv=(p-vec2(998.5,-2048.5))/vec2(1280.,4096.);
	vec4 rim=texture(breakers,rim_uv);
	rim*=smoothstep(.0,.046,rim_uv.x)*(1.-smoothstep(.951,.999,rim_uv.x));
	float shore_m=148.*(1.-rim.r);
	float reef_m=69.*(1.-rim.g);
	float beach=clamp(rim.a*.76+rim.b*.32,0.,1.);
	float reef=1.-smoothstep(.05,43.,reef_m);
	float rip=sin(dot(p,vec2(.178,.068))+TIME*1.27+4.14*a.b);
	float wind=cos(dot(p,vec2(.118,-.076))+TIME*1.041+6.46*b.b);
	vec2 backwash=vec2(rip,wind)*(.116+.17*beach)+vec2(a.b,b.b)*.471;
	vec3 film=texture(froth,(p+branch*.697*TIME)*.0173+.041*backwash).rgb;
	vec3 bubbles=texture(froth,(p-branch*.186*TIME)*.0526+film.gb*.052).rgb;
	float fizz=texture(froth,p*.144+backwash*.043).r;
	float turbulence=film.g*.326+film.r*.217+bubbles.g*.219+bubbles.r*.123+fizz*.115;
	// White crests move shoreward, then refract around the skerries and
	// disperse into lacy patches of foam in the shallow band.
	float front=shore_m*.287-1.727*TIME+3.26*a.b+1.61*film.g-.69*rip;
	float wash=.5+.5*sin(front);
	float spur=smoothstep(.35,.91,wash*.746+.254*a.b);
	float noise_level=.274*a.b+.379*b.b+.181*c.a+.166*threads.a;
	float crest_signal=swell*.39+noise_level*.588+rip*.066+wind*.041;
	float whitecap=smoothstep(.629-.189*beach,.886-.225*beach,crest_signal);
	// Cellular strands drawn back along the shallows. Large ribbons slide
	// towards shore, the finer network drifts seaward between breakers.
	vec2 flow=vec2(dot(p,branch),dot(p,vec2(-branch.y,branch.x)));
	vec4 sheet=texture(filaments,flow*vec2(.0391,.0187)+vec2(.0233,.0021)*TIME+backwash*.097);
	vec3 wake=texture(filaments,flow.yx*vec2(.0224,.0261)+TIME*vec2(.001,-.0124)+backwash*.054).rgb;
	float veins=max(sheet.r,.56*sheet.g+.34*sheet.b);
	float ribbon=max(wake.r*.871,wake.g*.836+wake.b*.178);
	float confetti=smoothstep(.15,.923,max(veins,ribbon))*(.42+.5*film.g);
	float surface=turbulence*.806+noise_level*.189+.118*(a.a-.5);
	float vigour=.169*beach+.066*reef+.07*rim.b+(.182*spur-.044)*beach;
	float edge=1.-smoothstep(.18,6.12,shore_m+1.6*wind+2.17*rip);
	float top=smoothstep(.816,1.086,surface+vigour+.342*whitecap+.041*wet+.166*(fizz-.5)+.284*(sheet.a-.5));
	float lace=confetti*max(.628*beach,.437*whitecap)*smoothstep(.372,.681,surface+.91*vigour);
	float foam=clamp(.236*whitecap+top*(.56+.508*veins+.326*ribbon)+.45*edge+.011*beach+lace,0.,1.);
	// Break forward sheets with a wind-driven return flow. At sea,
	// individual crests are much narrower than the wash on the rocks.
	float stream=smoothstep(.592,.728,.596*noise_level+.225*a.a+.179*sheet.a);
	float comb=whitecap*mix(.672,1.,stream);
	foam=mix(foam*mix(.52,1.076,comb),min(1.,foam*1.112),beach);
	// The long swell crosses the short, steeper shore waves. Crests
	// topple over the front face and leave broken foam in their wake.
	vec2 swell_dir=vec2(.279,-.9603);
	vec2 windrow=vec2(dot(p,swell_dir),dot(p,vec2(.9603,.279)));
	vec4 bore=texture(filaments,windrow*vec2(.031,.0097)+vec2(.034,.003)*TIME+.031*backwash);
	float curl=incoming.x+.25*incoming.y;
	float flock=.417*film.r+.218*sheet.a+.254*bore.b+.111*fizz;
	float group=smoothstep(.311,.658,.399*a.b+.268*b.b+.218*film.r+.115*threads.a);
	float breaker=smoothstep(.939,1.172,curl+.514*(flock-.421)+.297*(a.b-.54)+.102*rip);
	float froth_strip=max(bore.r,.5*bore.b+.377*bore.g);
	float air_bubbles=smoothstep(.371,.693,turbulence+.214*froth_strip+.181*confetti);
	float lee=smoothstep(.23,.942,incoming.x-.322*incoming.y);
	float white=breaker*(.411+.481*air_bubbles+.443*froth_strip)+lee*(.124+.583*froth_strip)*air_bubbles;
	float shoal=.061+.94*(1.-smoothstep(38.,126.,shore_m))+.122*reef;
	white*=.114+1.092*group;
	float churn=smoothstep(.446,.784,1.049*surface+.427*veins+.328*ribbon)*(.193+.517*spur);
	float flooded=beach*churn+(.24+.198*wind)*lee*confetti;
	foam=clamp(foam*(.689+.285*beach)+(.611*white+.62*flooded)*shoal,.0,1.);
	// Aerated water travels back between two incoming breakers. Stretch
	// the detached cells along a moving front and warp the existing foam
	// with slower, opposing surface currents. The two signals operate in
	// world metres, across every beach including the outermost islands.
	vec2 silt=backwash.yx*.039+(a.rg-.5)*.046+(sheet.ag-.5)*.021;
	vec2 ebb=windrow*vec2(.0109,.00626)-TIME*vec2(.0031,-.0024)+silt;
	vec4 canals=texture(filaments,ebb);
	vec4 heads=texture(filaments,vec2(flow.x*.011,flow.y*.0177)+TIME*vec2(.008,-.001)-silt*.46);
	float net=.636*canals.r+.291*canals.g+.073*canals.b;
	float wash_front=smoothstep(.424,.875,.513*canals.a+.31*heads.r+.177*sheet.r+.18*(b.a-.5));
	float aerated=.71*net+.216*heads.r+.214*ribbon+.57*wash_front;
	float mesh=smoothstep(.238,.792,aerated+.314*(film.r-.5)+.193*(wind*.61+rip*.39));
	float boil=1.-smoothstep(.221,9.3,shore_m+1.39*rip+.85*wind);
	float inshore=1.-smoothstep(11.7,51.,shore_m+3.941*wind+2.7*rip);
	float middle=1.-smoothstep(131.,319.,shore_m);
	float foam_fan=(.56+.31*spur+.31*rim.b)*(.032*middle+.52*inshore+.257*reef);
	float broken=(.076+.828*mesh+.093*canals.a)*foam_fan;
	broken+=boil*(.451+.334*air_bubbles);
	float lip=smoothstep(.628,.99,whitecap)*(.684+.274*group+.188*heads.a);
	float crest=clamp(breaker*.69+lee*.227+.327*lip,.0,1.3);
	float sector=smoothstep(.242,.643,flock+.347*(a.a-.5)+.219*(heads.a-.5));
	float streak=(.224+.785*net+.219*air_bubbles+.583*sector)*crest;
	float outer=1.-smoothstep(142.,514.,d);
	float wake_streak=(.03+1.172*outer)*streak*(.26+.738*group);
	float fade_out=smoothstep(.12,.43,wet)*.291;
	float lace_mask=mix(.389,1.26,mesh);
	float shoal_foam=foam*(sea_grade.x+.041*lace_mask+fade_out);
	shoal_foam+=sea_grade.y*broken+sea_grade.z*wake_streak+.031*wash_front*outer;
	// Coherent foam persists on crests. In the troughs it breaks up
	// and exposes facets of darker water between the foam threads.
	float gathering=smoothstep(.031,.436,shoal_foam+.095*(mesh-.399));
	shoal_foam*=.176+.849*gathering;
	foam=clamp(mix(foam,shoal_foam,marine*(1.-berth)),.0,1.);
	foam*=marine*(1.-smoothstep(281.,680.,d));
	vec2 slope=(a.rg-.5)*.371+(b.gr-.5)*.379+(c.rg-.5)*.291+(threads.gr-.5)*.187;
	slope=(tilt+slope*mix(.284,1.,marine))*(1.-.728*offshore);
	float sheltered=1.;
	if(berth>.0){
		float row=clamp(round((p.y+1256.)/33.),-1.,1.);
		float dz=p.y+1256.-row*33.;
		vec2 delta=vec2(p.x-(p.x>1751.39?1758.46:1744.32),dz-sign(dz)*6.56);
		delta.y+=delta.x*(abs(row)>.5?.08:-.178);
		float bow=length(delta/vec2(5.888,1.947));
		float hull=1.-smoothstep(.733,1.82,bow);
		float jetty=(1.-smoothstep(2.24,5.336,abs(dz)))*(1.-smoothstep(1766.83,1770.13,p.x));
		float footing=1.-smoothstep(1727.46,1732.91,p.x);
		sheltered=1.-berth*max(max(hull*.834,jetty*.832),footing*.727);
		float seam=1.-smoothstep(.071,.232,abs(bow-1.+.087*(wind+rip)));
		float bubbles_lip=seam*smoothstep(.316,.804,turbulence)*.631;
		foam=mix(foam,.056*foam+bubbles_lip+footing*.267*film.b,berth);
		slope*=1.-berth*.514;
	}
	vec3 normal=normalize(vec3(-slope.x,1.,-slope.y));
	vec3 deep=vec3(.016,.047,.061);
	vec3 surf=vec3(.038,.091,.092);
	vec3 body=mix(deep,surf,.64*beach+.246*rim.b);
	body=mix(vec3(.029,.078,.073),body,marine)*(.284+.86*a.b+.281*b.g+.31*noise_level);
	// Short steep facets darken the backs of the longer waves. The deeper
	// channels stay blue-green below the reflected cloud layer.
	float glitter=.373*noise_level+.192*threads.r+.182*c.r+.132*heads.a+.121*sheet.a;
	float chine=clamp(.489*(rip+.72*wind)+2.21*(glitter-.485)+.414*(b.r-.483)+.362*(incoming.y-.51*incoming.x),-1.,1.);
	float grain=clamp(.57+1.637*(glitter-.491)+.337*(a.g-.5)+.412*(b.r-.5)+.147*chine,.0,1.);
	float energy=clamp(.637+.457*chine+.821*(grain-.513),.068,1.49);
	float lagoon=smoothstep(82.,158.,d)*(1.-smoothstep(451.,914.,d));
	float shimmer=mix(1.,energy,sea_grade.w*marine*(1.-berth)*(.639+.361*lagoon));
	body*=max(.096,shimmer)*mix(vec3(1.),vec3(1.07,1.184,1.016),marine*(1.-berth));
	body=mix(body,body*vec3(.317,.476,.513),berth)*sheltered;
	vec3 frothy=vec3(.721,.813,.867)*(.344+.631*turbulence+.176*bubbles.r+.327*veins+.233*ribbon);
	frothy*=.817+.225*max(normal.y,0.);
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	ALBEDO=mix(body,frothy,foam);
	ROUGHNESS=mix(.345+wet*.063+.068*c.r-.147*berth,.737,foam);
	SPECULAR=mix(.316,.168,foam);
	METALLIC=.028*(1.-foam);
	// The hazy horizon is directionally continuous with vault.gdshader.
	vec2 mist=banks(ray);
	float cloud=air_sea.a;
	float plume=smoothstep(.296,.824,mist.x+mist.y*.121)*cloud;
	float gaps=marine*cloud*(1.-berth)*(1.-smoothstep(.11,.689,wet));
	float region=clamp(mist_length*(1.434-.291*plume)*(1.+1.529*gaps),86.,2099.);
	float depth_fade=pow(smoothstep(53.,region,d),1.511+.397*gaps);
	float aerial=1.-smoothstep(.001,.028+.027*cloud+.015*plume-.039*gaps,-ray.y);
	aerial*=smoothstep(74.,215.,d)*marine;
	float opacity=max(depth_fade,aerial*(.531+.469*cloud));
	// Ragged, low-lying bands and local salt spray. Leave gaps where
	// individual breaking crests remain visible through the haze.
	float bank=smoothstep(.316,.719,mist.x+.16*mist.y);
	float banked=mix(.018,.183,bank)*cloud*smoothstep(105.,352.,d)*(1.-.966*gaps);
	// Spray obscures the foot of distant cliffs long before it covers
	// the open water. Use the same distance field as the breaking waves.
	float foot=(1.-smoothstep(2.,86.,shore_m))*smoothstep(124.,564.,d);
	banked+=gaps*(.053*smoothstep(55.,379.,d)+.667*foot);
	opacity=clamp(opacity+banked*(1.-opacity),.0,1.);
	// fog_disabled leaves the blend in scene-linear space. Suppress
	// direct highlights and environment response as transmittance drops.
	float pass_through=1.-opacity;
	ALBEDO*=pass_through;
	SPECULAR*=pass_through;
	METALLIC*=pass_through;
	// An off-screen view of just the working harbour. The weight falls
	// at the sea wall and at steep view angles, letting the body show through.
	vec4 harbour=vec4(0.);
	vec3 gleam=vec3(.0);
	if(mirror_strength>.01 && berth>.02 && d<106.){
		vec2 flicker=slope*.827+(b.rg-.5)*.136;
		harbour=pool_light(vec3(p.x,0.,p.y),threads.gb,flicker,d,.999);
		harbour.a*=berth*(1.-foam);
		float sheen=pow(max(0.,1.-max(0.,dot(-ray,normal))),2.43);
		float shine=harbour.a*(.058+sheen*.569);
		ALBEDO*=1.-shine*.754;
		gleam=harbour.rgb*shine*.619;
	}
	// Attenuate reflected skylight off the exposed coast. A transmitted
	// cyan component remains visible between the wind streaks.
	float open_water=marine*(1.-berth)*(1.-foam)*cloud*(1.-smoothstep(.185,.742,wet));
	open_water*=1.+.069*smoothstep(217.,461.,d);
	float shadow=clamp(.783+.214*bank+.461*(a.b-.5)+.399*(film.g-.5)-.194*chine,.0,1.);
	float extinction=min(.991,open_water*(.528+.494*shadow));
	vec3 undertow=vec3(.016,.052,.061)*min(1.,air_sea.g*1.42)*max(.071,shimmer);
	RADIANCE=vec4(harbour.rgb*.813+undertow*extinction,opacity+pass_through*max(harbour.a,extinction));
	vec3 air=shared_haze(ray,mist);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALBEDO=pow(max(ALBEDO,vec3(.00001)),vec3(.592));
		gleam+=open_water*vec3(.193,.229,.226)*min(1.,air_sea.g*1.52)*sqrt(max(.071,shimmer));
		air=pow(max(air,vec3(.00001)),vec3(.593));
	#endif
	EMISSION=gleam*pass_through+air*opacity;
}
