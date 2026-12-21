shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish.gdshaderinc"
#include "res://shaders/margin.gdshaderinc"
#include "res://shaders/brushwood.gdshaderinc"
#include "res://shaders/junctions.gdshaderinc"
#include "res://shaders/paving_shadows.gdshaderinc"
uniform sampler2D shelter : filter_linear_mipmap,repeat_disable,hint_default_white;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D land_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D land_n : repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://shaders/courts.gdshaderinc"
uniform sampler2D inset_c : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D inset_n : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D tar_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tar_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D scars_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D scars_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D settling : repeat_enable, filter_linear_mipmap_anisotropic;
// Grain, fatigue gain, longitudinal repair strip and station offset.
// White paint, ochre, edge wear, polished wheel track.
const vec4 apron=vec4(.751,.763,.828,.18);
const vec4 patina=vec4(1.089,.883,1.024,.093);
uniform sampler2D repairs : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float precipitation=0.;
uniform float sky_level=0.;
// Wheel-track fill, facade occlusion, grain strength and lit facets.
const vec4 flow=vec4(.681,.983,1.259,1.036);
#include "res://shaders/pools.gdshaderinc"
#include "res://shaders/rain_ring.gdshaderinc"
varying vec3 world;
varying vec4 data;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	data=COLOR;
}
float line_aa(float x,float middle,float radius,float aa) {
	return (1.-smoothstep(radius-aa,radius+aa,abs(x-middle)))*min(1.,radius/aa);
}
// Saw cuts and compacted infill over service trenches. The per-block
// seed is constant across the patch, so the recess and its tar bead stay
// registered in both the wet and the dry material, including on bends.
float trench_sdf(vec2 p,vec2 size,float r){
	vec2 q=abs(p)-size+r;
	return min(max(q.x,q.y),.0)+length(max(q,.0))-r;
}
vec4 repairs_in_street(vec2 road,vec2 pixel,vec4 hi,vec4 fine,vec4 middle){
	float station=road.y-14687.714;
	float section=floor((station+12.02)/36.471);
	float u=station-section*36.471;
	float a=hash_ground(vec2(section,section*.137));
	float b=hash_ground(vec2(-section,section*3.153));
	float c=hash_ground(vec2(section*.155,section*.886));
	float side=b>.478?1.:-1.;
	float run=u-7.33*c;
	float x=road.x*side-(.612+2.996*a);
	// Traces of two separate ducts entering the boulevard from the west.
	float shop_lead=1.-step(.5,abs(section));
	vec2 local=vec2(x-.067*b*run,run)+shop_lead*vec2(-1.154,2.117);
	float large=trench_sdf(local,vec2(.316,.516)+vec2(.288*c,.951*b),.079);
	local+=vec2(-.073+1.67*b,-4.717-3.55*a)+shop_lead*vec2(.445,-1.827);
	float small=trench_sdf(local,vec2(.292,.436)+vec2(.32*b,.64*a),.066);
	float d=min(large,small+6.32*step(.531,c));
	float flaw=d+.049*(hi.a-.5)+.113*(fine.g-.5)+.061*(middle.r-.5);
	float aa=clamp(.417*(pixel.x+pixel.y),.004,.095);
	float sheet=1.-smoothstep(-.012-aa,.008+aa,flaw);
	float bead=(1.-smoothstep(.012,.029+aa,abs(flaw+.013)))*(.697+.555*hi.a);
	float stress=1.-smoothstep(.056,.391+middle.g*.774,d+.281*(hi.b-.5));
	float chip=(1.-smoothstep(.035,.117+aa,abs(flaw)))*smoothstep(.491,.872,.45*fine.b+.55*hi.a);
	return vec4(sheet,min(1.,bead),stress,chip);
}
// The buried service duct under the old centre has cast inspection
// covers. Saw cuts follow the kerb, with isolated bitumen-filled joints.
// The trench patches consist of staggered lifts rather than a single
// repeated rectangle. Areas of polished stone alternate with sealed tar.
const vec4 repoint=vec4(.871,.638,1.605,.514);
vec4 old_paving(vec2 road,vec2 pixel,vec4 hi,vec4 fine,vec4 middle){
	float y=road.y-158.47;
	float cell=floor((y+8.38)/35.887);
	float u=y-cell*35.887;
	float a=hash_ground(vec2(cell,.279*cell));
	float b=hash_ground(vec2(.686*cell,cell));
	float side=b>.583?-1.:1.;
	vec2 frame=vec2(road.x*side,u-.477*a);
	float shiver=.139*(fine.r-.5)+.117*(hi.g-.5)+.176*(middle.b-.5);
	vec2 local=vec2(frame.x+1.974-.211*a-frame.y*.074,frame.y);
	local.x+=.057*(hi.a-.5)+.113*(middle.r-.5);
	float d=trench_sdf(local,vec2(.692+.167*b,.758+.419*a),.176);
	float joint=trench_sdf(local-vec2(.19+.238*a,1.391+.467*a),vec2(.632+.137*b,.566+.119*b),.156);
	float far_pad=trench_sdf(local-vec2(.731*a,3.187+1.321*a),vec2(.783-.143*a,.721+.237*b),.163);
	d=min(d,min(joint,far_pad));
	vec2 trench=vec2(frame.x-3.055+1.866*a,frame.y-1.752-6.642*b);
	trench.x+=.017*trench.y;
	float right=trench_sdf(trench,vec2(.558,.646+.767*b),.056);
	vec2 previous=trench+vec2(.166,2.781+2.854*a);
	right=min(right,trench_sdf(previous,vec2(.666+.152*a,.613+.38*b),.106));
	float old=min(d,right);
	vec2 cut=frame+vec2(.322-2.117*b,-13.75-5.256*a);
	old=min(old,trench_sdf(cut,vec2(1.151+.392*b,.246),.076));
	float fault=old+shiver;
	float filter_width=clamp(.346*(pixel.x+pixel.y),.004,.088);
	float repair=1.-smoothstep(-.012-filter_width,.011+filter_width,fault);
	float seal=smoothstep(.174,.713,.67*hi.b+.33*middle.g);
	float seam=(1.-smoothstep(.008,.045+filter_width,abs(fault-.007)))*(.249+.776*seal);
	// An older longitudinal strip sets back on each lift. Its cool,
	// brittle edge loses sections and splits into a hairline doublet.
	float curve=frame.x-1.071-.33*b-.231*sin(.372*frame.y+.615*a);
	float thread=curve+.316*(middle.r-.5)+.087*(hi.b-.5)+shiver*.774;
	float branch=thread-.276-.166*seal+.263*sin(frame.y*1.173);
	float depth=1.-smoothstep(.003,.029+pixel.x,abs(thread));
	depth=max(depth,(1.-smoothstep(.002,.021+pixel.x,abs(branch)))*max(.287,seal)*.89);
	float dry=smoothstep(.181,.614,.481*middle.b+.281*hi.b+.238*middle.g);
	float reach=1.-smoothstep(4.281,8.094,abs(frame.y+.921));
	seam=max(seam*repoint.y,depth*(.24+.824*dry)*reach*repoint.z);
	float pebbles=(1.-smoothstep(.043,.16,abs(fault)))*smoothstep(.47,.758,.372*fine.a+.628*hi.a);
	float spread=1.-smoothstep(.04,.376+.46*middle.g,old);
	return vec4(repair*repoint.x,min(1.,seam),spread*repoint.w,pebbles*.782);
}

