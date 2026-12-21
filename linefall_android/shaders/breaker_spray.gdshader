shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded, skip_vertex_transform;
uniform sampler2D spindrift : filter_linear_mipmap,repeat_disable;
uniform sampler2D chop : filter_linear_mipmap,repeat_enable;
uniform sampler2D opaque_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform float wet;
uniform float light_level=1.;
varying vec4 life;
varying float dispersion;
varying float sunlight;
varying float drop;
varying float mirror_u;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec2 jet=MODEL_MATRIX[2].xz;
	float power=INSTANCE_CUSTOM.x*(1.+.339*wet);
	float offset=INSTANCE_CUSTOM.y;
	float i=INSTANCE_CUSTOM.z;
	float chance=INSTANCE_CUSTOM.w;
	float spray=step(.51,i);
	float broad=step(.931,i);
	float peak=dot(p.xz,vec2(.279*.981,-.279*.198))+sqrt(9.81*.279)*TIME+2.1;
	float wave=textureLod(chop,p.xz*.0035+vec2(.003,-.002)*TIME,1.).r;
	peak+=3.913*wave;
	// Each exposed outlet emits on every third crest. Scale both vertical
	// travel and flight time so gravity stays constant across the showers.
	float phase=fract((peak-1.571)*.0530516+floor(offset*2.999)*.33333);
	float gust=.839+.197*sin(peak*.421+offset*7.81);
	float seconds=phase*11.394;
	float age=max(.0,seconds-.231*i-.093*chance);
	float size=power*(.319+.563*chance+.087*spray)*gust;
	float duration=2.874*sqrt(size)+.224*spray+.314*broad;
	float f=clamp(age/duration,.0,1.);
	float d=distance(CAMERA_POSITION_WORLD,p);
	float shift=(chance-.5)*8.+sin(13.*i+offset*35.91)*1.824;
	float fade=smoothstep(.0,.137,age)*(1.-smoothstep(.73,1.,f))*(1.-smoothstep(336.,632.,d));
	vec2 crosswind=vec2(-jet.y,jet.x);
	float alpha=fade*mix(.491,.286,spray)*(1.-.355*broad);
	alpha*=1.-.437*smoothstep(83.,249.,d);
	float row=mod(floor(15.999*chance)+floor(6.01*i),4.);
	mirror_u=step(.0,shift);
	drop=UV2.x;
	vec2 corner=VERTEX.xy;
	if(drop<.5){
		// The body of the ejection stays attached to the waterline.
		// Use a vertical plane to keep its base from clipping through the
		// rocks in steep camera views.
		p.xz+=jet*(f*(1.71+1.84*chance)+.119);
		p.xz+=crosswind*shift*(.334+.566*f);
		p.xz-=vec2(1.11,.424)*age*(.087+.589*spray+.615*broad);
		p.y+=.179+.321*size+spray*(.128+.41*age);
		vec2 axes=vec2(16.8*(.683+.264*chance+.338*broad),12.6)*size;
		float y=corner.y+.39;
		vec3 view=(VIEW_MATRIX*vec4(p,1.)).xyz;
		vec3 up=VIEW_MATRIX[1].xyz;
		vec3 lean=vec3(1.,.0,.0)*(.05*shift+.14*dot(jet,INV_VIEW_MATRIX[0].xz));
		vec3 offset_view=vec3(corner.x*axes.x,.0,.0)+(up+lean)*(axes.y*y);
		VERTEX=view+offset_view*step(.0008,alpha);
		dispersion=.422+size*.926;
	}else{
		// Three-dimensional ballistic paths for the outermost beads. A
		// short streak follows the projected velocity including its fall.
		vec3 noise=fract(vec3(11.637,3.719,9.816)*(drop*.317+offset+.331*chance+i*.738));
		noise=fract(noise*(vec3(1.62,3.34,4.41)+noise.yzx));
		float t=max(.0,age-.336*noise.g-.314*chance);
		float v=(9.13+5.73*noise.b)*sqrt(size);
		vec2 aim=jet*(.73+noise.g*2.1)+crosswind*((noise.r-.5)*9.4);
		p.xz+=crosswind*.27*shift+aim*t-vec2(.217,.193)*t*t;
		p.y+=.181+(v-4.905*t)*t;
		float waterline=smoothstep(.073,.821,p.y);
		float near=1.-smoothstep(146.,273.,d);
		alpha*=1.53*near*waterline*(1.-spray)*smoothstep(.0,.193,t);
		vec3 vel=vec3(aim.x-.434*t,v-9.81*t,aim.y-.386*t);
		vec2 slope=(mat3(VIEW_MATRIX)*vel).xy;
		vec2 dir=normalize(slope+vec2(.0,.0001));
		float radius=.041+.074*noise.g;
		vec2 trail=dir*(radius+.021*length(slope));
		vec2 width=vec2(dir.y,-dir.x)*radius;
		VERTEX=(VIEW_MATRIX*vec4(p,1.)).xyz;
		VERTEX.xy+=(corner.x*width+corner.y*trail)*step(.001,alpha);
		dispersion=.172;
	}
	life=vec4(f,row,alpha,spray);
	sunlight=(.837+.233*chance)*light_level;
}
vec3 exposure(float key,vec2 p){
	vec2 corner=vec2(mod(key,8.),4.*life.y+floor(key*.125));
	return texture(spindrift,(corner+p)*vec2(.125,.0625)).rgb;
}
void fragment(){
	float opacity;
	float sun;
	if(drop>.5){
		opacity=1.-smoothstep(.104,.49,length(UV-.5));
		sun=1.167;
	}else{
		vec2 p=clamp(UV,vec2(.026),vec2(.974));
		p.x=mix(p.x,1.-p.x,mirror_u);
		float index=life.x*30.999;
		vec3 mist=mix(exposure(floor(index),p),exposure(floor(index)+1.,p),fract(index));
		vec3 lighting=mix(vec3(.819,.037,.219),vec3(.173,.491,.254),life.w);
		float gas=dot(mist,lighting);
		// Thinning spray is shredded by the cross-wind. Froth loses
		// opacity sooner at height, leaving separate visible strands.
		vec2 q=(p-.5)*vec2(.304,.183)+vec2(.249*life.y,.718*life.x);
		vec3 gust=texture(chop,q+.063*mist.bb).rgb;
		float shear=smoothstep(.096,.681,.471*gust.r+.418*gust.b+.111*gust.g);
		gas*=.397+.783*shear;
		gas*=1.-smoothstep(.475,.981,life.x)*(.217+.314*life.w);
		sun=.826+.216*mist.r+.134*mist.b;
		float edge=1.-smoothstep(.409,.485,max(abs(UV.x-.5),abs(UV.y-.5)));
		opacity=min(1.,gas)*edge;
	}
	float depth=texture(opaque_depth,SCREEN_UV).r;
	if(OUTPUT_IS_SRGB)depth=depth*2.-1.;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float path=max(-view.z/max(.000001,view.w)+VERTEX.z,0.);
	float soft=smoothstep(.0,dispersion,path);
	ALBEDO=vec3(.879,.954,1.)*sunlight*sun;
	ALPHA=opacity*life.z*soft;
}
