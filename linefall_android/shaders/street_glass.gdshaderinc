// Rectified elevations of the current block. Intersect the actual
// reflection direction with the opposite wall, then soften the result as
// the reflected solid angle of the clearcoat or glazing grows.
uniform bool street_visible=false;
uniform mat4 street_chart;
uniform sampler2D street_west : source_color, repeat_disable, filter_linear;
uniform sampler2D street_east : source_color, repeat_disable, filter_linear;
vec4 street_filter(sampler2D capture,vec2 coord,vec2 radius){
	vec2 dx=vec2(radius.x,radius.y*.393);
	vec2 dy=vec2(-radius.x*.393,radius.y);
	vec4 sample_a=texture(capture,coord+dx)+texture(capture,coord-dx);
	vec4 sample_b=texture(capture,coord+dy)+texture(capture,coord-dy);
	return texture(capture,coord)*.284+(sample_a+sample_b)*.179;
}
vec4 opposite_side(vec3 p,vec3 ray,float roughness){
	vec3 eye=(street_chart*vec4(p,1.)).xyz;
	vec3 dir=mat3(street_chart)*ray;
	float side=sign(dir.x);
	float t=(side*9.984-eye.x)/((.0001+abs(dir.x))*side+.000001);
	vec3 hit=eye+dir*t;
	vec2 coord=vec2(.5+side*hit.z/64.,.5-(hit.y-7.65)/18.);
	float cover=smoothstep(.04,1.58,t)*(1.-smoothstep(31.,51.,t));
	cover*=1.-smoothstep(.404,.496,abs(coord.x-.5));
	cover*=1.-smoothstep(.428,.496,abs(coord.y-.5));
	cover*=1.-smoothstep(.317,.596,roughness);
	if(cover<=.002)return vec4(0.);
	vec2 radius=vec2(1./64.,1./18.)*(.041+roughness*roughness*(1.72+.214*t));
	vec4 gloss=side>0.?street_filter(street_east,coord,radius):street_filter(street_west,coord,radius);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// The OpenGL elevation already includes its sky and display curve.
		return vec4(gloss.rgb*vec3(.692,.718,.741),cover*.972);
	#else
		return vec4(gloss.rgb*(2.188/max(.545,gloss.a)),gloss.a*cover*.978);
	#endif
}
