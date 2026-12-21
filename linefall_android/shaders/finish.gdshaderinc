// Shared material tile lookup. Atlas tiles have a 1/64 wrap gutter.
// Gradients use unwrapped coordinates so that mip selection is continuous.
vec2 tile_base(float id){
	return floor(vec2(mod(id,4.0),id*.25))*.25;
}
vec4 tile_fetch(sampler2D source_map,float id,vec2 coord) {
	vec2 uv=tile_base(id)+(fract(coord)*.96875+.015625)*.25;
	vec2 dx=dFdx(coord)*.2421875;
	vec2 dy=dFdy(coord)*.2421875;
	// At high mip levels, blend towards the mean of this tile. The gutter
	// protects close-ups but cannot cover repeated details on distant hills.
	vec4 detail=textureGrad(source_map,uv,clamp(dx,vec2(-.004),vec2(.004)),clamp(dy,vec2(-.004),vec2(.004)));
	float area=max(length(dx),length(dy));
	float distant=smoothstep(.0055,.036,area);
	vec4 distant_color=textureLod(source_map,tile_base(id)+vec2(.125),9.);
	return mix(detail,distant_color,distant);
}
float sat1(float x){return clamp(x,0.,1.);}
float hash_ground(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float zone(float s,float a,float b,float w){
	return smoothstep(a-w,a+w,s)*(1.-smoothstep(b-w,b+w,s));
}
