shader_type spatial;
render_mode cull_disabled;
void fragment(){
	if(!FRONT_FACING)NORMAL=-NORMAL;
	float fresnel=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	vec3 world_ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float sky=smoothstep(-.052,.13,world_ray.y);
	vec3 transmission=mix(vec3(.062,.092,.097),vec3(.571,.716,.777),sky);
	ALBEDO=mix(COLOR.rgb,transmission,.74);
	METALLIC=.624+.304*fresnel;
	ROUGHNESS=.071+.067*sky;
	SPECULAR=.816;
	EMISSION=transmission*(.037+.402*fresnel);
}
