shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/windshield.gdshaderinc"
uniform vec4 poly_a;
uniform vec4 poly_b;
uniform vec4 poly_c;
void vertex(){
	float side=UV2.x;
	float t=.5-.5*cos(6.283185*phase);
	float a=park_angle(side)+t*swing(side);
	vec2 along=vec2(-cos(a),sin(a));
	vec2 crosswise=vec2(along.y,-along.x);
	vec2 here=pivot(side)+along*(VERTEX.x*blade_radius(side))+crosswise*VERTEX.y;
	vec2 q=here/span;
	float b=q.x*q.x;
	vec4 band=vec4(1.,q.y,q.y*q.y,q.y*q.y*q.y);
	float height=dot(poly_a+b*(poly_b+b*poly_c),band);
	vec3 x=vec3(1.,0.,0.);
	vec3 inward=cross(x,axis);
	VERTEX=foot+x*here.x+axis*here.y+inward*(height-VERTEX.z-.0019);
	NORMAL=normalize(mat3(x*along.x+axis*along.y,x*crosswise.x+axis*crosswise.y,-inward)*NORMAL);
}
void fragment(){
	ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
	METALLIC=.273;
	ROUGHNESS=.477;
}
