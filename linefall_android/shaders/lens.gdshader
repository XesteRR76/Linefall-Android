shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D pixels:hint_screen_texture,filter_linear_mipmap,repeat_disable;
uniform sampler2D depthmap:hint_depth_texture,filter_nearest,repeat_disable;
uniform float focus=5.;
uniform float strength=.43;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment() {
	float z=textureLod(depthmap,SCREEN_UV,0.).r;
	vec3 ndc=vec3(SCREEN_UV*2.-1.,mix(CLIP_SPACE_FAR,1.,z));
	vec4 q=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float dist=-q.z/q.w;
	float circle=smoothstep(.04,1.,abs(1.-focus/max(.1,dist)));
	vec2 spread=vec2(1.)/VIEWPORT_SIZE*VIEWPORT_SIZE.y*(strength*circle*.0105);
	float mip=log2(1.+spread.y*VIEWPORT_SIZE.y*.622);
	vec3 color=textureLod(pixels,SCREEN_UV,mip).rgb*.25;
	for (int j=0;j<6;j++){
		float a=TAU*float(j)/6.;
		color+=textureLod(pixels,SCREEN_UV+spread*vec2(cos(a),sin(a)),mip).rgb*.125;
	}
	ALBEDO=color;
	ALPHA=1.;
}

