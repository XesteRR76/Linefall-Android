shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
uniform float clock;
uniform float drift;
uniform float amount;
uniform bool cockpit;
vec3 seed(vec2 cell) {
	vec3 p=fract(cell.xyx*vec3(.4628,.2417,.5532));
	p+=dot(p,p.zxy+25.129);
	return fract((p.xxy+p.yzx)*p.zyx);
}
vec4 bead(vec2 p,float count,float t) {
	vec2 g=p*count;
	vec2 idx=floor(g);
	vec3 random=seed(idx);
	vec2 center=(random.xy-.5)*.653;
	float phase=fract(t*.59+random.z*341.6);
	float stay=smoothstep(.06,.194,phase)*(1.-smoothstep(.631,1.,phase));
	float r=(.032+.126*random.z)*stay;
	vec2 delta=fract(g)-.5-center;
	delta.y-=(phase-.5)*.147;
	delta.y*=.61+.311*random.x;
	delta.x+=.37*delta.y*delta.y;
	float d=length(delta)*1./max(.001,r);
	float mask=step(random.y,.181+.277*amount)*(1.-smoothstep(.591,1.,d));
	float rim=smoothstep(.36,.715,d)*mask;
	return vec4(delta*mask/max(.001,r),mask,rim);
}
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 p=vec2(uv.x*SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,uv.y);
	// In the cabin, droplets on the outer glass follow its actual surface.
	// Keep just the fine mist and its diffused highlights on the inner edges.
	if(cockpit){
		vec2 shoulder=abs(uv-vec2(.489,.355))*vec2(1.95,2.77);
		float edge=smoothstep(.579,1.055,max(shoulder.x,shoulder.y));
		float glass=smoothstep(.048,.151,uv.y)*(1.-smoothstep(.525,.64,uv.y));
		vec2 r=vec2(2.64,1.41)*SCREEN_PIXEL_SIZE;
		vec3 soft=(texture(scene,uv+r).rgb+texture(scene,uv-r).rgb+
			texture(scene,uv+vec2(-r.x,r.y)).rgb+texture(scene,uv+vec2(r.x,-r.y)).rgb)*.25;
		float grain=seed(floor(p*763.)).x;
		vec3 mist=mix(soft,vec3(.658,.706,.748),.049+.034*grain);
		COLOR=vec4(mist,(.127+.102*grain)*amount*edge*glass);
	}else{
		p.y+=drift;
		p.x+=clock*.009;
		vec4 glass=bead(p,14.129,clock)+bead(p*1.73+.433,16.129,clock*1.196)*.83;
		float edge=smoothstep(.098,.536,length((uv-.5)*vec2(1.174,1.)));
		float strength=(.164+.827*edge)*amount;
		vec3 warped=texture(scene,clamp(uv-.00961*glass.xy,vec2(.0),vec2(1.))).rgb;
		vec3 rim=vec3(.729,.876,1.)*glass.w*max(0.,.17-.49*glass.y);
		COLOR=vec4(warped*(.912+.143*glass.x)+rim,clamp(glass.z*strength,0.,1.));
	}
}

