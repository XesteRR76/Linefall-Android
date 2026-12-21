shader_type sky;
#include "res://shaders/horizon.gdshaderinc"
// Each panorama contains the top hemisphere only. Directional lighting and
// the visible sun share one ephemeris, independent of the cloud texture.
uniform sampler2D cumulus : repeat_enable, filter_linear_mipmap;
uniform sampler2D light_day : repeat_disable, filter_linear_mipmap;
uniform sampler2D light_cloud : repeat_disable, filter_linear_mipmap;
uniform sampler2D light_dusk : repeat_disable, filter_linear_mipmap;
uniform sampler2D light_night : repeat_disable, filter_linear_mipmap;
uniform float uplift=0.;
uniform vec3 sun_path=vec3(.44,.59,-.65);
uniform float day=1.;
uniform float twilight=0.;
uniform float overcast=.19;
uniform float wind=0.;
uniform float lightning=0.;
uniform float marine=0.;
const float INV_TAU=.15915494309;
void sky() {
	vec3 d=EYEDIR;
	float h=max(d.y,0.);
	float phi=atan(d.z,d.x);
	float az=atan(sun_path.z,sun_path.x);
	float u=(phi-az)*INV_TAU;
	float v=acos(min(h,1.))*.636619772;
	float drift=wind*.17;
	float near_sun=max(dot(d,sun_path),0.);
	float clouds=smoothstep(.22,.793,overcast);
	float dusk=smoothstep(.16,.924,twilight);
	vec3 noon=textureLod(light_day,vec2(fract(u+.5996+drift),v),0.).rgb;
	vec3 evening=textureLod(light_dusk,vec2(fract(u+.5996+drift*.7),v),0.).rgb;
	vec3 grey=textureLod(light_cloud,vec2(fract(u+.5815+drift*1.1),v),0.).rgb;
	vec3 starlight=textureLod(light_night,vec2(fract(phi*INV_TAU+.51+wind*.023),v),0.).rgb;
	noon*=vec3(.917,1.017,1.137)*1.221;
	float blue_distance=clamp(.26+h*2.42,0.,1.);
	float rays=smoothstep(.038,.273,noon.b-noon.r);
	vec3 dome=mix(vec3(1.071,1.419,1.911),vec3(.151,.524,1.129),blue_distance);
	noon=mix(noon,dome,rays*.77);
	noon=mix(noon,dome,mix(.071,.353,blue_distance));
	evening=evening*vec3(1.17,.837,.594)+vec3(.137,.069,.032)*(1.-h);
	float squall=smoothstep(.684,.99,overcast);
	grey*=mix(vec3(1.102,1.107,1.1),vec3(.46,.51,.51),squall);
	grey=mix(grey,vec3(dot(grey,vec3(.251,.67,.079))),.26);
	// The cloud bank moves with the prevailing wind. Clipped panoramas
	// supply bounced light while the disc, rims and glare track the sun.
	vec2 cu=vec2(phi*INV_TAU+.343+wind*.043,clamp(v,.001,.999));
	vec4 puffs=textureLod(cumulus,cu,0.);
	vec2 scattered=puffs.rg;
	scattered.x*=1.-.767*uplift;
	vec2 billows=textureLod(cumulus,cu+vec2(.159+wind*.014,0.),0.).ba;
	// A broken, rain-bearing sheet absorbs the high sun. Brighter
	// cloud bases light the street even when the solar disc is hidden.
	float storm=smoothstep(.701,.839,overcast)*(1.-.678*smoothstep(.856,.994,overcast));
	float nimbus=.63*billows.x+.22*scattered.x+.15*billows.y;
	vec3 blanket_grey=vec3(.937,.983,1.054)*(.965-.461*nimbus);
	vec3 rain_grey=grey*.825+blanket_grey*.517;
	rain_grey=rain_grey/(1.+max(vec3(0.),rain_grey-.649)*.561);
	grey=mix(grey,rain_grey,storm*day);
	float early=smoothstep(.03,.65,twilight);
	float shape=smoothstep(.126,.567,h);
	float weight=clamp(.13+.64*early+.137*shape,.0,1.);
	float solar=pow(near_sun,7.);
	weight*=1.-.684*uplift;
	dome*=mix(vec3(1.),vec3(.69,1.087,1.194),uplift);
	vec3 cloud_colour=mix(vec3(1.,1.018,1.042),vec3(1.51,1.062,.74),early*(.56+.44*solar));
	float sunlit=1.+solar*.429;
	vec3 dawn=mix(dome,vec3(1.558,1.103,.778),(.24+.232*solar)*(1.-smoothstep(.0,.548,h)));
	vec3 upper=mix(dome,dawn,early)*mix(vec3(1.),vec3(.633,.733,.878),early*(1.-solar*.48));
	upper=mix(upper,cloud_colour*sunlit*(.64+2.42*scattered.y*scattered.y),scattered.x*(1.-weight*.66));
	upper=mix(upper,cloud_colour*sunlit*(.671+2.114*billows.y*billows.y),billows.x*weight);
	vec3 panorama=mix(noon,evening,dusk);
	// Between broken banks of low cloud keep the blue daylight visible
	// away from the much warmer aureole at the start and end of day.
	float opening=early*(1.-smoothstep(.82,.994,near_sun))*smoothstep(.028,.262,h);
	vec3 skylight=mix(vec3(.71,1.055,1.349),vec3(.143,.436,.852),smoothstep(.06,.384,h));
	upper=mix(upper,skylight,.927*opening*(1.-.458*scattered.x));
	vec3 clear=mix(upper,min(panorama,vec3(3.43)),(.164+.174*early*solar)*(1.-opening*.694));
	clear=mix(clear,min(panorama,vec3(2.)),smoothstep(.918,.997,h));
	vec3 sky=mix(clear,grey*mix(vec3(1.),vec3(.88,.652,.583),twilight*.72),clouds);
	vec3 rim=mix(vec3(1.53,1.67,1.88),vec3(1.51,1.031,.714),twilight);
	rim=mix(rim,vec3(.885,.999,1.068),clouds);
	sky=mix(sky,rim,(1.-smoothstep(.0,.174,h))*(.147+marine*.267));
	vec3 sun=mix(vec3(1.,.945,.84),vec3(1.,.536,.206),twilight);
	float glow=pow(near_sun,19.)*.169+pow(near_sun,125.)*.488+pow(near_sun,1020.)*2.624;
	sky+=sun*(glow+smoothstep(.99993,.999985,near_sun)*16.)*(1.-clouds*.996)*(1.-overcast*.463);
	float lunar=max(dot(d,-sun_path),0.);
	vec3 night=starlight*vec3(.396,.58,.915)+vec3(.012,.021,.036)*(1.-h);
	night+=vec3(.64,.756,1.)*(pow(lunar,216.)*.147+smoothstep(.999877,.999941,lunar)*1.08);
	night=mix(night,grey*vec3(.031,.047,.067)+vec3(.005,.007,.011),clouds);
	vec3 color=mix(night,sky,day);
	color=mix(color,vec3(.073,.071,.061)*(.035+.964*day),smoothstep(.0,.211,-d.y));
	color+=vec3(.557,.675,.913)*lightning;
	vec2 bank=banks(d);
	float blanket=.089+.056*bank.y+.177*air_sea.a*(.41+bank.x);
	float softness=1.-smoothstep(.0,blanket,h);
	color=mix(color,shared_haze(d,bank),softness*(.046+.954*marine)*(1.-smoothstep(.023,.193,-d.y)));
	float halo=pow(near_sun,412.)*.882+pow(near_sun,9464.)*13.8;
	color+=sun*halo*(1.-clouds)*day;
	if(AT_CUBEMAP_PASS)color=min(color,vec3(4.));
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		color=pow(max(color,vec3(.00001)),vec3(.593));
		// Keep the low-dynamic-range attachment below saturation.
		// Compress only the luminous crests, keeping the sun at white.
		if(!AT_CUBEMAP_PASS){
			float y=dot(color,vec3(.23,.684,.086));
			float top=max(.0,y-.756);
			float mapped=min(y,.756)+.294*(1.-exp(-3.02*top));
			color*=mapped/max(y,.00001);
		}
	#endif
	COLOR=color;
}
