shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never,shadows_disabled,fog_disabled;
#include "res://shaders/windshield.gdshaderinc"
uniform sampler2D view_buffer : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 offset;
uniform float time;
uniform float amount;
uniform float speed;
uniform float luminosity;
varying vec2 plane;
vec3 seed(vec2 cell){
	vec3 p=fract(cell.xyx*vec3(.4628,.2417,.5532));
	p+=dot(p,p.zxy+25.129);
	return fract((p.xxy+p.yzx)*p.zyx);
}
// The last time a blade crossed this point, for outward and return strokes.
float wet_age(vec2 pt,float side){
	vec2 t=pt-pivot(side);
	float r=length(t)/blade_radius(side);
	float a=(atan(t.y,-t.x)-park_angle(side))/swing(side);
	float motion=acos(clamp(1.-2.*a,-1.,1.))*.159155;
	float last=min(fract(phase-motion),fract(phase+motion));
	float extent=smoothstep(-.009,.008,a)*(1.-smoothstep(.99,1.005,a))*smoothstep(.141,.163,r)*(1.-smoothstep(.986,1.,r));
	return mix(1.,last,extent);
}
vec4 drops(vec2 field,float size,float age,float rate,float drift){
	vec2 p=field*size;
	vec2 cell=floor(p);
	vec3 r=seed(cell);
	vec2 centre=.5+(r.xy-.5)*.604;
	float life=fract(time*rate*(.659+r.x*.572)+r.z*19.);
	float birth=smoothstep(.011,.137,life)*(1.-smoothstep(.663,1.,life));
	float chance=smoothstep(r.z*.712+.036,r.z*.712+.216,age*(.849+amount*.896));
	float radius=(.054+.114*r.x)*birth*sqrt(chance);
	vec2 offset_p=fract(p)-centre;
	offset_p.y-=(life-.5)*drift*(.314+.67*r.y);
	offset_p*=vec2(1.,.876-.313*r.x);
	offset_p.x+=.372*offset_p.y*offset_p.y;
	vec2 norm=offset_p/max(.001,radius);
	float d=length(norm);
	float mask=1.-smoothstep(.738,1.06,d);
	float rim=smoothstep(.452,.871,d)*mask;
	return vec4(norm*mask,mask,rim);
}
void vertex(){
	vec3 p=VERTEX+offset-foot;
	plane=vec2(p.x,dot(p,axis));
	// Place the inner film just inside the glazing. Opaque wiper blades,
	// door pillars and the rear-view mirror still occlude it normally.
	VERTEX+=cross(vec3(1.,0.,0.),axis)*.00074;
}
void fragment(){
	float age=min(wet_age(plane,.0),wet_age(plane,1.));
	vec2 edge=abs((plane/span-vec2(0.,.5))*vec2(.973,2.));
	float peripheral=smoothstep(.155,.93,max(edge.x,edge.y));
	float drift=mix(-.163,.483,speed);
	vec4 g=drops(plane,30.276,age,.83,drift)+drops(plane+vec2(.571,.831),52.633,age,.641,drift*.36)*.861;
	g+=drops(plane+vec2(.812,.118),97.337,age,.762,drift*.21)*.676;
	vec3 warped=textureLod(view_buffer,clamp(SCREEN_UV+g.xy*vec2(-.0081,.013),.0,1.),.0).rgb;
	vec3 sparkle=vec3(.729,.876,1.)*g.w*max(0.,.121+.307*g.y)*luminosity;
	ALBEDO=warped*(.84+.123*g.y)+sparkle;
	ALPHA=clamp(g.z*(.516+.442*peripheral)*amount,0.,.944);
}
