shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled;
// The plume carries optical depth and incident light from three sides.
// Reorient the baked coefficients as each particle rolls in world space.
uniform sampler2D vapour : filter_linear_mipmap,repeat_disable;
uniform sampler2D ignition : filter_linear_mipmap,repeat_disable;
uniform sampler2D shelter : filter_linear_mipmap,repeat_disable,hint_default_white;
uniform sampler2D opaque_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform bool flame=false;
uniform vec3 sunlight=vec3(.3,.72,.3);
uniform vec3 sun_colour:source_color=vec3(1.,.945,.84);
uniform float power=1.;
uniform float day=1.;
varying vec4 light;
varying vec4 state;
varying float visibility;
void vertex(){
	// Light falls off in the shade of cliffs and overhanging trees.
	visibility=textureLod(shelter,MODEL_MATRIX[3].xz/4000.+.5,.57).r;
	vec3 side=normalize(MODEL_MATRIX[0].xyz);
	vec3 high=normalize(MODEL_MATRIX[1].xyz);
	state=vec4(INSTANCE_CUSTOM.xyz,length(MODEL_MATRIX[0].xyz));
	light=vec4(dot(sunlight,side),dot(sunlight,high),high.y,dot(sunlight,normalize(MODEL_MATRIX[2].xyz)));
}
void fragment(){
	// Blend the two closest timesteps. Inset the coordinates to keep a
	// transparent rim at reduced mip levels, even at grazing angles.
	vec2 sample_uv=clamp(UV,vec2(.018),vec2(.982));
	float row=floor(state.y*3.9999);
	float frame=state.x*(flame?14.999:6.999);
	vec2 sheet=(vec2(floor(frame),row)+sample_uv);
	float z=texture(opaque_depth,SCREEN_UV).r;
	if(OUTPUT_IS_SRGB)z=z*2.-1.;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float gap=-view.z/max(.000001,view.w)+VERTEX.z;
	float slope=max(.177,abs(INV_VIEW_MATRIX[2].y));
	float intrusion=clamp(.243/slope,.273,1.353);
	float soft=smoothstep(.0,.012+state.w*(flame?.053:intrusion),gap);
	float rim=1.-smoothstep(.428,.492,max(abs(UV.x-.5),abs(UV.y-.5)));
	float alpha=soft*rim*COLOR.a*smoothstep(.135,.966,-VERTEX.z);
	if(flame){
		vec2 step_uv=vec2(1./16.,.25);
		vec3 a=texture(ignition,sheet*step_uv).rgb;
		vec3 b=texture(ignition,(sheet+vec2(1.,0.))*step_uv).rgb;
		vec3 heat=mix(a,b,fract(frame));
		float core=heat.r;
		vec3 fire=mix(vec3(.891,.039,.001),vec3(2.612,.714,.033),smoothstep(.0,.568,core));
		fire=mix(fire,vec3(4.443,2.573,.712),heat.g*core);
		float edge=smoothstep(.446,.996,core);
		ALBEDO=fire*(.461+.572*core);
		EMISSION=fire*(.373+.671*edge);
		ALPHA=alpha*clamp(.65*heat.b+.888*heat.r,.0,1.);
	}else{
		vec2 step_uv=vec2(.125,.25);
		vec4 a=texture(vapour,sheet*step_uv);
		vec4 b=texture(vapour,(sheet+vec2(1.,0.))*step_uv);
		vec4 gas=mix(a,b,fract(frame));
		// Side, top and eye-direction visibility through the puff.
		float x=mix(gas.g,gas.b,smoothstep(-.07,.07,light.x));
		float y=mix(clamp(1.13-gas.a-gas.r*.247,.0,1.),gas.a,smoothstep(-.45,.36,light.y));
		float front=1.-gas.r*mix(.741,.403,light.w*.5+.5);
		float direct=dot(vec3(x,y,front),light.xyw*light.xyw);
		float ambient=mix(1.-gas.a,gas.a,light.z*.5+.5);
		float haze=pow(max(.0,-light.w),3.)*(1.-gas.r*.59);
		vec3 shade=vec3(.756,.836,1.)*(.178+.24*ambient)*(day+.127);
		shade*=.411+.589*visibility;
		shade+=sun_colour*(.331+direct*.627+.417*haze)*power*smoothstep(.09,.907,visibility);
		float thickness=gas.r*(.638+.462*gas.r);
		ALBEDO=COLOR.rgb*mix(vec3(1.),COLOR.rgb,.289)*shade;
		EMISSION=state.z*vec3(.71,.136,.021)*(1.-state.x)*(1.-ambient*.636);
		ALPHA=clamp(alpha*thickness,.0,1.);
	}
}
