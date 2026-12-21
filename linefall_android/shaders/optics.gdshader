shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, skip_vertex_transform, fog_disabled;
uniform vec2 strength=vec2(0.);
varying float facing;
varying float front;
void vertex(){
	vec3 p=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 axis=normalize(MODELVIEW_MATRIX[2].xyz)*UV2.x;
	float len=length(p);
	float ray=dot(-normalize(p),axis);
	front=1.-step(.0,UV2.x);
	facing=smoothstep(.058,.956,ray)*mix(strength.y,strength.x,front);
	facing*=1.-smoothstep(122.,211.,len);
	float diameter=mix(1.345,1.689,front)*(1.+.0146*min(len,80.));
	p.z+=min(.066,.007*len);
	p.xy+=(UV-.5)*vec2(1.37,1.)*diameter;
	VERTEX=p;
}
void fragment(){
	vec2 offset=(UV-.5)*2.;
	float r=length(offset);
	float roundness=1.-smoothstep(.331,.994,r);
	float disk=exp(-r*r*39.46)*.114+exp(-r*4.29)*.087;
	float crossbar=exp(-abs(offset.y)*35.-abs(offset.x)*5.47);
	vec3 dye=mix(vec3(1.,.026,.008),vec3(.764,.894,1.),front);
	float tint=mix(.82,1.26,front);
	disk+=(.035+.057*front)*crossbar;
	ALBEDO=dye*tint;
	ALPHA=disk*facing*roundness;
}