void fragment(){
	vec2 p=world.xz;
	float dist=distance(CAMERA_POSITION_WORLD,world);
	float s=UV.y;
	float x=abs(UV.x);
	float half_w=UV2.x;
	float road_id=floor(data.a*31.+.5);
	float freeway=step(8.,half_w);
	float concrete=1.-step(.4,abs(UV2.y-1.));
	float dirt=step(1.5,UV2.y);
	// Distance to any *other* piece of road at the same height. A crossing
	// underneath a viaduct must have no effect on the deck up above.
	vec3 joining=junction(road_id,UV);
	float gap=(joining.r-.5)*20.;
	float entering=1.-smoothstep(-.116,2.335,gap);
	float divides=1.-smoothstep(-.182,1.881,gap);
	float meets_grit=smoothstep(.638,.712,joining.g);
	float loop=1.-step(.5,road_id);
	float orchard=1.-step(.5,abs(road_id-3.));
	float cape=1.-step(.48,abs(road_id-15.));
	float forest=1.-step(.48,abs(road_id-16.));
	float hamlet=step(16.5,road_id);
	float salt=cape+loop*max(max(zone(s,15468.,15760.,42.),zone(s,17372.,17926.,42.)),zone(s,16689.,17076.,37.));
	float village=max(orchard*zone(s,943.,1434.,10.),hamlet);
	float avenue=hamlet*(road_id==17.?zone(s,94.,282.,32.):.512);
	float main_st=orchard*zone(s,1730.,2104.,10.);
	float derelict=max(loop*zone(s,15140.,15424.,10.),forest*.843);
	float port=loop*zone(s,14615.,15090.,12.);
	float town=max(max(village,derelict),max(main_st,port));
	float alpine=smoothstep(138.,198.,world.y)*smoothstep(220.,540.,-world.z)*(1.-smoothstep(90.,324.,world.x));
	float dry_snow=precipitation*alpine*(1.-data.b);
	float age=clamp(.63+.27*salt+.37*derelict-.35*freeway-.30*concrete-.17*main_st,.12,1.);
	vec4 broad=texture(fibres,p*.0187);
	vec4 middle=texture(fibres,p*.131);
	vec4 fine=texture(fibres,p*.984);
	vec2 smudge=UV*vec2(.122,.0172);
	float dragged=texture(fibres,smudge).g;
	// Break up repetition over long road distances using independent world & lane projections.
	vec2 q=(UV+vec2(.031*(middle.g-.5)+.46*(broad.r-.5),.68*(broad.g-.5)))*vec2(.078125,.01953125);
	q.x+=.121*sin(s*.0355)+.344*sin(s*.0065);
	// Old bitumen is exposed a little at a time. Stagger the
	// lengthwise seams, preserving metric relief-mapping steps.
	q+=salt*(apron.zw+vec2(.0089*(middle.b-.5)+.013*(broad.g-.5),.041*(broad.r-.5)));
	vec4 repair=texture(repairs,q,-.731);
	vec4 hi=texture(relief,q,-.633);
	float patch=smoothstep(.22,.56,repair.g+.14*(hi.b-.5))*smoothstep(.15,.55,broad.b);
	float split=mix(.31,1.,smoothstep(.294,.681,.328*broad.r+.402*middle.r+.27*hi.b));
	float cracks=sat1(repair.r*1.19+repair.a*.068)*split*(.441+.774*age)*(1.-.269*main_st);
	float pit=smoothstep(.13,.74,repair.b+.21*(hi.b-.5))*smoothstep(.18,.48,broad.g)*age;
	float wall=.0;
	float sunken=.0;
	if(salt>.01 && dist<39.){
		// Local relief mapping only inside a break in the wearing course.
		// Solve the first crossing of a view ray with the recessed gravel.
		float crumble=.187*(fine.r-.5)+.28*(hi.b-.5)+.103*(middle.g-.5);
		float scab=smoothstep(.21,.863,repair.b+crumble);
		float fade=(1.-smoothstep(19.,39.,dist))*salt;
		vec2 up=vec2(dot(VIEW,TANGENT),dot(VIEW,BINORMAL));
		vec2 step_uv=-up*vec2(.078125,.01953125)*(.044/max(dot(VIEW,NORMAL),.18));
		vec2 dx=dFdx(q);
		vec2 dyq=dFdy(q);
		float depth=scab*(.74+.263*hi.a);
		if(depth>.026){
			float t=.0;
			float ahead=depth;
			for(int i=1;i<=5;i++){
				float height=float(i)*.2;
				float sample_h=textureGrad(repairs,q+height*step_uv,dx,dyq).b;
				float behind=smoothstep(.21,.863,sample_h+crumble)*(.74+.263*hi.a)-height;
				if(behind<.0){
					t+=.2*ahead/max(.0001,ahead-behind);
					break;
				}
				ahead=behind;
				t=height;
			}
			sunken=fade*t;
			wall=fade*max(0.,scab-t);
		}
		float trough=smoothstep(.373,.722,.56*broad.g+.44*middle.b);
		pit*=1.-salt*.729*(1.-trough);
		pit=mix(pit,pit*(.52+.58*scab),fade);
	}
	float outer=half_w-x;
	float lane=mix(min(half_w*(.435-.051*(cape+forest)-.093*hamlet),2.4),2.21,freeway);
	float line_x=mix(x,4.26-abs(x-4.26),freeway);
	float trace=abs(abs(line_x-lane)-.807);
	float track=exp(-pow(trace*2.08,2.));
	float verge=1.-smoothstep(.20,.95,outer-.866*salt+.749*cape+(middle.r-.5)*.88+(fine.g-.5)*.13);
	verge*=1.-entering;
	float dust=sat1(.75*verge+smoothstep(.55,.82,dragged*.37+middle.r*.31+broad.r*.32)*.7);
	float shoulder=half_w-mix(.813,1.19,freeway)-.591*salt+.734*cape;
	float aa=clamp(fwidth(UV.x)*.59,.004,.18);
	float dy=min(fwidth(s)*.54,.5);
	float broken=1.-smoothstep(2.17-dy,2.24+dy,abs(mod(s+5.156,10.3125)-5.156));
	float offset=.012*(middle.b-.5)+.023*(hi.b-.5);
	float scuff=(.025*(hi.a-.5)+.022*(middle.g-.5)+.032*(fine.a-.5))*salt;
	float edge=line_aa(x,shoulder+offset+scuff,.067-.013*salt,aa);
	float single=line_aa(x,0.+offset,.062,aa)*broken;
	float double_line=line_aa(x,.149+offset,.052,aa);
	float centre=mix(single,double_line,max(freeway,smoothstep(.44,.57,data.g)*(1.-salt)*(1.-town)));
	float legacy=line_aa(x,.095+offset+scuff,.059+.017*(fine.b-.5),aa);
	// The remnants of an old continuous line show through the newer
	// edge. The two sides wear at different rates under passing tyres.
	float stain=smoothstep(.29,.607,.423*dragged+.374*middle.g+.203*hi.b);
	float yellow=legacy*(.469+.456*broken+.215*stain)*(.797+.216*smoothstep(.417,.718,hi.b));
	yellow*=mix(1.,.716,step(.0,UV.x));
	centre=mix(centre,yellow,salt);
	float lanes=freeway*line_aa(x,4.19+offset,.068,aa)*broken;
	float breakup=.26*middle.b+.26*hi.b+.282*fine.b+.198*dragged;
	float flake=smoothstep(.163+age*.178,.371+age*.22,breakup);
	float paint=mix(.93,.235+.62*flake,age)*(1.-.94*patch)*(1.-.86*cracks)*(1.-pit)*smoothstep(.12,.58,data.r);
	// Chips several centimetres across keep their irregular silhouettes
	// when filtered at driving distance. Both sides of the stripe wear independently.
	vec2 flake_uv=UV*vec2(.457,.155);
	vec3 chip=texture(fibres,flake_uv,-.329).rgb;
	float lost=.727*chip.b+.177*middle.r+.096*fine.r;
	float stamp=smoothstep(.414,.561,lost);
	float scrape=smoothstep(.434,.569,.537*chip.g+.282*fine.r+.181*middle.r);
	paint*=mix(1.,.139+.89*scrape,.189*age+.381*salt);
	float flecks=smoothstep(.369,.611,.61*hi.b+.39*hi.a);
	paint*=mix(1.,(.047+.937*stamp)*(.312+.919*flecks),salt);
	paint*=1.-.227*salt*smoothstep(.44,.67,middle.g+.147*(hi.a-.5));
	float streak=.48*chip.g+.294*hi.b+.226*fine.g;
	float strip_loss=1.-smoothstep(.279,.539,streak+.078*(broken-.5));
	float renewal=smoothstep(.414,.613,.713*chip.r+.287*middle.b);
	float lift=patina.z*(.783*strip_loss+.212*scrape);
	float residue=(.096+.139*flecks)*stamp*renewal*(1.-pit)*smoothstep(.16,.671,data.r);
	paint=mix(paint,sat1(paint*(1.-lift)+residue),salt);
	edge*=mix(1.,patina.x,salt);
	centre*=mix(1.,patina.y,salt);
	paint*=1.-smoothstep(122.,459.,dist);
	vec3 col;
	vec4 nr;
	vec2 delta=vec2(0.);
	float puddle=0.;
	float runoff=0.;
	float contact=1.;
	float rut=0.;
	vec4 infill=vec4(0.);
	if(dirt<.5) {
		vec2 u=p*.346;
		vec2 a=mat2(vec2(.781,.624),vec2(-.624,.781))*p*.3156;
		vec2 b=p*.22+vec2(.44,.164);
		vec3 asphalt=texture(tar_c,u).rgb;
		vec4 asphalt_nr=texture(tar_n,u);
		vec3 wear=texture(wear_c,a).rgb;
		vec4 wear_nr=texture(wear_n,a);
		float w=smoothstep(.295,.716,broad.r*.54+middle.r*.22+hi.b*.24)*age;
		float gn=smoothstep(.224,.721,hi.b*.54+broad.b*.31+middle.g*.15);
		wear=mix(wear,texture(scars_c,b).rgb,gn);
		wear_nr=mix(wear_nr,texture(scars_n,b),gn);
		col=mix(asphalt,wear,w);
		nr=mix(asphalt_nr,wear_nr,w);
		float coarse=1.-smoothstep(5.,44.,dist);
		delta+=((texture(tar_n,u*3.13).rg-.5)*.54+vec2(fine.a-.5,hi.a-.5)*.12)*coarse;
		col*=mix(1.,.743+fine.a*.513,coarse);
		// Near the shore only a fraction of each stone protrudes from
		// the asphalt. Most of the traffic-polished binder is smoother.
		float sheen=smoothstep(.193,.796,.316*dragged+.281*middle.b+.403*fine.a);
		col=mix(col,vec3(.088,.09,.093)*(.866+.258*sheen),salt*.332);
		if(dist<56.){
			// A separate density of pale aggregate stones catches light just
			// above the bitumen between tyre tracks. Fade before subpixel sizes.
			vec2 local=mat2(vec2(.73,.684),vec2(-.684,.73))*p*.181;
			vec4 flecks0=texture(fibres,local,-.695);
			vec4 flecks1=texture(fibres,p*.314,-.75);
			float pit_sand=smoothstep(.647,.805,flecks1.a*.62+flecks0.a*.38);
			float flint=smoothstep(.642,.782,.758*flecks0.a+.242*flecks1.b);
			float rockshine=(.161+.628*coarse-.016*salt)*(1.-village)*mix(1.,apron.x,salt);
			col*=1.+coarse*rockshine*(.946*(flecks0.a-.53)-.768*pit_sand);
			col+=vec3(.243,.215,.178)*flint*rockshine*coarse;
			delta+=(vec2(flecks0.a,flecks1.a)-.5)*.331*coarse*rockshine;
		}
		if(concrete+village>.01){
			float t=mix(10.,11.,step(.05,village));
			vec2 coords=vec2(UV.y,UV.x)*mix(.251,.483,village);
			coords+=(vec2(middle.r,fine.r)-.5)*vec2(.024,.004)*village;
			vec3 pavement=tile_fetch(land_c,t,coords).rgb;
			vec4 pv_n=tile_fetch(land_n,t,coords);
			// Polished traffic ruts, sandy grout and a narrow, rotated
			// course of dark stones at either edge of a village street.
			float course=smoothstep(.04,.011,abs(outer-.748))+.815*smoothstep(.767,.721,outer);
			float polish=track*.46+smoothstep(.238,.68,middle.r)*.217;
			vec3 edging=tile_fetch(land_c,11.,coords.yx*1.14).rgb;
			pavement=mix(pavement,edging*vec3(.69,.66,.63),min(1.,course)*village);
			pavement*=1.-village*(.188+.132*polish+.195*verge+(.5-broad.g)*.42);
			float grout=smoothstep(.168,.713,hi.b*.319+broad.r*.34+middle.g*.341);
			// Asphalt skim over setts. The thin top layer has worn away next
			// to the gutters, in potholes and on the older market approach.
			float laid=.676+.307*grout;
			if(village>.01){
				vec2 patch_uv=vec2(UV.y,UV.x)*.711+middle.gr*.019;
				vec3 setts=texture(inset_c,patch_uv).rgb;
				vec4 setts_n=texture(inset_n,patch_uv);
				float classic=avenue;
				float course_edge=1.-smoothstep(.346,1.08,outer+.497*(middle.r-.5));
				float broken=smoothstep(.53,.73,breakup+.276*pit+.172*patch+.043*cracks);
				float expose=smoothstep(.454,.648,.359*middle.r+.218*hi.r+.423*middle.g);
				float uncover=clamp(.22-.163*classic+broken*.684+course_edge*.893+.415*expose*classic,.0,1.);
				col*=vec3(1.651,1.493,1.374);
				col=mix(col,setts*1.153,uncover);
				col*=1.-classic*(.012+.236*(.474-broad.r)+.35*(.49-fine.a)+.261*(.461-hi.b));
				col*=1.-classic*track*(.077+.118*middle.r);
				nr=mix(nr,vec4(1.-setts_n.g,setts_n.r,setts_n.ba),uncover);
				laid=mix(laid,.065+.75*course_edge+.057*grout,.197+.803*classic);
			}
			col=mix(col,pavement,.82*concrete+laid*village);
			nr=mix(nr,vec4(1.-pv_n.g,pv_n.r,pv_n.ba),max(concrete,laid*village));
		}
		float joint=1.-smoothstep(.008,.028+dy,abs(mod(s+.007*(hi.b-.5)+4.8,9.6)-4.8));
		col*=vec3(.989,1.,1.039)*(1.-joint*(.024+.45*concrete))*(.735+.29*hi.b+.26*broad.b);
		col*=1.+(.5-dragged)*.201-track*(.107+.119*dragged);
		vec3 new_tar=asphalt*vec3(.53,.54,.56)*(.76+.36*hi.b);
		col=mix(col,new_tar,patch*(.37+.53*age)*(1.-village*.88+hamlet*.577));
		col=mix(col,vec3(.129,.101,.076)*(.72+middle.g*.53),dust*(.34+.42*verge));
		if(verge+pit>.008) {
			vec3 gravel=tile_fetch(land_c,7.,p*.64).rgb;
			col=mix(col,gravel*.56,verge*.61);
			col=mix(col,gravel*(.16+.144*hi.a),pit);
		}
		contact=1.-min(.906,(cracks*.742+pit*.385+repair.a*.163)*(.69+.37*age)*(1.-.84*village+.549*hamlet));
		col*=contact*(1.-salt*.021);
		if(dist<38. && village<.99){
			// Sparkle of irregular mineral grains embedded flush with the tar.
			// Sample in metres so the material stays fixed when turning.
			vec4 aggregate=texture(fibres,p*mat2(vec2(.175,.121),vec2(-.121,.175)),-.98);
			float bits=.613*aggregate.a+.249*aggregate.b+.138*fine.a;
			float shard=smoothstep(.57,.759,bits);
			float voids=1.-smoothstep(.24,.451,aggregate.a+.158*(fine.g-.5));
			float macro=(1.-village)*(1.-smoothstep(8.,34.,dist))*(.4+.316*salt+.214*derelict);
			macro*=mix(1.,apron.x,salt);
			col=col*(1.+macro*((bits-.531)*1.17-.44*voids))
				+vec3(.132,.129,.117)*shard*macro*contact;
			delta+=(aggregate.rb-.5)*.216*macro;
			// A sparse population of flint fragments catches light above
			// the dark binder even when individual grains are subpixel.
			float silica=smoothstep(.706,.809,aggregate.a*.768+.232*fine.g);
			col+=vec3(.232,.211,.174)*silica*salt*coarse*contact;
		}
		float grime=smoothstep(.338,.676,dragged*.411+.391*middle.r+.198*hi.b);
		col*=mix(vec3(1.),vec3(1.035,1.053,1.039)*(.819+.384*grime),salt);
		// Ingrained ochre dust, especially in the travelled direction,
		// between the parallel patches of the old wheel track.
		float aged=1.-smoothstep(.271,.564,abs(x-lane+(middle.r-.5)*.371));
		float dry_dust=(.317*grime+.049)*(.58+.617*hi.b)*(.21+.79*aged);
		col=mix(col,vec3(.252,.197,.133),dry_dust*salt*(1.-wet)*(.774-.39*patch)*contact);
		float scuffed=smoothstep(.458,.73,.279*hi.a+.29*dragged+.243*fine.b+.188*middle.g);
		float polish=1.-smoothstep(.024,1.04,abs(trace-.14)+.284*(middle.g-.5));
		float gritlight=1.+salt*(.116+.109*scuffed+.29*polish+.081*(hi.a-.5)+.162*(fine.g-.5));
		col*=gritlight;
		col*=mix(vec3(1.),vec3(.828,.924,1.029),salt*track);
		if(salt>.001){
			float arc=abs(x-lane+(middle.r-.5)*.242+(hi.g-.5)*.117);
			rut=1.-smoothstep(.128,.629,abs(arc-.904)+.147*(middle.b-.5));
			float groove=1.-smoothstep(.06,.257,abs(arc-.872)+.326*(hi.b-.5));
			float crease=track*.37+.63*groove;
			col*=1.-salt*.278*smoothstep(.36,2.139,x)*(.893+.173*middle.g);
			col*=mix(vec3(1.),vec3(.74,.796,.871),crease*salt);
			float backfill=.607+.482*verge+.306*hi.a+.306*middle.r;
			col*=1.+salt*(backfill-1.)*.461;
			// Dull black aggregate beneath the powder that gathers on
			// the edges of the tyre paths. Bevel the irregular repair lip.
			float swept=smoothstep(.257,.819,track*.656+.444*aged+.14*grime);
			float saltfilm=clamp(1.026-.208*swept-.19*groove+.483*(fine.b-.5)+.248*(hi.a-.5),.29,1.38);
			col*=mix(vec3(1.),vec3(.942,.876,.872)*saltfilm,salt*(1.-.633*wet));
			float wheelbar=smoothstep(.32,.653,.41*hi.a+.23*middle.g+.36*dragged);
			float travel=(.164+.134*aged+.07*wheelbar)*(1.-verge);
			col=mix(col,vec3(.09,.091,.092)*(.871+.157*wheelbar),travel*salt*(1.-wet)*(.678+.275*contact));
			col=mix(col,col*vec3(.451,.413,.382),verge*salt*smoothstep(.953,1.61,verge*1.27+.322*middle.r));
			float fill=smoothstep(.019,.384,sunken);
			// Coarse exposed aggregate in the cavity. A brighter fractured
			// edge appears on the spill side before the dark bevel.
			float aggregate=.38*fine.r+.227*hi.b+.393*fine.a;
			float quartz=smoothstep(.561,.739,aggregate+.119*(hi.r-.5));
			float hole=smoothstep(.233,.67,aggregate);
			vec3 gravel=vec3(.084,.083,.074)*(.141+1.123*hole)+vec3(.215,.181,.121)*quartz;
			col=mix(col,gravel,fill*(.427+.317*hi.b));
			col+=vec3(.05,.041,.028)*quartz*smoothstep(.01,.22,wall);
			col*=1.-.741*wall;
			delta+=wall*vec2(.146,.45)+fill*(hi.ra-.5)*.331;
			// Bitumen pads for the pairs installed in routekit.gd. Run
			// the sealant along a shortened, irregular saw cut at each
			// plate. Only fragments survive between successive plates.
			float interval=mix(11.,12.,cape);
			float cycle=(s-mix(15485.,25.,cape))/interval;
			float stud=(fract(cycle+.5)-.5)*interval;
			float pour=hash_ground(vec2(floor(cycle+.5),sign(UV.x)*171.5));
			float leach=middle.g*.312+hi.r*.161+fine.b*.276+dragged*.251-.5;
			float tar_length=abs(stud+.187*(pour-.5)+.113*leach);
			float wing=abs(x-.263-.033*(hi.b-.5)-.024*(middle.g-.5));
			float tarred=(1.-smoothstep(.043,.079+aa,wing+.071*leach))*smoothstep(.156,.616,dragged);
			float border=(1.-smoothstep(.004,.012+aa,abs(wing-.062+.027*leach)))*(.64+.36*hi.b);
			float joint_fade=smoothstep(.316,.631,.512*dragged+.277*middle.g+.211*hi.b);
			float pad=1.-smoothstep(.146+pour*.141,.28+.388*pour+min(dy,.65),tar_length+.262*leach);
			float cracked=smoothstep(.37,.73,.664*middle.b+.224*hi.b+.112*fine.b);
			float binder=clamp(.065+.069*joint_fade+.318*cracked+pad*1.019,.05,1.19);
			float seam=tarred*(.469+1.468*joint_fade)*binder;
			border*=(.205+1.297*joint_fade)*binder;
			delta.x+=salt*pad*border*sign(x-.263)*.089;
			// Old wheel ruts collect buff fines in the middle of both
			// lanes. A narrower dark polish marks the tyre footprints.
			float path=abs(x-lane-.163+(.796*middle.b+.204*fine.b-.5)*.136);
			float fan=1.-smoothstep(.081,.417,path+.186*(hi.a-.5)+.063*(middle.g-.5));
			float trace_edge=abs(path-.849);
			float scrub=1.-smoothstep(.037,.241,trace_edge+.116*(middle.g-.5));
			float sand=fan*(.311+.694*wheelbar+.21*joint_fade);
			float landward=1.-step(.0,UV.x);
			float glaze=salt*(1.-wet)*(.704+.296*contact);
			col*=1.-glaze*(.115*landward+.164*scrub+.132*seam);
			col=mix(col,vec3(.218,.157,.088),glaze*min(.322,sand*(.128+.076*landward))*(1.-.473*fill));
			col*=1.-salt*clamp(seam*.314+border*.421,.0,.853);
			col*=1.-salt*line_aa(x,.0,.041,aa)*.277;
		}
		delta+=(hi.rg*2.-1.)*(.46+.47*age)*(1.-.87*village);
		if(entering>.0) {
			// A continuous world-locked layer covers both ribbons as they merge.
			float tone=smoothstep(.316,.682,.462*broad.r+.344*middle.r+.194*fine.r);
			vec3 hub=mix(asphalt,texture(wear_c,a).rgb,tone*.716);
			hub*=.683+.36*broad.b+.261*middle.r+.111*(fine.a-.5);
			col=mix(col,hub,entering);
			nr=mix(nr,asphalt_nr,entering);
			delta*=1.-.79*entering;
			contact=mix(contact,1.,entering);
		}
		// Exposed sand and light aggregate bleach the asphalt along the
		// harbour. Hold back the effect on dark patches and in wet grooves.
		float chalk=(.954*port+.892*main_st)*(1.-wet*.755)*(1.-patch*.712);
		float fines=smoothstep(.22,.795,.52*middle.g+.315*broad.b+.165*hi.a);
		col*=mix(vec3(1.),vec3(1.94,1.644,1.427),chalk*(.46+.641*fines));
		float works=(port+.761*main_st+derelict*.634+.861*avenue)*(1.-entering)*(1.-smoothstep(24.,63.,dist));
		if(works>.001){
			if(hamlet>.5)infill=old_paving(UV,vec2(aa,dy),hi,fine,middle)*works;
			else infill=repairs_in_street(UV,vec2(aa,dy),hi,fine,middle)*works;
			col=mix(col,asphalt*vec3(.814,.79,.769)*(.727+.382*hi.b+avenue*.168),infill.x*.906);
			if(hamlet>.5){
				// Fine pale grit settles in the worn crown between wheel
				// tracks. The porous skim on a repair is less reflective.
				float grain=.577*hi.a+.261*fine.r+.162*middle.g;
				float loose=1.-smoothstep(.039,.407,abs(x-lane+.31*(middle.b-.5)));
				float limestone=(.292+.708*grain)*loose*(1.-wet)*(.3+.7*contact);
				col=mix(col,vec3(.236,.184,.131),works*limestone*.313*(1.-infill.x));
				col*=1.-infill.x*(.098+.363*grain);
				col*=1.-infill.z*.061;
				nr.b=mix(nr.b,.841,infill.x*.758);
			}
			col*=1.-.786*infill.y;
			col*=1.-.624*infill.w;
			float rough_edge=infill.y+infill.w;
			delta+=(hi.rg-.5)*rough_edge*.494;
			contact*=1.-.498*infill.y;
			paint*=1.-.881*infill.x;
		}
		paint*=1.-village;
		edge*=(1.-divides)*(1.-.524*main_st);
		float lane_end=smoothstep(-1.831,.961,gap);
		// Cracked narrow enamel marking at the end of the parallel bays.
		// The paint is interrupted through driveways and under repairs.
		if(port>.001){
			float side_bar=s-14711.+UV.x*.349+offset;
			float bay_end=abs(side_bar);
			float gate=zone(bay_end,9.233,30.365,.174);
			float margin=3.984+scuff+.014*(middle.b-.5);
			float rule=line_aa(x,margin,.057,aa);
			float cut=1.-smoothstep(.078-dy,.081+dy,abs(side_bar+15.341));
			cut*=smoothstep(margin-.039-aa,margin+aa,x)*(1.-smoothstep(5.43,5.51+aa,x));
			float flaking=.13+.87*smoothstep(.321,.619,chip.b*.467+hi.b*.237+middle.g*.296);
			float fade=1.-.596*smoothstep(16.281,25.39,bay_end);
			float parallel=gate*max(rule,cut)*flaking*(.097+.674*paint)*fade*(1.-smoothstep(23.,72.,dist));
			col=mix(col,vec3(.69,.651,.533),parallel);
			centre*=.557+.32*scrape;
		}
		// Recessed crosswalks on Bay Avenue. The openings of the two
		// service streets are staggered by six metres across the crown.
		if(loop>.5 && abs(s-14711.)<14.){
			float station=s-14711.+UV.x*.349+offset;
			float band=abs(station);
			float crosswalk=line_aa(abs(band-7.37),1.053,.104,dy);
			float stop=line_aa(band,9.117,.18,dy)*smoothstep(.016,.162,-station*UV.x);
			stop*=1.-smoothstep(4.29,4.47,x);
			float speck=.673+.327*smoothstep(.37,.644,.33*middle.g+.67*fine.r);
			float coating=max(stop,crosswalk)*speck*(.356+.677*paint);
			col=mix(col,vec3(.633,.591,.521),coating);
			centre*=smoothstep(9.2,9.4,band);
			edge*=smoothstep(8.92,9.09,band);
		}
		centre*=lane_end;
		lanes*=lane_end;
		// Teeth across the approach lane and the broken give-way bar.
		// A smaller centre arrow uses the same extent as a painted triangle.
		float approach=8.-9.*joining.b;
		float end_line=1.-smoothstep(.064,.118+dy,abs(approach+.302));
		end_line*=1.-smoothstep(.358,.376+aa,abs(mod(x,1.)-.5));
		float tooth=1.-smoothstep(.216,.238+aa,abs(mod(x+.127,.648)-.324)+.366*max(approach,.0));
		tooth*=smoothstep(-.096,.034,approach)*(1.-smoothstep(.531,.667,approach));
		float yield_paint=max(end_line,tooth)*smoothstep(.202,.349,x)*(1.-smoothstep(shoulder-.37,shoulder-.18,x));
		yield_paint*=smoothstep(.2,.772,gap)*step(.659,joining.b)*(1.-town*.74);
		col=mix(col,vec3(.69,.66,.599),yield_paint*paint*(.567+.432*stamp));

		col=mix(col,vec3(.657,.627,.55),max(lanes,edge*(1.-.83*town-.27*salt))*paint);
		col=mix(col,vec3(.787,.489,.176),centre*paint*(1.+.117*salt)*(1.-.69*derelict-.622*main_st));
		// Wet asphalt darkens before water pools. Saturated basins have almost flat normals.
		float level=.43*broad.g+.215*middle.r+.125*hi.b+.145*dragged+.085*fine.g;
		level+=pit*.23+cracks*.161+track*.062-patch*.047+.11*verge;
		level+=.093*infill.x+.061*infill.w-.056*infill.y;
		// Rut bottoms fill first, then water connects across the sinking
		// roadbed. Gutter and centre have different longitudinal drainage.
		float gutter=1.-smoothstep(.39,1.39,abs(outer-.326)+.62*(fine.b-.5));
		float sag=smoothstep(.342,.727,dragged*.72+hi.a*.28);
		level+=derelict*(.058+.057*sag+.079*gutter-.121*forest)+town*gutter*.141;
		if(derelict>.0){
			// Water collects on the inside of a tyre groove or in the
			// drain by the kerb. Sloping woodland reaches drain more quickly.
			float groove=smoothstep(.376,.62,dragged*.63+middle.r*.37);
			float transom=1.-smoothstep(.243,.474,abs(fract(.157*UV.y+.049*middle.b)-.5));
			level+=derelict*(.084*groove-.029+.04*transom);
			// A worn road is crowned below the surviving stone. Each wheel
			// course has its own wandering drain and a broken dam on one side.
			float crown_h=UV.x+.096*(middle.g-.5)+.19*(broad.b-.5);
			float runnel=abs(abs(abs(crown_h)-.45*half_w)-.81);
			float furrow=1.-smoothstep(.078,.42,runnel);
			vec2 drift=vec2(.127*crown_h,.057*s)+.032*(middle.rb-.5);
			vec3 basin=texture(fibres,drift,-.32).rgb;
			float concave=.188*(basin.g-.5)+.122*(fine.b-.5)+.09*(middle.g-.5);
			level+=derelict*mix(1.,.447,forest)*(concave-.127+.031*furrow-.022*infill.x+.026*gutter);
			// A shallow depression connects wheel ruts. Variation at the
			// scale of a grain has little effect under a standing sheet.
			float fill_sheet=derelict*smoothstep(.31,.848,wet)*(1.-.827*forest);
			float rise=fill_sheet*flow.x;
			level=mix(level,.572+.097*(broad.g-.5)+.165*(basin.g-.5)+.04*furrow,sat1(rise*.527));
			level+=rise*(.058+.044*gutter+.019*transom);
		}
		float rim=derelict*smoothstep(.31,.848,wet)*max(flow.x-.555,.0)*.314;
		puddle=smoothstep(.931-wet*.54-rim,1.014-wet*.556+rim,level)*wet;
		runoff=smoothstep(.247,.639,level)*wet;
	} else {
		vec2 uv=p*.347;
		float gravel=step(2.5,UV2.y);
		float mix_stone=smoothstep(.36,.736,broad.b*.48+middle.r*.52+.214*gravel-.096*track);
		vec3 loose=strata(upland_c,6.,uv*.746).rgb;
		vec3 dust_c=tile_fetch(land_c,8.,p*.305).rgb;
		col=mix(loose,dust_c,.279+.196*track);
		col=mix(col,strata(upland_c,7.,p*.299).rgb,mix_stone);
		nr=mix(strata(upland_n,6.,uv*.746),strata(upland_n,7.,p*.299),mix_stone);
		col*=mix(vec3(1.,.975,.963),vec3(.931,.982,1.06),gravel)*(.751+hi.b*.483+dragged*.128-.15*track);
		// Irregular furrows and tyre cross-cuts. UV.x measures lateral metres.
		vec2 trail=UV+vec2(.228*sin(.119*s)+.47*sin(.043*s)+.081*(fine.b-.5),.0);
		float rut=abs(abs(abs(trail.x)-half_w*.449)-.822);
		float sink=exp(-pow(rut*3.1,2.));
		float edge_mix=1.-smoothstep(.261,2.15,outer+.617*(middle.r-.5)+.188*(fine.b-.5));
		float impressions=texture(fibres,trail*vec2(.246,.031)).g;
		float crown=1.-smoothstep(.086,.548,abs(trail.x)+.31*(middle.g-.5));
		float lip=1.-smoothstep(.0,.051,abs(rut-.261+.081*(fine.a-.5)));
		float voids=smoothstep(.612,.817,.361*impressions+.267*middle.r+.372*broad.g);
		float cross=(1.-smoothstep(.219,.476,abs(fract(s*6.912+rut*1.654+.121*fine.g)-.5)));
		cross*=1.-smoothstep(.009,.058,dy);
		col*=1.-.274*sink-.19*crown-.366*voids-(.046+.094*wet)*cross*sink+.133*lip;
		if(wet>.03){
			float muddy=wet*smoothstep(.096,.679,.313*sink+.441*impressions+.482*middle.r)*(1.-.41*gravel);
			vec2 slip=trail*vec2(.416,.303);
			col=mix(col,strata(upland_c,4.,slip).rgb,muddy);
			nr=mix(nr,strata(upland_n,4.,slip),muddy*.916);
		}
		col=mix(col,grit_colour(p,gravel,texture(fibres,p*.248).g),edge_mix);
		col*=.874+hi.b*.233;
		if(entering>.0) {
			float tone=smoothstep(.316,.682,.462*broad.r+.344*middle.r+.194*fine.r);
			vec2 coords=mat2(vec2(.781,.624),vec2(-.624,.781))*p*.3156;
			vec3 hub=mix(texture(tar_c,p*.346).rgb,texture(wear_c,coords).rgb,tone*.716);
			hub*=.683+.36*broad.b+.261*middle.r+.111*(fine.a-.5);
			hub=mix(hub,grit_colour(p,.817,middle.g),meets_grit);
			float spread=entering+(fine.b-.5)*.51*entering*(1.-entering);
			col=mix(col,hub,spread);
			nr=mix(nr,texture(tar_n,p*.346),spread*(1.-meets_grit));
		}
		delta+=.421*(hi.rg-.5);
		delta.x+=.216*lip*(1.-edge_mix)*sign(trail.x);
		float basin=.344*middle.r+.391*broad.b+.112*voids+.087*sink+.133*(1.-impressions)+.146*pit;
		puddle=smoothstep(.617,.745,basin)*wet*(1.-edge_mix*.741);
		runoff=wet*smoothstep(.279,.758,basin)*(.7+.3*sink);
	}
	if(dirt<.5 && concrete<.5 && outer<.127){
		float feather=smoothstep(-.074,.674,-outer+.224*(fine.g-.5))*(1.-entering)*(1.-derelict*loop);
		vec3 soil=tile_fetch(land_c,7.,p*.64).rgb;
		col=mix(col,soil*(.36+.483*middle.g),feather*.869);
		nr=mix(nr,tile_fetch(land_n,7.,p*.64),feather*.818);
		puddle*=1.-feather;
	}
	float level_snow=max(dry_snow,frost_zone(world)*(1.-data.b));
	float slush=.0;
	if(level_snow>.003){
		float clearing=.877-.529*dirt;
		float ice=smoothstep(.141,.743,level_snow+.318*(broad.b-.5)+.277*(fine.r-.5));
		float build_up=sat1(.113+.926*verge+.417*dirt+(.61-.283*dirt)*(1.-track)*smoothstep(.171,.786,middle.r));
		slush=ice*build_up*(1.-clearing*track*.598);
		vec2 trail=vec2((x-half_w*.45)*.25+.5,s*.172);
		vec3 compressed=strata(upland_c,1.,trail).rgb;
		vec3 frost=strata(upland_c,3.,p*.323).rgb;
		vec3 snowfall=snowdrift(p,broad.b);
		vec3 packed=mix(frost,compressed,.714*dirt);
		float edge_level=smoothstep(.089,.83,verge-.173*track);
		vec3 layers=mix(packed,snowfall,edge_level);
		col=mix(col,layers,slush);
		nr=mix(nr,strata(upland_n,1.,trail),slush*.566);
	}
	float damp=wet*(1.-slush)*(1.-.91*data.b);
	puddle=puddle*(1.-.91*data.b)*(1.-slush);
	float mirror=smoothstep(.12,.846,puddle);
	// At grazing angles a pixel contains both wet aggregate and water.
	float bevel=smoothstep(12.,47.,dist)*derelict*smoothstep(.333,.861,damp);
	mirror=mix(mirror,.719,bevel*.816);
	// The binder protrudes from the standing water as fragments, with
	// slightly different levels on either side of a frost crack.
	float split_lip=0.;
	float shelf=0.;
	float fatigue=0.;
	float rip=0.;
	if(dirt<.5 && village-avenue<.98 && dist<58. && (damp>.13 || derelict+port+main_st+salt+avenue>.0)){
		// 160 pixels per metre. The lateral wander here is shared by the
		// wet and dry surface to keep the exposed chips inside each joint.
		vec2 chart=vec2(UV.x+.502*sin(.0627*s)+.21*(broad.b-.5),s);
		chart+=vec2(middle.g-.5,middle.r-.5)*.136;
		chart+=salt*vec2(apron.z*1.234+.12*(broad.b-.5),apron.w*11.52);
		vec4 fault=texture(settling,(chart+vec2(6.4,1.36))*vec2(.078125,.0390625),-.561);
		float cold=smoothstep(.181,.635,fault.a);
		float alligator=smoothstep(.174,.587,fault.r)*smoothstep(.437,.79,fault.g);
		float old=clamp(.992*derelict+.703*port+.261*main_st+.293*damp+.329*salt,.0,1.)*(1.-village)+.463*avenue;
		old*=1.-smoothstep(13.,42.,dist);
		float load=infill.z*(1.-infill.x);
		alligator=max(alligator,load*smoothstep(.126,.489,fault.r));
		old=mix(old,.978,load)*(1.-.794*infill.x);
		// Short slippage cracks spread from the cold joint toward the
		// wheel path. Where they intersect, portions of the upper skin
		// come away with a thin strip of the earlier seal layer.
		float lengthwise=smoothstep(.271,.681,.613*middle.b+.17*hi.a+.217*dragged);
		float crown=smoothstep(.13,.43,x)*(1.-smoothstep(2.824,3.319,x));
		float faults=salt*crown*(1.-smoothstep(11.,41.,dist))*apron.y;
		float torn=smoothstep(.346,.832,.778*fault.g+.136*track+.152*lengthwise+.144*hi.g);
		float web=smoothstep(.277,.752,fault.r+.076*(fine.g-.5))*torn;
		float shear=smoothstep(.284,.708,fault.a+.116*(middle.b-.5));
		float loose=clamp(.281+.692*lengthwise+.216*hi.g,.0,1.);
		float shear_mask=max(web*(.587+.289*lengthwise),shear*loose);
		float damage=sat1(faults*shear_mask);
		float dry_joint=smoothstep(.356,.692,fault.a+.051*(fine.r-.5));
		float brittle=smoothstep(.413,.71,fault.r)*smoothstep(.394,.715,torn);
		float pin=clamp(max(dry_joint,brittle)*faults,.0,1.);
		col*=1.-.317*pin;
		float flaws=old*smoothstep(.242,.644,.43*hi.b+.37*middle.g+.2*fine.g);
		split_lip=old*max(cold*(.371+.491*flaws),alligator*(.328+.601*flaws));
		shelf=(fault.b-.372)*fault.g*old*.417;
		fatigue=old*damp*fault.g;
		split_lip=max(split_lip,load*alligator*.817);
		split_lip=max(split_lip,damage*.716);
		shelf+=(fault.b-.421)*faults*torn*.203;
		col*=1.-(.618+.133*port)*split_lip;
		col*=1.+shelf*.457;
		delta+=vec2(hi.g-.5,hi.r-.5)*(.213*split_lip+.116*shelf);
		mirror=sat1(mirror+shelf*.521-split_lip*.916*(1.-sat1(flow.x*derelict*damp)*.558));
	}
	if(max(damp,salt)>.21 && dirt<.5 && dist<49.){
		vec2 sub=vec2(UV.y*.093,UV.x*.148)+.041*(middle.rg-.5);
		vec4 fault=texture(repairs,sub,-.46);
		float cut=smoothstep(.036,.265,fault.r)*(.24+.78*smoothstep(.384,.661,middle.b));
		float faulting=sat1(.612*cut+.624*cracks);
		float fill=smoothstep(.31,.759,.42*hi.a+.25*fine.b+.33*middle.g);
		rip=max(damp,.761*salt)*(1.-smoothstep(26.,49.,dist))*(.814*derelict+.234*(1.-village)+.272*salt);
		rip*=sat1(.787*faulting+.29*patch-.148*fill);
		rip=sat1(max(rip,split_lip)*.906);
		rip*=1.-.427*sat1(flow.x*derelict*damp);
		mirror*=1.-.924*rip;
		col*=1.-.836*rip;
		delta+=vec2(fine.a-.5,hi.a-.5)*rip*.332;
	}
	vec3 paving=court_floor(p,col);
	contact=mix(contact,1.,paving.z);
	nr.b=mix(nr.b,.625,paving.z);
	float sky=texture(shelter,p/4000.+.5).r;
	float indirect=mix(1.,sky,(1.-data.b)*(.706+.141*dirt*verge));
	float verge_ao=mix(1.,.813+.162*middle.b,verge);
	if(salt>.001 && outer<2.761)verge_ao*=mix(1.,leaf_litter(p),.868*salt);
	if(outer<1.375 && dist<112.)verge_ao*=1.-.685*stem_shade(p,dist);
	float parked_ao=0.;
	if(x>1.11 && ((loop>.5 && s>14550. && s<15510.) || (orchard>.5 && s>870. && s<2220.) || hamlet>.5)){
		parked_ao=street_contact(p,dist);
	}
	indirect*=1.-.682*parked_ao;
	col*=mix(.348,1.,indirect)*verge_ao*(1.-.642*parked_ao);
	float film=smoothstep(.236,.92,damp)*mix(1.,.181,dirt)*(.526+.365*runoff+.107*track);
	film*=1.-.814*rip;
	float kerb=smoothstep(.487,1.197,x/half_w);
	float old_road=derelict*damp;
	float deluge=smoothstep(.182,.866,damp)*derelict;
	float bead=smoothstep(.121,.642,fine.a*.27+hi.b*.43+fine.g*.3);
	col*=mix(vec3(1.),vec3(.641,.553,.403),old_road*(.424+.576*kerb));
	// Standing water reflects the sky, but a broken film on the stone
	// aggregate is darker, especially right under the façades.
	float exposed=old_road*(1.-mirror);
	film*=1.-exposed*(.256+.201*kerb+.199*fatigue);
	col*=1.-.091*exposed;
	// Light absorbed on the path through water and back out of the tar.
	// Keep the bleed of ochre fines beside a kerb, even below the film.
	col*=mix(vec3(1.),vec3(.991,.865,.658),deluge*(.74+.26*mirror));
	ALBEDO=col*(1.-.394*damp-.139*runoff-.123*mirror)*(1.-.623*data.b);
	float grit=max(.405,.491+nr.b*.42)-salt*(.071+rut*.11)-damp*(.22+runoff*.111);
	ROUGHNESS=mix(mix(grit,.157+.083*fine.b,film),.042+.045*middle.b,mirror);
	float dry_street=(port+main_st*.581)*(1.-smoothstep(.056,.548,damp));
	ROUGHNESS=clamp(ROUGHNESS-(.072+track*.129)*dry_street,.039,.984);
	SPECULAR=mix(.238-.071*salt+.191*dry_street,.487+.066*mirror,sat1(damp+mirror));
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		SPECULAR*=mix(.527,.917,damp);
		ALBEDO*=1.-.181*dry_street*(1.-damp)*sky_level;
	#endif
	SPECULAR*=1.-rip*.852;
	SPECULAR*=1.-sat1(.821*split_lip+.264*infill.y)*(1.-damp*.764);
	SPECULAR*=1.-exposed*.213;
	ROUGHNESS=mix(ROUGHNESS,.139+.172*bead,exposed*(1.-fatigue)*.682);
	SPECULAR+=.037*deluge*mirror;
	ROUGHNESS=mix(ROUGHNESS,.733,min(1.,rip*.923));
	AO=mix(.61,1.,contact)*mix(1.,nr.a,.14)*indirect*(1.-.71*split_lip);
	SPECULAR*=1.-parked_ao*.741;
	CLEARCOAT=sat1(film*.135+mirror*.093)*(1.-parked_ao*.823);
	CLEARCOAT*=1.-.693*exposed;
	CLEARCOAT_ROUGHNESS=.25-.18*mirror;
	vec2 n=(nr.rg*2.-1.)*(.453+.228*village+.16*dirt)+delta;
	// Wind-polished aggregate along wheel paths catches a long,
	// soft reflection of the sky when the surface is dry.
	float worn=salt*(1.-smoothstep(.07,.55,damp));
	ROUGHNESS=max(.04,ROUGHNESS-patina.w*track*worn);
	SPECULAR+=patina.w*.67*worn*track*(1.-rip);
	n*=mix(1.,.488+.377*apron.x,worn);
	if(paving.z>.0){
		vec3 slopes=mat3(VIEW_MATRIX)*vec3(paving.x,0.,paving.y);
		n=mix(n,vec2(dot(slopes,TANGENT),-dot(slopes,BINORMAL)),paving.z);
	}
	n*=(1.-.957*mirror)*(1.-film*.671);
	float pebbled=deluge*(1.-smoothstep(19.,48.,dist));
	n*=1.-.489*pebbled;
	n*=1.-sat1(.651*deluge);
	n+=(hi.rg-.5)*pebbled*(.026+.087*(1.-mirror))*(1.-(.554-.094*flow.z));
	vec2 rain_norm=vec2(0.);
	if(precipitation>.01 && dist<35. && mirror+film>.031){
		vec3 wave=rain_impacts(p/.423,dist,precipitation)*min(1.,.823*mirror+.295*film)*(1.+.416*deluge);
		wave.b*=1.+.452*deluge;
		// A fresh impact has a short, bright crest. As it spreads, keep
		// perturbing the reflection instead of drawing a full white ring.
		float crest=smoothstep(.04,.588,wave.b);
		wave.b*=.947*mix(1.,crest,.684);
		wave.rg*=.879;
		// Subpixel glints track the luminous overcast. The headlights and
		// street lamps continue to light the ring normals after dark.
		EMISSION=vec3(.081,.091,.102)*wave.b*deluge*sky_level;
		wave.rg*=.799+.056*deluge;
		rain_norm=wave.rg*.627;
		ROUGHNESS+=.118*wave.b;
		ALBEDO+=wave.b*(vec3(.336)+col*.382);
	}
	NORMAL=normalize(NORMAL+TANGENT*n.x-BINORMAL*n.y+mat3(VIEW_MATRIX)*vec3(rain_norm.x,.0,rain_norm.y));
	n+=rain_norm*(2.9+.43*deluge);
	if(mirror_strength>.01 && dist<107.){
		// The matte top of a chip sees the same wall as the pool below it.
		// Its reflection has a wider, broken footprint, not an open sky.
		float sheen=max(mirror,deluge*(.941+.059*film));
		vec4 pool=pool_light(world,middle.rg,n,dist,sheen);
		float seen=dot(pool.rgb,vec3(.255,.631,.114));
		float shade=sat1(exposed*(.089+.462*kerb)+.637*rip);
		pool.rgb*=1.-.194*exposed;
		pool.rgb*=mix(vec3(1.),vec3(1.764,1.573,1.368),deluge);
		if(deluge>.002){
			float pearl=smoothstep(.22,.591,bead);
			float slick=deluge*(1.-smoothstep(27.,71.,dist))*(1.-.83*rip);
			float smooth_patch=.24+.76*mirror;
			// A reflective film retains a low, broad lobe of skylight from
			// the facets standing above the surface.
			pool.a*=1.-slick*(.018+.056*pearl);
			pool.rgb*=1.+.56*slick*smooth_patch;
			ALBEDO*=1.+.218*slick*(1.-.51*smooth_patch);
			SPECULAR+=slick*(.023+.327*(1.-pool.a));
			// A facade cuts off a large part of the sky directly above a
			// puddle and its ripple. Only raise opacity for actual occluders.
			float reflected=smoothstep(.138,.564,pool.a);
			float scattered=smoothstep(.046,.145,seen);
			float calm=deluge*flow.y;
			float wall_screen=(1.-scattered)*reflected;
			float edge_light=calm*wall_screen;
			float brighter=deluge*flow.w*scattered*reflected*mix(.17,1.,min(sky_level,1.));
			pool.rgb*=1.+brighter*.598-.371*edge_light;
			pool.rgb*=mix(vec3(1.),vec3(1.134,1.023,.829),sat1(edge_light));
			pool.a=mix(pool.a,.996,sat1(edge_light*1.217));
			pool.a*=1.-brighter*(.056+.097*smoothstep(8.,39.,dist));
			ALBEDO*=1.-edge_light*.397;
			SPECULAR+=brighter*.12;
			SPECULAR*=1.-.196*edge_light;
			ROUGHNESS=mix(ROUGHNESS,.064+.057*bead+.054*(1.-mirror),deluge*.517);
			float broken=deluge*(1.-smoothstep(8.,31.,dist));
			float grain=(fine.a*.526+hi.b*.284+fine.g*.19-.494);
			vec4 tooth=texture(fibres,p*.192,-1.12);
			float chip=clamp((nr.r+nr.g-1.)*.37+grain*.95+(tooth.a-.5)*1.898,-.553,.64);
			float teeth=flow.z*(.488+.512*(1.-mirror))*broken;
			SPECULAR=clamp(SPECULAR*(1.+.674*teeth*chip),.0,.994);
			ROUGHNESS=max(.053,ROUGHNESS+.165*teeth*chip);
			pool.rgb*=vec3(max(.08,1.+teeth*chip*.867));
			ALBEDO*=1.+teeth*.581*chip;
			AO*=1.-.363*edge_light;
			pool.rgb*=1.-.282*sat1(edge_light)*kerb;
		}
		shade=max(shade,exposed*.282);
		pool.rgb*=1.-.722*parked_ao;
		pool.a=max(pool.a,shade*.824);
		if(forest>.5){
			pool.a=max(pool.a,.341*damp*smoothstep(14.,42.,dist));
			pool=mix(pool,vec4(.023,.026,.021,damp*.626),smoothstep(66.,106.,dist));
		}
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			// This radiance is supplied by the LDR colour attachment.
			float reflected_grey=dot(pool.rgb,vec3(.291,.567,.142));
			pool.rgb=mix(pool.rgb,vec3(reflected_grey),.54)*vec3(.535,.584,.652);
			float slickness=max(mirror,deluge);
			// Here the planar map already contains the metered sky. Remove
			// the extra gain applied for the dimmer offscreen reflection
			// in the rain channel. Hold glancing highlights on rough tar.
			float overhead=smoothstep(.376,.816,seen);
			float opening=deluge*overhead;
			float gain=(1.-.076*slickness)*(1.-.391*deluge);
			gain/=1.+.451*opening;
			pool.rgb*=gain;
			pool.a*=1.-.062*opening;
			float horizon=(1.-smoothstep(36.,106.,dist))*slickness*mirror_strength;
			pool.a=max(pool.a,.307*horizon);
			SPECULAR*=1.-.357*slickness;
			CLEARCOAT*=.681;
		#endif
		RADIANCE=pool;
	}else if(forest>.5){
		// At a distance the view of the sky narrows to a thin canopy gap.
		RADIANCE=vec4(.023,.026,.021,damp*.626);
	}
}
