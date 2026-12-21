shader_type spatial;
// Use the visible surface within a small receiver about the wheel contacts.
// No plane can pass through all four wheels on a crest or a cambered bend.
// The far faces cover the whole receiver even with the eye just inside it.
render_mode unshaded,cull_front,depth_test_disabled,depth_draw_never,fog_disabled;
uniform sampler2D opaque_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform vec2 half_extent=vec2(1.45,3.54);
uniform vec2 tyres=vec2(.55,.401);
uniform float opacity=.951;
uniform float fade_end=0.;
uniform float extra_axle=4.;
varying flat vec3 centre;
varying flat vec3 lateral;
varying flat vec3 vertical;
varying flat vec3 longitudinal;

void vertex(){
	centre=MODELVIEW_MATRIX[3].xyz;
	lateral=MODELVIEW_MATRIX[0].xyz;
	vertical=MODELVIEW_MATRIX[1].xyz;
	longitudinal=MODELVIEW_MATRIX[2].xyz;
}
void fragment(){
	float depth=textureLod(opaque_depth,SCREEN_UV,0.).x;
	if(OUTPUT_IS_SRGB)depth=depth*2.-1.;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	vec3 p=view.xyz/max(.000001,view.w)-centre;
	float y=dot(p,vertical);
	float height=smoothstep(-.332,-.107,y)*(1.-smoothstep(.043,.123,y));
	float along=dot(p,longitudinal);
	vec2 d=abs(vec2(dot(p,lateral),along))/half_extent;
	float b=length(d*d);
	float core=1.-smoothstep(.331,.762,b);
	float fade=1.-smoothstep(.278,1.,b);
	float wheel_z=min(abs(d.y-tyres.y),abs(along/half_extent.y-extra_axle));
	vec2 wheel=vec2(d.x-tyres.x,wheel_z)*vec2(4.3,8.6);
	float contact=(1.-smoothstep(.194,1.,length(wheel)))*smoothstep(-.19,-.067,y);
	ALBEDO=vec3(.003,.005,.006);
	float attenuation=opacity*height*clamp(.489*fade+.521*core+.799*contact,0.,1.);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// Blend on the LDR target in display space, including the toe.
		ALBEDO=vec3(.029,.039,.043);
		attenuation=1.-pow(max(1.-attenuation,.001),.629);
	#endif
	if(fade_end>0.)attenuation*=1.-smoothstep(.671*fade_end,fade_end,length(centre));
	ALPHA=attenuation;
}
