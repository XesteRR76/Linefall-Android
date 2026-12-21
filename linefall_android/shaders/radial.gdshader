shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// UV stores signed distance across the casing and fractional radius. The
// rotating node gives the angular coordinate, with no seam across its faces.
uniform sampler2D casing : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
varying vec3 axle;
varying vec3 side;
varying float contact;
void vertex(){
	axle=VERTEX;
	vec3 tang=normalize(vec3(.0,-VERTEX.z,VERTEX.y));
	side=mat3(MODELVIEW_MATRIX)*tang;
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-MODEL_MATRIX[3].xyz;
	contact=1.-smoothstep(.644,1.,abs(world.y)/max(length(VERTEX.yz),.01));
}
void fragment(){
	float phase=atan(axle.z,axle.y)*.159154943+.5;
	float band=UV.x*.239+sign(UV.x)*clamp((1.-UV.y)*.764-.005,.0,.247);
	vec2 uv=vec2(phase,.5+band);
	vec2 a=dFdx(uv);
	vec2 b=dFdy(uv);
	a.x-=round(a.x);
	b.x-=round(b.x);
	vec4 tread=textureGrad(casing,uv,a*.76,b*.76);
	vec3 t=normalize(side);
	vec3 net=normalize(NORMAL);
	vec3 across=normalize(cross(net,t));
	float shoulder=smoothstep(.152,.338,abs(band));
	vec2 relief=(tread.rg-.5)*vec2(1.256,-1.17);
	NORMAL=normalize(net+t*relief.x+across*relief.y);
	float mud=smoothstep(.16,.586,tread.a)*(.079+.103*shoulder);
	vec3 base=mix(vec3(.0153,.0161,.0169),vec3(.0099,.0108,.0123),shoulder);
	vec3 rubber=mix(base,vec3(.091,.076,.061),mud*(1.-wet*.67));
	float occlusion=(.583+.417*contact);
	float valley=smoothstep(.112,.772,tread.b);
	float dry=1.-wet;
	ALBEDO=rubber*occlusion*(.164+1.29*tread.b)*(.667+.333*dry);
	ROUGHNESS=mix(.927,.626,valley)+.074*(tread.a-.3)-wet*.284;
	SPECULAR=.241+.151*wet;
	AO=(.32+.68*valley)*occlusion;
	AO_LIGHT_AFFECT=.565;
}
