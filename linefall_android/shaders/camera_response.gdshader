shader_type canvas_item;
render_mode unshaded,blend_disabled;

// Single display-space pass after the temporal resolve. Use the same
// luminance detail on all channels to preserve hue on narrow highlights.
uniform sampler2D resolved : hint_screen_texture,filter_linear,repeat_disable;
// Centre gain, sample radius in a 1440p frame, sparkle rejection,
// and the slope of the exposure shoulder. Controlled continuously by the sky.
uniform vec4 curve=vec4(.795,2.127,.433,.076);
uniform float bounce=0.;
uniform float travel=0.;
uniform vec4 controls=vec4(1.,.0,.0,1.);

float value(vec3 sample_rgb){
	return dot(sample_rgb,vec3(.236,.696,.068));
}
vec3 exposed(vec2 p){
	return textureLod(resolved,p,.0).rgb;
}
float energy(vec2 p){
	return value(exposed(p));
}
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 s=SCREEN_PIXEL_SIZE;
	vec3 centre=exposed(uv);
	float c=value(centre);
	vec4 small=vec4(energy(uv+vec2(s.x,0.)),energy(uv-vec2(s.x,0.)),
		energy(uv+vec2(0.,s.y)),energy(uv-vec2(0.,s.y)));
	float hi=max(max(small.x,small.y),max(small.z,small.w));
	float lo=min(min(small.x,small.y),min(small.z,small.w));
	vec2 wide=s*mix(1.47,curve.y,smoothstep(530.,1450.,1./s.y));
	vec4 outer=vec4(energy(uv+wide),energy(uv-wide),
		energy(uv+vec2(-wide.x,wide.y)),energy(uv-vec2(-wide.x,wide.y)));
	float core=c-dot(small,vec4(.25));
	float medium=c-dot(outer,vec4(.25));
	float contrast=max(hi,c)-min(lo,c);
	float response=.147+.853*(1.-smoothstep(.067,.337,contrast));
	response*=.689+.311*smoothstep(.021,.162,c);
	// Distinguish isolated sub-pixel twigs and flecks of grit from
	// edges that continue into the surrounding image. A little broader
	// modulation gives masonry texture without bright dots in the shadows.
	float stray=abs(c-clamp(c,lo,hi));
	float slope=abs(small.x-small.y)+abs(small.z-small.w);
	float sparkle=smoothstep(.011,.078,max(stray,abs(core)*.713-slope*.166));
	// A power line or the edge of a sunlit wall can enter the wide
	// kernel before it enters the central cross. Suppress the bright
	// contour that the outer samples alone would add to smooth sky.
	vec4 spread=abs(vec4(c)-outer);
	float border=max(max(spread.x,spread.y),max(spread.z,spread.w));
	float isolated=smoothstep(.112,.392,border)*(1.-smoothstep(.012,.194,contrast));
	medium*=1.-.812*isolated;
	float detail=(core*curve.x+medium*(.409+(1.146-curve.x)*.587))*(1.-curve.z*sparkle);
	float edge=clamp(detail*response,-min(.102,.389*c+.009),min(.111,.384*(1.-c)+.01));
	// The fast near field sweeps across the sides of the frame. Let the
	// temporal filter smooth those details more strongly at speed.
	float edge_speed=smoothstep(.062,.445,abs(uv.x-.5))*smoothstep(.064,.738,uv.y);
	float peripheral=1.-(.11+.653*travel)*edge_speed;
	float clip_detail=1.-.346*smoothstep(.082,.27,contrast);
	centre+=edge*controls.x*peripheral*clip_detail;
	// Meter the upper midtones independently. Keep shadows soft on the
	// cold coast and preserve warm street highlights into the evening.
	float sun=controls.y;
	float day=controls.z;
	float salt=controls.w;
	float print_light=(.83-.62*salt)*day;
	centre+=(c-.456)*smoothstep(.015,.273,c)*(1.-smoothstep(.621,.989,c))*print_light*curve.w;
	float shoulder=smoothstep(.121,.762,c)*(1.-smoothstep(.784,.987,c));
	centre+=vec3(.043,.042,.044)*shoulder*salt*day;
	centre+=vec3(.053,.032,.006)*shoulder*sun;
	centre+=vec3(.0072,.0123,.0168)*(1.-smoothstep(.0,.262,c))*day;
	centre+=vec3(.022,.038,.036)*(1.-smoothstep(.0,.119,c))*salt*day;
	centre+=vec3(.034,.009,-.0071)*smoothstep(.013,.267,c)*(1.-smoothstep(.372,.706,c))*bounce;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// In the low dynamic range buffer, boost clear, blue parts of
		// the sky separately from the warm sunlit cloud and the ground.
		float pale=smoothstep(.363,.738,c)*(1.-smoothstep(.867,1.,c))*day;
		float blue=smoothstep(.031,.145,centre.b-centre.r);
		float clear=smoothstep(.15,.83,sun);
		centre+=mix(vec3(.002,.003,.009),vec3(.028,.009,.028+.035*clear),blue)*pale;
		centre+=vec3(.008,.010,.013)*smoothstep(.17,.61,c)*day;
		centre+=vec3(.036,.024,.016)*smoothstep(.288,.583,c)*bounce;
		centre+=vec3(.018,.021,.022)*(1.-smoothstep(.073,.323,c))*day;
		centre=mix(centre,vec3(value(centre)),(.061+.078*blue)*pale);
	#endif
	float falloff=length((uv-vec2(.5,.453))*vec2(1.052,.948));
	centre*=1.-.092*smoothstep(.319,.856,falloff);
	COLOR=vec4(clamp(centre,vec3(.0),vec3(1.)),1.);
}
