// Shared displacement field. Heights are equivalent on both sides of the waterline.
uniform sampler2D chop : repeat_enable, filter_linear_mipmap_anisotropic;
vec3 swell_field(vec2 p,float clock_s,float scale,float distance_fade,out float swell_out,out vec2 slope_out,out vec2 curl){
	vec3 delta;
	vec4 wave_number=vec4(.134,.279,.417,.661);
	vec4 x=vec4(.279,.981,.894,.956);
	vec4 z=vec4(-.9603,-.198,.448,.293);
	vec4 phase=(x*p.x+z*p.y)*wave_number+sqrt(9.81*wave_number)*clock_s+vec4(1.63,2.1,1.14,4.91);
	vec4 distortion=textureLod(chop,p*.0035+vec2(.003,-.002)*clock_s,1.).brab;
	phase+=distortion*vec4(3.393,3.913,2.614,5.55);
	vec4 trough=sin(phase);
	vec4 crest=cos(phase);
	curl=vec2(trough.x,crest.x);
	vec4 intensity=vec4(.634,.647,.378,.181);
	// The longer period wave arrives in packets, with lower troughs
	// at the two ends of each stretch of breaking water.
	intensity.x*=.63+.617*distortion.z+.273*distortion.g;
	intensity*=1.-smoothstep(vec4(217.,158.,112.,94.),vec4(528.,397.,333.,262.),vec4(distance_fade));
	vec4 focused=.5+.5*trough;
	swell_out=dot(pow(focused,vec4(3.35)),vec4(.248,.681,.491,.476));
	vec4 amp=intensity*scale;
	delta.y=dot(amp,trough)+.372*scale*pow(max(0.,swell_out-.64),2.);
	delta.xz=-vec2(dot(amp*x,crest),dot(amp*z,crest))*.741;
	slope_out=vec2(dot(amp*x*wave_number,crest),dot(amp*z*wave_number,crest));
	return delta;
}
vec3 surface_wave(vec2 p,float clock_s,float scale,float distance_fade,out float swell_out,out vec2 slope_out){
	vec2 curl;
	return swell_field(p,clock_s,scale,distance_fade,swell_out,slope_out,curl);
}
