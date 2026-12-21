// The same setts run from the crown of the street, across the joint of
// two meshes, over the shoulder and up the court. Axes are surveyed from
// the two adjoining roads, not the tangents of the particular triangle.
vec3 court_floor(vec2 p, inout vec3 colour) {
	if (p.x<-151. || p.x>57. || p.y<462. || p.y>771.)return vec3(0.);
	vec2 north,sill;
	float reach=0.;
	float fan=0.;
	float stripe=0.;
	if(p.y>696.){
		north=vec2(.37707,-.926184);
		sill=p-vec2(-97.,729.);
		vec2 uv=vec2(dot(sill,north),dot(sill,vec2(-north.y,north.x)));
		// The road descending from the lime trees is diagonal here.
		vec2 slant=vec2(dot(sill,vec2(.9393,-.3431)),dot(sill,vec2(.3431,.9393)));
		float width=mix(13.5,23.,1.-smoothstep(-2.,1.,uv.y));
		reach=min(width-abs(uv.y),min(uv.x+32.46,13.2-uv.x));
		reach=max(reach,min(23.61-abs(uv.x+11.51),10.75-abs(uv.y)));
		reach=max(reach,min(8.13-abs(slant.y),min(slant.x+32.57,2.-slant.x)));
		stripe=min(abs(uv.y)-5.437,abs(slant.y)-4.467+max(.0,slant.x));
		fan=length(uv+vec2(2.31,1.51));
	}else if(p.y<540.) {
		north=vec2(.36116,-.932504);
		sill=p-vec2(23.,501.);
		vec2 uv=vec2(dot(sill,north),dot(sill,vec2(-north.y,north.x)));
		vec2 branch=vec2(dot(sill,vec2(.704,.7102)),dot(sill,vec2(-.7102,.704)));
		reach=min(18.9-abs(uv.x+.242),18.4-abs(uv.y+1.77));
		reach=max(reach,min(6.414-abs(branch.y),min(17.42-branch.x,branch.x+1.3)));
		stripe=min(abs(uv.y)-5.437,abs(branch.y)-4.176+max(.0,-branch.x));
		fan=80.;
	}else if(p.y<592.) {
		north=vec2(.47865,-.87801);
		sill=p-vec2(-7.336,564.916);
		vec2 uv=vec2(dot(sill,north),dot(sill,vec2(-north.y,north.x)));
		reach=min(16.32-abs(uv.x),10.25-abs(uv.y+1.98));
		stripe=min(abs(uv.y)-5.437,abs(uv.x)-4.13+max(.0,uv.y));
		fan=.721*(abs(uv.x)+abs(uv.y))+1.297;
	}else if(p.y>637.){
		north=vec2(.4961,-.86828);
		sill=p-vec2(-64.6,663.81);
		vec2 uv=vec2(dot(sill,north),dot(sill,vec2(-north.y,north.x)));
		// Courtyard and the narrow passage to the old mint.
		reach=min(18.27-abs(uv.x),6.87-abs(uv.y-14.822));
		reach=max(reach,min(3.21-abs(uv.x),10.02-abs(uv.y-20.63)));
		stripe=uv.y-13.882;
		fan=80.;
	}else return vec3(0.);
	if(reach< -1.12)return vec3(0.);
	vec2 east=vec2(-north.y,north.x);
	vec2 r=vec2(dot(sill,north),dot(sill,east));
	vec3 grain=texture(fibres,p*.217).rgb;
	vec3 stain=texture(fibres,p*.0481).rgb;
	float blend=smoothstep(-.167,1.037,reach+(grain.b-.5)*.49+(stain.g-.5)*.682);
	vec2 uv=r*vec2(.4973,.4741)+.0226*(grain.rg-.5);
	vec3 block=tile_fetch(land_c,11.,uv).rgb;
	vec4 cut=tile_fetch(land_n,11.,uv);
	// A staggered soldier course and two bands of dark granite bound
	// the square. No raised parts in the swept path of a vehicle.
	float band=min(abs(stripe+.124),min(abs(fan-3.54),abs(fan-3.91)));
	float border=1.-smoothstep(.049,.187,band+.031*(grain.g-.5));
	block*=mix(vec3(1.),vec3(.445,.513,.587),border);
	float runnels=.618+.215*stain.r+.205*grain.r+.179*stain.b;
	block*=runnels*mix(.731,.911,stain.g);
	colour=mix(colour,block,blend);
	return vec3((north*(cut.r-.5)-east*(cut.g-.5))*1.326,blend);
}
