shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
uniform float clock;
uniform float rain;
uniform float snow;
uniform float grit;
uniform float light;
uniform vec3 relative;
varying float fade;
varying float flake;
vec3 scatter(float id) {
	vec3 p=fract(vec3(id)*vec3(.1237,.2319,.3812));
	p+=dot(p,p.zyx+17.283);
	return fract((p.xxy+p.yzx)*p.zxy);
}
void vertex(){
	// A point chooses its own phase. The two fields move independently
	// so a changing wind never teleports a whole grid at once.
	vec3 extent=vec3(31.,17.,31.);
	vec3 seed=scatter(float(INSTANCE_ID)+134.7);
	float phase=seed.x*39.81+seed.y*73.;
	float cold=step(fract(phase)+.0001,snow);
	float dry=step(.012,grit);
	flake=max(dry,cold);
	vec3 flow=mix(vec3(4.85,-21.19,-1.59),vec3(1.252+seed.y*2.54,-1.75-seed.z*1.96,-.64),cold);
	flow=mix(flow,vec3(9.19+seed.x*4.46,-.52,-2.64),dry);
	vec3 cam=INV_VIEW_MATRIX[3].xyz;
	vec3 sway=vec3(sin(phase+clock*1.68),cos(clock*2.4+phase),sin(phase-clock*1.94));
	vec3 center=mod(extent*seed+clock*flow+flake*sway*.416-cam,extent)-.5*extent;
	float d=length(center);
	float scale=1.-smoothstep(10.7,15.2,d);
	fade=smoothstep(1.211,3.185,d)*scale*(.469+.51*fract(seed.z*54.6));
	vec3 v=(VIEW_MATRIX*vec4(center,0.)).xyz;
	vec3 axis=(VIEW_MATRIX*vec4(flow-relative,0.)).xyz;
	float width=mix(.0057+.00175*min(d,12.),(.037+.05*seed.z)*(1.+dry*3.5),flake);
	v+=VERTEX.y*axis*mix(.0128+seed.y*.00813,.00167,dry*.17+flake*(1.-dry*.17));
	v.xy+=VERTEX.xy*width*vec2(1.,flake);
	VERTEX=v;
}
void fragment(){
	float side=abs(UV.x-.5)*2.;
	float lengthwise=1.-smoothstep(.04,.999,abs(UV.y-.5)*2.);
	float silk=(1.-smoothstep(.056,1.,side))*lengthwise*.314;
	float dot_mask=1.-smoothstep(.05,.51,length(UV-.5));
	float density=mix(silk,dot_mask*.97,flake)*rain;
	ALBEDO=mix(vec3(.786,.871,.944),vec3(1.,.653,.293),grit)*light;
	ALPHA=fade*(density+dot_mask*grit*.235);
}
