// The capture lenses include six degrees of overlap. Convolve a small
// weighted area on the selected face to soften glossy highlights. The
// viewport data is linearized before the main filmic exposure.
uniform bool scenery=false;
uniform sampler2D local_0 : source_color, repeat_disable, filter_linear;
uniform sampler2D local_1 : source_color, repeat_disable, filter_linear;
uniform sampler2D local_2 : source_color, repeat_disable, filter_linear;
uniform sampler2D local_3 : source_color, repeat_disable, filter_linear;
uniform sampler2D local_4 : source_color, repeat_disable, filter_linear;
uniform sampler2D local_5 : source_color, repeat_disable, filter_linear;
vec4 convolution(sampler2D capture,vec2 coord,float width){
	vec2 t=clamp(.5+.450202*coord,vec2(.047),vec2(.953));
	vec2 v=vec2(1.,.317)*width;
	vec2 w=vec2(-v.y,v.x);
	vec4 beam=texture(capture,t)*.248;
	beam+=(texture(capture,t+v)+texture(capture,t-v))*.188;
	beam+=(texture(capture,t+w)+texture(capture,t-w))*.188;
	return beam;
}
vec4 surrounding(vec3 ray,float roughness){
	vec3 a=abs(ray);
	float radius=clamp(.0029+.162*roughness*roughness,.0029,.045);
	vec4 energy;
	if(a.x>a.y&&a.x>a.z){
		vec2 q=vec2(ray.z*sign(ray.x),-ray.y)/a.x;
		energy=ray.x>0.?convolution(local_0,q,radius):convolution(local_1,q,radius);
	}else if(a.y>a.z){
		vec2 q=vec2(ray.x,-ray.z*sign(ray.y))/a.y;
		energy=ray.y>0.?convolution(local_2,q,radius):convolution(local_3,q,radius);
	}else{
		vec2 q=vec2(-ray.x*sign(ray.z),-ray.y)/a.z;
		energy=ray.z>0.?convolution(local_4,q,radius):convolution(local_5,q,radius);
	}
	float weight=.932-.773*smoothstep(.204,.531,roughness);
	return vec4(energy.rgb*1.83/max(.385,energy.a),energy.a*weight);
}
