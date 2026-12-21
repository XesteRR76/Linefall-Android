shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, blend_mix;
// Integrate salt haze through the part of the viewing ray lying in front
// of opaque geometry. Each stratum is advected in world space. Wave-exposed
// inlets and the cut through the shallows contribute a separate low sheet.
#include "res://shaders/horizon.gdshaderinc"
uniform sampler2D breakers : repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 air_controls=vec3(1.,.0,1.);
uniform sampler2D mist_floor : repeat_disable, filter_linear;
uniform vec4 hill_fog=vec4(0.);
uniform float upslope=.0;

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

void fragment(){
	float depth=textureLod(depth_map,SCREEN_UV,0.).r;
	vec2 ndc=SCREEN_UV*2.-1.;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth=depth*2.-1.;
	#endif
	vec4 reconstructed=INV_PROJECTION_MATRIX*vec4(ndc,depth,1.);
	vec3 delta=mat3(INV_VIEW_MATRIX)*reconstructed.xyz/max(.000001,reconstructed.w);
	float dist=min(length(delta),425.);
	vec3 ray=normalize(delta);
	float bank=.0;
	float cloud_mass=.0;
	float damp=air_sea.a;
	float storm=air_controls.y;
	float oceanic=air_controls.z*damp*(1.-smoothstep(.06,.434,storm));
	if(dist>13.){
		float near_d=13.;
		vec2 wind=vec2(air_time,-.648*air_time);
		for(int j=0;j<10;j++){
			float k=float(j)+1.;
			float far_d=min(dist,13.+k*(7.2+3.4*k));
			float centre=mix(near_d,far_d,.471);
			vec3 p=CAMERA_POSITION_WORLD+ray*centre;
			float a=textureLod(fibres,p.xz*.00211+wind+p.y*vec2(.00062,-.0031),3.7).r;
			float b=textureLod(fibres,p.zx*.00413+wind.yx*1.63-p.y*vec2(.0037,.00272),3.2).g;
			vec4 shoals=textureLod(breakers,(p.xz+vec2(-998.5,2048.5))/vec2(1280.,4096.),2.54);
			float reef=(1.-smoothstep(.864,.999,shoals.r))*shoals.a+.28*shoals.g;
			float brine=1.-smoothstep(4.,38.+19.*a,p.y);
			float low=1.-smoothstep(3.,16.+21.*b+12.*storm,p.y);
			float drift=smoothstep(.35,.68,.718*a+.282*b);
			float mist=.153+.348*drift+.176*brine+low*reef*(.416+drift*1.27);
			// Wind shears the top of the marine layer into narrow banks.
			// Air remains clear between banks, even close to the surf line.
			float tail=smoothstep(.561,.709,.731*a+.269*b);
			mist+=.991*brine*tail+.417*tail*low;
			// Wind rows form where fog lifts from the offshore current.
			// Advect the denser rolls through the world with the low cloud.
			float sea=smoothstep(1901.,1997.,p.x)*oceanic;
			float crosswind=dot(p.xz,vec2(.858,.514))+.252*p.y+air_time*271.;
			crosswind+=28.*(a-.5)+23.*(b-.5);
			float span=abs(fract((crosswind-1819.5)/302.+.5)-.5)*302.;
			float streak=(1.-smoothstep(3.+13.*b,24.+15.*a,span))*smoothstep(1976.,2078.,p.x);
			float ragged=.61+.88*drift+.72*tail;
			mist=mix(mist,.128*mist+.029+streak*ragged*3.863*brine,sea);
			mist*=1.-smoothstep(36.+78.*a,160.,p.y);
			// Close air picks up a little sky light on exposed upper banks.
			// Further out, colder spray rises in layers by the distant shoals.
			float lifted=smoothstep(12.,32.,p.y)*(1.-smoothstep(41.,68.,p.y));
			float salt=smoothstep(215.,418.,centre)*(1.-smoothstep(8.,53.,p.y));
			mist+=sea*(lifted*(.184+.387*drift)*(1.-smoothstep(17.,66.,centre))+
				salt*(.514+.624*drift)*smoothstep(1863.,1973.,p.x));
			// Sea fog pools along distant stacks, then decays out to sea.
			// Shore distance follows the bathymetry even for steep islands.
			float lip=smoothstep(.031,.887,shoals.r+.134*(b-.5));
			float gulf=1.-smoothstep(27.+23.*b,75.+19.*a,p.y);
			float gaps=smoothstep(.263,.76,.62*a+.38*b);
			float far_haze=smoothstep(181.,408.,centre)*gulf*(.593+.83*gaps);
			mist+=sea*far_haze*(.118+4.413*lip);
			bank+=(far_d-near_d)*mist;
			if(hill_fog.a>.00001 && far_d>28.){
				// Morning mist nestles over depressions, clipping to the first
				// opaque surface in front of the viewer. Units are metres.
				float ground=textureLod(mist_floor,(p.xz+2001.25)/4002.5,0.).r*510.-32.;
				float alt=p.y-ground;
				float lee=.58*a+.42*b;
				float shear=textureLod(fibres,p.xz*.0117+p.y*vec2(.0171,-.002)+wind*.883,3.8).b;
				float base=11.+(b-.5)*17.+(shear-.5)*8.;
				float lift=.257+.743*smoothstep(-5.,base+2.,alt);
				float bank_top=16.+47.*lee+21.*(shear-.5);
				float layer=lift*(1.-smoothstep(bank_top*.493,bank_top,alt));
				float eddy=smoothstep(.367,.647,.414*a+.347*b+.239*shear);
				float fog=layer*(.176+2.945*eddy*eddy)+.086*lift;
				if(upslope>.0001){
					// Low clouds form in the upslope flow when the canopy rises
					// above the condensation level. The wooded valley below
					// keeps a much longer sight line underneath the cloud.
					vec2 advection=wind*.921;
					float tuft=textureLod(fibres,p.zx*.0084+p.y*vec2(.0021,-.002)+advection+.058*vec2(a,b),3.49).r;
					float tooth=smoothstep(.351,.662,.312*a+.267*b+.421*tuft);
					float lifting=smoothstep(34.38,51.981,p.y+18.6*(lee-.5)+9.763*(tuft-.5));
					float rim=smoothstep(.384,.613,.407*lee+.214*shear+.379*tuft);
					float strand=.625+1.664*rim*rim+.337*eddy;
					// Leave room between the ground fog and the cloud base.
					// The cold rolls dissipate above the boundary layer.
					float crest=1.-smoothstep(27.+tuft*16.,85.+a*24.,alt);
					fog=mix(fog,fog*.182+lifting*strand*3.767*crest*(.428+.98*tooth),upslope);
				}
				cloud_mass+=max(.0,far_d-max(near_d,28.))*fog;
			}
			near_d=far_d;
			if(far_d>=dist)break;
		}
	}
	float opacity=(1.-exp(-bank*air_controls.x))*air_controls.z;
	float cosine=max(.0,dot(air_sun,ray));
	float solar=pow(cosine,12.)*.291*(1.-damp);
	vec3 colour=air_sea.rgb*(.791+solar-.027*oceanic*smoothstep(193.,407.,dist))*vec3(1.026,1.011,.983);
	// Composite landward mist in front of the distant sea bank.
	float stratus=1.-exp(-cloud_mass*hill_fog.a);
	float blend=opacity*(1.-stratus)+stratus;
	colour=mix(colour,hill_fog.rgb,stratus/max(.0001,blend));
	opacity=blend;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		colour=pow(max(colour,vec3(.00001)),vec3(.593));
	#endif
	ALBEDO=colour;
	ALPHA=opacity;
}
