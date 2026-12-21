shader_type spatial;
render_mode cull_back, diffuse_burley;
#include "res://shaders/gait.gdshaderinc"
uniform sampler2D wardrobe : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform float wet=0.;
varying vec3 tone;
varying vec3 pc;
vec3 swing(vec3 p,float a){
	float ct=cos(a),st=sin(a);
	return vec3(p.x,p.y*ct-p.z*st,p.z*ct+p.y*st);
}
vec3 align_link(vec3 value,vec2 a,vec2 b){
	float mag=inversesqrt(max(.0000001,dot(a,a)*dot(b,b)));
	float c=dot(a,b)*mag;
	float s=(a.x*b.y-a.y*b.x)*mag;
	return vec3(value.x,c*value.y-s*value.z,s*value.y+c*value.z);
}
void vertex(){
	vec3 p=VERTEX;
	pc=p;
	float phase=INSTANCE_CUSTOM.x;
	bool seated=INSTANCE_CUSTOM.w>1.5 && INSTANCE_CUSTOM.w<3.5;
	float walk=seated?.0:INSTANCE_CUSTOM.y;
	float look=seated?INSTANCE_CUSTOM.w-2.5:INSTANCE_CUSTOM.z;
	float t=phase*6.2831853;
	float joint=abs(UV2.x);
	float signum=sign(UV2.x);
	float offset=fract(phase+step(signum,0.)*.5);
	float drift=.017*sin(t)*walk;
	// The body dips at double support. Derive the grade from the rigid
	// instance basis so that both levels of detail share the same gait.
	vec3 up=normalize(vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y));
	vec2 grade=up.xz/max(.5,up.y);
	vec2 right=foot_target(phase,walk);
	vec2 left=foot_target(fract(phase+.5),walk);
	float rise=min((-.027*cos(t*2.)-.033)*walk,min(hip_limit(grade,1.,right),hip_limit(grade,-1.,left)));
	vec3 bob=vec3(drift,rise,0.);
	if(INSTANCE_CUSTOM.w>3.5) {
		float reach=.5-.5*cos(t);
		float torso=smoothstep(.909,1.52,pc.y);
		float head=smoothstep(1.47,1.599,pc.y);
		float turn=.094*sin(t*2.)*torso+look*head;
		if(joint>3.5){
			float wave=signum>.0?reach*reach:.396-.311*sin(t*2.);
			float lift=.181+.386*wave;
			vec3 pivot=vec3(.195*signum,1.411,-.014);
			if(joint>4.5){
				vec3 elbow=pivot+vec3(signum*.037,-.286,.033);
				float flex=.528+.46*wave+.093*sin(t*4.);
				p=elbow+swing(p-elbow,flex);
				NORMAL=swing(NORMAL,flex);
			}
			p=pivot+swing(p-pivot,lift);
			NORMAL=swing(NORMAL,lift);
			torso=1.;
			turn=.094*sin(t*2.);
		}
		float lean=(-.051-.057*reach)*torso+.087*cos(t)*head;
		mat2 swivel=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)));
		p.xz=swivel*p.xz;
		NORMAL.xz=swivel*NORMAL.xz;
		p=vec3(0.,.936,0.)+swing(p-vec3(0.,.936,0.),lean);
		NORMAL=swing(NORMAL,lean);
	}else if(seated){
		if(joint>.5 && joint<3.5){
			// Rest-pose centres from residents.at_table. Each side
			// reaches the stone below it with two rigid, equal links.
			float lift=signum<.0?INSTANCE_CUSTOM.y:INSTANCE_CUSTOM.z;
			vec3 hip=vec3(.0,.572,.0);
			vec3 mid=vec3(.0,.50594765,-.42497187);
			vec3 ankle=vec3(.0,.09819581,-.28821503);
			vec3 goal=ankle+vec3(.0,lift,.0);
			vec3 d=goal-hip;
			vec3 bend=vec3(.0,-d.z,d.y);
			vec3 knee=hip+.5*d+normalize(bend)*sqrt(max(.0,.184964-.25*dot(d,d)));
			if(joint<1.5){
				p=hip+align_link(p-hip,(mid-hip).yz,(knee-hip).yz);
				NORMAL=align_link(NORMAL,(mid-hip).yz,(knee-hip).yz);
			}else if(joint<2.5){
				p=knee+align_link(p-mid,(ankle-mid).yz,(goal-knee).yz);
				NORMAL=align_link(NORMAL,(ankle-mid).yz,(goal-knee).yz);
			}else{
				p.y+=lift;
			}
		}
		float head=smoothstep(1.074,1.207,pc.y);
		float turn=.027*sin(t)*smoothstep(.698,.926,pc.y)+look*head;
		float nod=.019*cos(t*2.7)*head;
		vec3 anchor=vec3(0.,1.141,-.064);
		mat2 swivel=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)));
		p=anchor+swing(p-anchor,nod);
		NORMAL=swing(NORMAL,nod);
		p.xz=swivel*p.xz;
		NORMAL.xz=swivel*NORMAL.xz;
		float breathe=.006*sin(t)*smoothstep(.691,1.024,pc.y);
		p.y+=breathe;
		if(joint>4.5){
			float gesture=.151*max(.0,sin(t*.97))*smoothstep(-.138,-.008,-p.z-.224)*max(signum,.0);
			vec3 elbow=vec3(.23*signum,.806,-.109);
			p=elbow+swing(p-elbow,gesture);
			NORMAL=swing(NORMAL,gesture);
		}
	}else if(joint>.5 && joint<3.5) {
		// During the support half the shoe travels back at the exact
		// sidewalk speed. During the swing half lift and accelerate it ahead.
		float s=clamp(offset*2.-1.,0.,1.);
		vec2 goal=signum>.0?right:left;
		vec3 root=vec3(signum*.092,.94,0.);
		vec3 ankle=vec3(signum*.092,.08/up.y+goal.y,goal.x);
		ankle.y+=dot(ankle.xz,grade);
		vec3 diff=ankle-root-bob;
		float angle=atan(-diff.z,-diff.y);
		float arc=acos(clamp(length(diff)/.86,0.,1.));
		vec3 knee=root+bob+swing(vec3(0.,-.43,0.),angle+arc);
		if(joint<1.5){
			p=root+bob+swing(p-root,angle+arc);
			NORMAL=swing(NORMAL,angle+arc);
		}else if(joint<2.5){
			p=knee+swing(p-root+vec3(0.,.43,0.),angle-arc);
			NORMAL=swing(NORMAL,angle-arc);
		}else{
			float roll=walk*sin(6.283185*s)*-.256;
			p=upright(ankle,up)+swing(p-vec3(signum*.092,.08,0.),roll);
			NORMAL=swing(NORMAL,roll);
		}
	}else if(joint>3.5){
		vec3 pivot=vec3(.195*signum,1.411,-.014);
		float pitch=-.345*cos(offset*6.283185)*walk;
		if(joint>4.5){
			vec3 elbow=pivot+vec3(signum*.037,-.286,.033);
			float flex=.134+.237*walk*smoothstep(.0,.32,pitch);
			p=elbow+swing(p-elbow,flex);
			NORMAL=swing(NORMAL,flex);
		}
		p=pivot+bob+swing(p-pivot,pitch);
		NORMAL=swing(NORMAL,pitch);
	}else{
		p+=bob;
		float turn=.052*cos(t)*walk+look*smoothstep(1.47,1.56,VERTEX.y);
		vec2 line=vec2(cos(turn),sin(turn));
		p.xz=mat2(vec2(line.x,line.y),vec2(-line.y,line.x))*p.xz;
	}
	if(INSTANCE_CUSTOM.w<1.5 && abs(joint-3.)>.25){
		p=upright(p,up);
		NORMAL=upright(NORMAL,up);
	}
	VERTEX=p;
	float dye=seated?fract(dot(MODEL_MATRIX[3].xz,vec2(.457,.962))):fract(INSTANCE_CUSTOM.w);
	tone=vec3(.968+dye*.064,.892+.172*dye,.932+.098*dye);
}
void fragment(){
	vec3 cloth=texture(fibres,(pc.xz+pc.y*vec2(.4,.654))*7.5).rgb;
	vec3 tint=OUTPUT_IS_SRGB?COLOR.rgb:pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 detail=texture(wardrobe,UV).rgb;
	if(UV2.y>1.5 && pc.z>-.046){
		float cell=floor(UV.x*4.);
		vec2 chart=vec2((cell+.328+.154*pc.x)*.25,UV.y);
		vec3 back=texture(wardrobe,chart).rgb;
		detail=mix(detail,back,smoothstep(-.046,.048,pc.z));
	}
	float cloth_weight=UV2.y>1.5?.913:max(.0,UV2.y);
	tint=mix(tint,detail*.827,cloth_weight);
	float leather=float(UV2.y< -2.5 && UV2.y> -3.5);
	if(UV2.y< -2.5) {
		vec4 grain=texture(fibres,(pc.xy+pc.z*vec2(.19,.62))*3.765);
		tint*=.656+.197*grain.r+.487*grain.g;
		NORMAL=normalize(NORMAL+.068*vec3(grain.rg-.5,0.));
	}
	float hair=float(UV2.y < -.51 && UV2.y> -1.5);
	if(hair>.5){
		vec2 chart=UV*vec2(4.127,.474)+vec2(.078*UV.y,.057*UV.x);
		vec4 tuft=texture(fibres,chart);
		vec4 strand=texture(fibres,chart*vec2(3.1,1.27));
		tint*=.238+tuft.g*.622+strand.r*.335+tuft.b*.45;
		NORMAL=normalize(NORMAL+.116*vec3(strand.rg-.5,0.));
	}
	float ambient=smoothstep(.018,.304,pc.y);
	ALBEDO=tint*tone*(.867+.263*cloth.g)*(.644+.356*ambient)*(1.-wet*.164);
	ROUGHNESS=.79-.177*wet-hair*.222-leather*.228;
	SPECULAR=.26-hair*.11+leather*.113;
	AO=.411+.589*ambient;
}
