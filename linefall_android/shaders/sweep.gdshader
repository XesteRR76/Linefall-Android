shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, depth_test_disabled, fog_disabled;
// Scattering within a truncated cone. Clip the integration interval to the
// opaque depth buffer, then integrate only the visible section of the shaft.
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 light : source_color;
uniform float power=1.;
uniform vec2 envelope=vec2(180.,16.);
varying vec3 surface;
varying vec3 origin;
void vertex(){
	surface=VERTEX;
	origin=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
}
void fragment(){
	vec3 dir=normalize(surface-origin);
	float slope=(envelope.y-.41)/envelope.x;
	vec3 normal=vec3(normalize(surface.xy+vec2(.00001)),slope);
	if(surface.z<.41-envelope.x && UV.y>.5)normal=vec3(.0,.0,-1.);
	if(surface.z>-.41 && UV.y>.5)normal=vec3(.0,.0,1.);
	if(dot(dir,normal)<=.0)discard;
	float z=texture(opaque_depth,SCREEN_UV).r;
	if(OUTPUT_IS_SRGB)z=z*2.-1.;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float far_length=length(view.xyz)/max(.000001,view.w);
	float x=.41-origin.z*slope;
	float y=dir.z*slope;
	float a=dot(dir.xy,dir.xy)-y*y;
	float b=dot(dir.xy,origin.xy)+x*y;
	float c=dot(origin.xy,origin.xy)-x*x;
	float radicand=b*b-a*c;
	if(radicand<0.)discard;
	float entry=.0;
	float exit_distance=far_length;
	if(abs(dir.z)>.00001){
		float t0=-origin.z/dir.z;
		float t1=(-envelope.x-origin.z)/dir.z;
		entry=max(.0,min(t0,t1));
		exit_distance=min(exit_distance,max(t0,t1));
	}
	if(abs(a)>.00001){
		float v=sqrt(radicand);
		float t0=(-b-v)/a;
		float t1=(-b+v)/a;
		if(a>.0){
			entry=max(entry,t0);
			exit_distance=min(exit_distance,t1);
		}else if(dir.z<.0){
			entry=max(entry,t0);
		}else{
			exit_distance=min(exit_distance,t1);
		}
	}
	float path=exit_distance-entry;
	if(path<.008)discard;
	float sum=.0;
	for(int i=0;i<9;i++){
		vec3 sample_p=origin+dir*(entry+path*(float(i)+.5)/9.);
		float width=.41-sample_p.z*slope;
		float r2=dot(sample_p.xy,sample_p.xy)/(width*width);
		float beam=exp(-r2*3.761)*(1.-smoothstep(.451,1.,r2));
		float falloff=1.+max(.0,-sample_p.z)*.042;
		sum+=beam*(1.-smoothstep(.492,1.,-sample_p.z/envelope.x))/(falloff*falloff);
	}
	float haze=1.-exp(-sum*path*.029);
	float phase=.419+.91*pow(clamp(dir.z,.0,1.),13.);
	float glow=power*phase*haze*(1.-smoothstep(185.,659.,entry));
	ALBEDO=light.rgb;
	ALPHA=clamp(glow,.0,.63);
}
