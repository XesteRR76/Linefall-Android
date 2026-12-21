shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D escarp_c : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D escarp_n : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D basalt_c : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform float wet=0.;
varying vec3 place;
varying vec3 tangent;
varying vec3 normal_world;
varying float mirrored;
varying float variant;
void vertex(){
	// Turn the exposed cut edges back into the hillside.
	float edge=smoothstep(14.1,20.87,abs(VERTEX.x));
	VERTEX.z-=edge*4.44+smoothstep(6.5,9.97,VERTEX.y)*3.11;
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	tangent=normalize(mat3(MODEL_MATRIX)*(COLOR.rgb*2.-1.));
	mirrored=1.-COLOR.a*2.;
	variant=fract(.3523*MODEL_MATRIX[3].x+.223*MODEL_MATRIX[3].z);
}
void fragment(){
	vec3 n=normalize(normal_world);
	vec3 t=normalize(tangent-n*dot(n,tangent));
	vec3 b=normalize(cross(n,t))*sign(mirrored);
	vec4 nm=texture(escarp_n,UV);
	vec2 m=(nm.rg*2.-1.)*.973;
	vec3 albedo=texture(escarp_c,UV).rgb;
	vec2 rock_uv=vec2(dot(place.xz,vec2(.72,.695)),place.y);
	vec3 strata=texture(basalt_c,rock_uv*.27).rgb;
	vec3 wear=texture(fibres,rock_uv*.174).rgb;
	vec3 patina=mix(vec3(.754,.809,.76),vec3(.959,.795,.649),variant);
	float spray=1.-smoothstep(.331,2.4,place.y+.51*wear.g);
	n=normalize(n+t*m.x+b*m.y);
	vec3 rock=albedo*patina*(.55+strata*2.88+wear.g*.294);
	rock=mix(rock,rock*vec3(.653,.788,.464),smoothstep(.39,.91,n.y+wear.g*.312));
	ALBEDO=rock*(1.-.45*spray-.264*wet);
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	AO=nm.a*.861+.139;
	AO_LIGHT_AFFECT=.543;
	ROUGHNESS=clamp(.243+nm.b*.67-.19*wet-.33*spray,.19,.91);
	SPECULAR=.244;
}
