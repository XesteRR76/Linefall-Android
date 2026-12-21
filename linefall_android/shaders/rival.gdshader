shader_type spatial;
render_mode depth_prepass_alpha, cull_back;
uniform vec4 neon:source_color;
void fragment() {
	float camera_distance=length(VERTEX);
	if(camera_distance<1.87) discard;
	float rim=pow(1.-max(dot(NORMAL,VIEW),.0),2.);
	ALBEDO=mix(COLOR.rgb,neon.rgb,.34);
	EMISSION=neon.rgb*(.33+1.17*rim);
	ALPHA=(.23+.34*rim+.052*sin(FRAGCOORD.y*1.96))*smoothstep(1.9,5.13,camera_distance);
	ROUGHNESS=.36;
}
