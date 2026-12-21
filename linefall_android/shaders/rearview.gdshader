shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D rear_map : source_color, repeat_disable, filter_linear;
uniform float side=0.;
void vertex(){
	// Apply the offset before projection to keep the overlay flush with
	// the actual mirror even in a bent door.
	VERTEX.z+=.00135;
}
void fragment(){
	vec2 local=UV-.5;
	float is_door=abs(side);
	vec2 field=mix(vec2(.762,.838),vec2(.393,.634),is_door);
	vec2 uv=vec2(.5-.296*side,.529)+local*field*vec2(-1.,1.);
	vec3 scene=texture(rear_map,clamp(uv,.001,.999)).rgb;
	float edge=1.-.275*dot(local,local);
	ALBEDO=scene*vec3(.817,.868,.885)*edge+vec3(.003,.004,.006);
}
