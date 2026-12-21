shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D trellis : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D hedgerow : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float breeze=0.;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(UV2.x<3.5){
		VERTEX.z+=.021*UV.y*sin(p.x*3.4+p.z*2.7+breeze*1.13);
	}else{
		// Pin the petiole. Small leaves pivot in nearly the same wind
		// as the larger overlapping ribbons shading the masonry behind them.
		float tip=1.-UV.y;
		float wind=sin(p.x*3.4+p.z*2.7+breeze*1.13)+.43*sin(p.y*6.13+p.z*3.1+breeze*2.44);
		VERTEX.xz+=vec2(.003,.011)*tip*wind;
	}
}
void fragment(){
	float id=floor(UV2.x+.5);
	float index=mod(id,4.);
	vec2 tex=(floor(vec2(mod(index,2.),index*.5))+clamp(UV,vec2(.007),vec2(.993)))*.5;
	vec2 dx=dFdx(tex);
	vec2 dy=dFdy(tex);
	bool young=id>3.5;
	vec4 im=young?textureGrad(hedgerow,tex,dx,dy):textureGrad(trellis,tex,dx,dy);
	ALPHA=im.a;
	ALPHA_SCISSOR_THRESHOLD=young?.277:.318;
	vec3 c=im.rgb*pow(COLOR.rgb,vec3(2.2));
	float sheltered=1.;
	if(young){
		sheltered=mix(1.,id>=6.?.173:.589,smoothstep(.417,1.,UV.y));
		c*=sheltered*(.867+.412*UV2.y);
		if(id<5.5) c*=vec3(1.028,1.255,.829);
	}
	ALBEDO=c*(1.-.211*wet);
	if (!FRONT_FACING && id<5.5) NORMAL=-NORMAL;
	BACKLIGHT=c*.247;
	SPECULAR=(young?.16:.314)*sheltered;
	ROUGHNESS=.745-wet*(young?.266:.296);
}
