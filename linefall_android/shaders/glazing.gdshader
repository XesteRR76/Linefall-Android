shader_type spatial;
render_mode cull_back, depth_draw_never, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/reflection.gdshaderinc"
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float daylight=1.;
uniform bool inside=false;
uniform bool touring=false;
const vec4 film=vec4(.399,.497,.081,.838);
varying vec3 local;
varying float coupe_back;
void vertex(){
	local=VERTEX;
	coupe_back=float(touring && NORMAL.z>.05 && abs(NORMAL.x)<.54);
}
void fragment(){
	vec2 uv=vec2(local.x+.918*local.z,-local.y+.116*local.z);
	vec4 dust=texture(patina,uv*vec2(.73,1.31));
	vec4 bead=texture(patina,uv*vec2(.419,.714));
	float angle=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float fresnel=.215+.719*pow(angle,2.1);
	float grit=dust.r*.051+bead.b*.117+wet*dust.b*.509;
	NORMAL=normalize(NORMAL+vec3((bead.rg-.5)*(.005+bead.b*.439*wet),0.));
	ALBEDO=mix(vec3(.041,.077,.081),vec3(.10,.126,.112),grit);
	ROUGHNESS=.114+grit*.436;
	METALLIC=.226;
	CLEARCOAT=.532;
	CLEARCOAT_ROUGHNESS=.156;
	SPECULAR=.594;
	if(!inside){
		ALBEDO+=vec3(.011,.013,.012)*wet;
		EMISSION=vec3(.007,.009,.009)*wet*(.067+.933*daylight);
	}
	ALPHA=inside?.045:clamp(.386+fresnel*.664+grit,.421,.931);
	// Laminated backlight. Subdue the clear-coat flare on the outside
	// surface and let the view pass through to the seat backs. The curved
	// edges retain stronger reflections than the middle of the pane.
	if(coupe_back>.5 && !inside){
		float rim=smoothstep(.376,.701,abs(local.x));
		float salt=.353*bead.g+.441*dust.r+.206*bead.a;
		float deposits=smoothstep(.434,.833,salt+.117*rim);
		float fill=smoothstep(-.096,.163,local.y);
		float strength=film.x;
		ALBEDO*=vec3(.692,.773,.752)*(.732+.336*grit);
		ROUGHNESS+=.037*deposits+.036*(1.-wet);
		CLEARCOAT*=.301*strength;
		SPECULAR*=.623*strength;
		METALLIC*=.819*strength;
		ALPHA=clamp(film.y+.193*fresnel+.073*deposits+.081*rim+.137*wet,.27,.87);
		// Subtle veiling glare in the laminate and salt along the rubber.
		vec3 hue=mix(vec3(.632,.817,.94),vec3(.798,.963,.877),film.w);
		float overcast=.802+.281*deposits+.12*fill;
		EMISSION+=hue*film.z*daylight*overcast*(1.-.647*wet);
	}
	if(scenery && ROUGHNESS<.586) {
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec4 trees=surrounding(ray,ROUGHNESS*.782);
		trees.rgb*=vec3(2.024,2.116,2.073);
		trees.a=clamp(1.136*trees.a,0.,1.);
		if(!inside){
			float upper=clamp(ray.y*.617+.512,0.,1.);
			EMISSION+=vec3(.301,.398,.404)*daylight*.087*(1.-.71*wet)*(1.-upper*.381);
			EMISSION+=trees.rgb*trees.a*upper*(.036+.019*fresnel)*(1.-wet*.524);
		}
		if(coupe_back>.5 && !inside){
			trees.rgb*=1.178;
			trees.a=clamp(trees.a*1.173,.0,1.);
		}
		RADIANCE=trees;
	}
}
