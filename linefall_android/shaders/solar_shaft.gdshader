shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, blend_add;

// Directional glare for the principal lens. Visibility of the finite disc
// and sky along a radial path are separate, so a pole, a tree or a lintel
// can interrupt the rays without an instantaneous full-frame flash.
uniform sampler2D occluders : hint_depth_texture, filter_nearest, repeat_disable;
uniform float sun_haze=0.;
uniform float daybreak=0.;
uniform vec3 direction = vec3(.8,.3,.2);
uniform vec4 flux = vec4(1.,.67,.33,1.);
varying vec3 centre;
varying vec2 angular_scale;

void vertex(){
	vec4 source=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*direction,0.);
	centre=vec3(.5+.5*source.xy/max(source.w,.001),source.w);
	angular_scale=abs(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1]))*.5;
	bool outside=source.w<.09 || max(abs(centre.x-.5),abs(centre.y-.5))>2.91;
	POSITION=outside ? vec4(3.,3.,1.,1.) : vec4(VERTEX.xy,1.,1.);
}

float skylight(vec2 p){
	return 1.-step(.000001,textureLod(occluders,p,0.).x);
}

void fragment(){
	vec2 origin=centre.xy;
	vec2 edge=min(origin,1.-origin);
	float front=smoothstep(.35,.76,centre.z)*smoothstep(-.043,.037,min(edge.x,edge.y));
	vec2 delta=SCREEN_UV-origin;
	float r=length(delta/angular_scale);
	float light=.0;
	if(front>.0001 && r<.91){
		vec2 offset=vec2(1.,0.);
		float disc=0.;
		// Golden angle distribution across the sun and its aureole.
		for(int j=0;j<16;j++){
			offset=mat2(vec2(-.73737,.67549),vec2(-.67549,-.73737))*offset;
			float k=float(j)+.5;
			disc+=skylight(origin+offset*angular_scale*(.0011+.0012*k));
		}
		disc*=.0625;
		float aperture=smoothstep(.0,.73,disc);
		float lobe=0.;
		if(aperture>.001){
			float jitter=fract(52.982*.999*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
			for(int i=0;i<20;i++){
				float u=(float(i)+jitter)*.05;
				vec2 sample_point=origin+delta*(.068+u*.932);
				lobe+=skylight(sample_point);
			}
			lobe*=.05;
		}
		float depth=textureLod(occluders,SCREEN_UV,0.).r;
		float distance_gate=1.-smoothstep(.003,.026,depth);
		float scattering=(.038+.217*lobe)*exp(-r*4.83)*(.55+.45*distance_gate);
		float aureole=(.119*exp(-r*3.47)+.672*exp(-r*14.77)+2.28*exp(-r*43.2))*disc;
		// Fine foliage breaks up the direct disc. The wider aureole still
		// illuminates the nearby air through the gaps between the leaves.
		float crown=mix(disc,sqrt(disc),.74);
		float corona=crown*daybreak*(.271*exp(-r*3.48)+1.71*exp(-r*12.23)+3.36*exp(-r*35.05));
		light=(scattering*aperture*(1.+daybreak*.746)+aureole+corona)*(1.-smoothstep(.58,.91,r))*front;
	}
	// Single scattering from dust and humidity seen against the solar
	// direction. Use view distance to avoid a veil on nearby paintwork.
	float depth_z=textureLod(occluders,SCREEN_UV,0.).x;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth_z=depth_z*2.-1.;
	#endif
	vec4 point=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth_z,1.);
	vec3 d=normalize(point.xyz);
	float length_m=length(point.xyz)/max(.000001,point.w);
	float facing=max(dot(mat3(VIEW_MATRIX)*direction,d),.0);
	float phase=pow(facing,10.);
	float far_air=1.-exp(-.00234*max(length_m-12.,0.));
	float lateral=smoothstep(.044,.36,centre.z);
	float particulate=phase*far_air*(.846+.217*phase)*lateral;
	float sky=1.-smoothstep(334.,1578.,length_m);
	light+=particulate*sky;
	float dust=pow(facing,4.23)*(1.-exp(-.0096*max(length_m-7.,0.)));
	light+=dust*sun_haze*sky*lateral*(.237+daybreak*.268);
	light+=daybreak*pow(facing,4.)*sky*lateral*smoothstep(29.,142.,length_m)*.288;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// The compatibility framebuffer has no HDR halo. Sample the
		// open sky around a partially obscured sun before tonemapping.
		if(daybreak>.01 && r<.739){
			vec2 orbit=vec2(1.,0.);
			float rim=0.;
			for(int k=0;k<12;k++){
				orbit=mat2(vec2(-.73737,.67549),vec2(-.67549,-.73737))*orbit;
				rim+=skylight(origin+orbit*angular_scale*(.021+.006*float(k)));
			}
			float nearby=smoothstep(-.182,.018,min(edge.x,edge.y))*lateral;
			float visibility=smoothstep(.3,5.,rim)*nearby;
			light+=daybreak*visibility*(.28*exp(-r*4.1)+.67*exp(-r*12.32)+1.126*exp(-r*31.4));
		}
	#endif
	ALBEDO=flux.rgb*light*mix(vec3(1.),vec3(1.11,.919,.739),daybreak);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALBEDO*=mix(vec3(1.),vec3(1.29,1.79,2.88),daybreak);
	#endif
	ALPHA=flux.a;
}
