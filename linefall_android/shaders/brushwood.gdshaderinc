// The headlands have close-range patches of ground contact, in addition
// to shelter from the larger canopy. Packed in three rotated 160 m strips.
uniform sampler2D understory : filter_linear_mipmap,repeat_disable,hint_default_white;
uniform sampler2D cape_soil : filter_linear_mipmap,repeat_disable,hint_default_white;
float leaf_litter(vec2 p){
	if(p.x<1130. || p.y< -890. || p.y>1100.) return 1.;
	if(p.x>1360. && p.y>80. && p.y<720. && p.y+1.132*p.x>2048.){
		return texture(cape_soil,vec2(p.x-1360.,720.-p.y)/640.).r;
	}
	vec2 start=vec2(1591.17133,681.29002);
	vec2 tangent=vec2(-.68573543,.72785089);
	vec2 offset=vec2(32.,23.);
	float slice=2730.;
	if(p.y< -150.) {
		start=vec2(1298.23215,-808.47280);
		tangent=vec2(.39563349,.91840848);
		offset.y=113.;
		slice=0.;
	}else if(p.y<532.){
		start=vec2(1469.24226,104.12607);
		tangent=vec2(-.3065714,.95184766);
		offset.y=124.;
		slice=1365.;
	}
	vec2 q=p-start;
	vec2 at=vec2(dot(tangent,q),dot(vec2(tangent.y,-tangent.x),q))+offset;
	at.y=clamp(at.y,.23,159.7);
	return texture(understory,at/480.+vec2(0.,slice/4096.)).r;
}
// A cell covers 7.5 metres. The directory lives in the first 128 rows
// of the same single-channel texture. Two replicated border texels on
// every side let the bilinear filter span world cells even on mip one.
uniform sampler2D root_shade : filter_linear_mipmap,repeat_disable,hint_default_black;
float stem_shade(vec2 p,float d){
	if(d>112.)return .0;
	vec2 g=p/7.5+288.;
	if(any(lessThan(g,vec2(.0)))||any(greaterThanEqual(g,vec2(576.))))return .0;
	ivec2 cell=ivec2(floor(g));
	int offset=2*(cell.y*576+cell.x);
	ivec2 address=ivec2(offset%8192,offset/8192);
	float u=round(texelFetch(root_shade,address,0).r*255.);
	if(u<.5)return .0;
	float v=round(texelFetch(root_shade,address+ivec2(1,0),0).r*255.);
	vec2 uv=(vec2(u-1.,v)*40.+vec2(2.,130.)+fract(g)*36.)/8192.;
	float darkness=textureLod(root_shade,uv,smoothstep(29.,74.,d)).r;
	return darkness*(1.-smoothstep(68.,112.,d));
}
