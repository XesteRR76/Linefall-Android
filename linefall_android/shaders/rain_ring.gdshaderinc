// Finite circular wave packets, sampled in world metres. The flipbook
// contains a periodic gutter, so both space and time wrap continuously.
uniform sampler2D ripples : repeat_disable, filter_linear_mipmap;
vec3 ripple_cell(vec2 p,float t,float mip) {
	float k=mod(floor(t),64.);
	vec2 offset=vec2(mod(k,8.),floor(k*.125));
	vec2 st=(offset+(8.+fract(p)*496.)/512.)*.125;
	return textureLod(ripples,st,mip).xyz-vec3(.50196,.50196,0.);
}
vec3 packet(vec2 uv,float phase,float mip) {
	return mix(ripple_cell(uv,phase,mip),ripple_cell(uv,phase+1.,mip),fract(phase));
}
vec3 rain_impacts(vec2 p,float dist,float rate) {
	float t=TIME*26.6666667;
	float mip=clamp(log2(max(.119*dist,.9)),0.,2.83);
	vec2 uv=p/2.7;
	vec3 d=packet(uv,t,mip);
	// A second family has a shorter period and an unrelated orientation.
	// Gradients, unlike positions, transform by the transposed rotation.
	if(dist<17.5 && rate>.311) {
		mat2 spin=mat2(vec2(.514496,.857493),vec2(-.857493,.514496));
		vec3 b=packet(spin*uv*1.229+vec2(.13,.41),t*1.244+21.29,mip+.145);
		d+=vec3(transpose(spin)*b.rg,b.b)*smoothstep(.282,.877,rate)*(1.-smoothstep(8.,17.5,dist));
	}
	return d*rate*(1.-smoothstep(14.,35.,dist));
}
