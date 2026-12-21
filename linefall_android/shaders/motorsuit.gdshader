shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec3 p=local;
	vec2 address=vec2(p.x*3.59-p.z*2.85,p.y*4.44+p.z*.511);
	vec4 dust=texture(patina,address);
	vec4 grain=texture(fibres,address*1.584);
	float key=floor(UV2.x+.5);
	vec3 colour=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	float metal=0.;
	float spec=.234;
	float rough=.741;
	float depth=.18;
	float shine=.0;
	float weave=.696+.288*grain.b+.341*grain.a;
	if(key<.5 || key>6.5){
		// Twill fabric and reinforced seams.
		float warp=sin((address.x*.91+address.y)*919.)*sin(address.x*803.);
		float fade=1.-smoothstep(.00052,.0031,length(fwidth(address)));
		colour*=weave*(.769+.431*dust.r+.149*warp*fade);
		BACKLIGHT=colour*.079;
	}else if(key<1.5){
		float raised=.68*grain.g+.32*grain.r;
		colour*=.714+.391*raised+.233*grain.a;
		float oil=smoothstep(.319,.651,dust.r);
		spec=.311;
		rough=.641-oil*.174;
		shine=.164;
		depth=.239;
	}else if(key<2.5){
		colour*=weave;
		depth=.12;
		rough=.497;
	}else if(key<3.5){
		metal=.871;rough=.31;depth=.077;
	}else if(key<4.5){
		colour*=weave;
		rough=.746;
	}else if(key<5.5){
		metal=.473;
		spec=.447;
		rough=.253+.13*(grain.g-.5);
		shine=.782;
		depth=.023;
	}else{
		colour*=mix(vec3(.294,.577,.742),vec3(1.,.809,.481),smoothstep(.015,.895,abs(dot(VIEW,NORMAL))));
		metal=.466;
		rough=.104+.044*(dust.g-.5);
		spec=.78;
		depth=.007;
		shine=.717;
	}
	ALBEDO=colour;
	if(!FRONT_FACING)NORMAL=-NORMAL;
	NORMAL=normalize(NORMAL+vec3((grain.ab-.5)*depth,.0));
	METALLIC=metal;
	SPECULAR=spec;
	ROUGHNESS=rough;
	CLEARCOAT=shine;
	CLEARCOAT_ROUGHNESS=.138;
}
