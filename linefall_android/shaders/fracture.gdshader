shader_type spatial;
render_mode cull_disabled,depth_draw_never;
uniform float spread=.4;
uniform vec3 origin=vec3(0.);
uniform bool side=false;
uniform float lean=1.;
uniform bool inside=false;
varying vec2 plane;
float hash(float v) {
	return fract(sin(v)*431.184);
}
void vertex(){
	vec3 p=VERTEX-origin;
	plane=side?p.zy:vec2(p.x,p.y*.62+lean*p.z*.783);
}
void fragment(){
	float reach=.168+.567*spread;
	vec2 p=plane/reach;
	float r=length(p);
	float polar=atan(p.y,p.x)*2.2281692+7.;
	float a=polar+.051*sin(23.*r+polar*.91)+.009*sin(123.*r+polar*2.);
	float idx=floor(a+.5);
	float seed=hash(21.+idx*17.38);
	float jitter=.257*sin(1.29*idx)+.08*sin(r*7.082+seed*6.284);
	float wid=clamp(.00287/max(.007,r)+fwidth(p.x)*.63,.004,.083);
	float fractures=(1.-smoothstep(wid,wid*2.364,abs(a-idx+jitter)))*(1.-smoothstep(.13+seed*.622,.381+seed*.675,r));
	float fork=abs(a-idx+jitter-(r-(.14+.172*seed))*(1.344*seed+1.23));
	fractures+=.727*(1.-smoothstep(wid,wid*2.35,fork))*(1.-smoothstep(.318,.72,r))*step(.14+.172*seed,r);
	float radial=r*16.+.236*sin(3.*polar+1.34)+.546*hash(floor(polar)+floor(11.*r)*6.);
	float web=(1.-smoothstep(.016,.118,abs(fract(radial)-.5)))*(1.-smoothstep(.048,.48,r));
	float crack=clamp(fractures+web*.729+1.-smoothstep(.004,.054,r),0.,1.);
	ALBEDO=mix(vec3(.007,.021,.035),vec3(.622,.856,.922),crack);
	ALPHA=clamp((inside?.038:.41)+crack*(inside?.594:.741),0.,1.);
	ROUGHNESS=.139+.511*crack;
	METALLIC=.34-.2*crack;
	EMISSION=vec3(.117,.146,.152)*crack;
	if(!FRONT_FACING){NORMAL=-NORMAL;}
}

