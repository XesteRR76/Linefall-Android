// Shared low cloud band. The sky and the sea approach exactly the same
// colour along a sightline tangent to the water. Occlusion by headlands
// and atmospheric perspective on solid geometry remain independently lit.
uniform vec4 air_sea=vec4(1.,1.,1.,.6);
uniform vec3 air_sun=vec3(.7,.5,.5);
uniform float air_time=0.;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
vec2 banks(vec3 d){
	vec2 p=d.xz*1.642+vec2(.433,-1.94)*d.y+vec2(air_time,-air_time*.36);
	vec3 u=textureLod(fibres,p*.314,3.3).rgb;
	vec3 v=textureLod(fibres,p*.884+d.y*vec2(.391,-1.738),1.2).rgb;
	vec3 c=textureLod(fibres,vec2(p.y*.412-d.y*1.728,d.x*.31+d.y*1.086),3.7).rgb;
	float cloud=u.r*.566+v.r*.118+c.r*.266+u.g*.05;
	float puff=smoothstep(.334,.682,cloud+.515*d.y+.173*v.g);
	return vec2(cloud,puff);
}
vec3 shared_haze(vec3 direction,vec2 patch){
	float light=pow(clamp(dot(direction,air_sun),0.,1.),17.);
	float sleeve=1.+(patch.x-.5)*(.169+.659*air_sea.a)+(.116*patch.y-.064)*air_sea.a;
	return air_sea.rgb*sleeve*(1.+light*(1.-air_sea.a)*.238);
}
