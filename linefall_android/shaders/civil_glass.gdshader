shader_type spatial;
render_mode cull_back, depth_draw_never, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/street_glass.gdshaderinc"
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wet=0.;
varying vec3 local;
varying flat vec2 car_base;
void vertex(){
	car_base=MODEL_MATRIX[3].xz;
	local=VERTEX;
}
void fragment(){
	vec2 address=car_base;
	float old=smoothstep(1192.,1296.,address.x)*smoothstep(-1084.,-1026.,address.y)*(1.-smoothstep(-806.,-713.,address.y));
	vec2 uv=vec2(local.x+.897*local.z,-local.y+.119*local.z);
	vec4 dust=texture(patina,uv*vec2(.71,1.31));
	vec4 bead=texture(patina,uv*vec2(.447,.756));
	float angle=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float fresnel=.082+.798*pow(angle,2.4);
	float fringe=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float seal=1.-smoothstep(.0,.032,fringe);
	float stains=.087*dust.r+.158*bead.b+.46*wet*dust.b;
	stains+=old*(.116+.281*dust.g+.294*dust.b+.235*(1.-smoothstep(.0,.236,fringe)));
	float shade=(UV2.x==10.?.0:(UV2.x==8.?.077:.166));
	NORMAL=normalize(NORMAL+vec3((bead.rg-.5)*(.005+bead.b*.414*wet),0.));
	ALBEDO=mix(vec3(.021,.039,.043),vec3(.081,.091,.076),stains)*(1.-seal*.74);
	ROUGHNESS=.097+stains*.374+seal*.081;
	METALLIC=.182;
	CLEARCOAT=.613;
	CLEARCOAT_ROUGHNESS=.147;
	SPECULAR=.542;
	ALPHA=clamp(.346+shade+fresnel*.709+stains*.848+seal*.297,.394,.968);
	if(street_visible){
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		RADIANCE=opposite_side((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,ray,ROUGHNESS);
	}
}
