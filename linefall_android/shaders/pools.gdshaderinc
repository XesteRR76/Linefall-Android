uniform sampler2D mirror_map : source_color, repeat_disable, filter_linear;
uniform vec3 mirror_origin;
uniform vec3 mirror_view;
uniform vec4 mirror_x;
uniform vec4 mirror_y;
uniform float mirror_strength=0.;
// Reproject the wet surface onto the camera reflected at tyre contact height.
vec4 pool_light(vec3 world,vec2 middle,vec2 n,float dist,float mirror){
	vec3 rel=world-mirror_origin;
	float depth=dot(rel,mirror_view);
	vec2 uv=vec2(dot(rel,mirror_x.xyz)*mirror_x.w,dot(rel,mirror_y.xyz)*mirror_y.w)/max(.1,depth)+.5;
	uv+=vec2(middle.r-.5,(middle.g-.5)*2.)*.012+n*vec2(.064,.142);
	float frame=smoothstep(.002,.04,min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y)));
	vec4 scene=texture(mirror_map,uv);
	float limit=smoothstep(.25,1.22,depth)*(1.-smoothstep(41.,102.,dist));
	float filter_mask=frame*mirror_strength*limit*(.176+.81*mirror);
	return vec4(scene.rgb*1.058,scene.a*filter_mask);
}
