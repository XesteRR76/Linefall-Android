// Local-space vehicle finish. Shared by the intact batch and every
// independently deformable painted surface. Dimensions are in metres.
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 paint : source_color=vec4(1.);
uniform vec3 finish=vec3(.26,.43,.48);
uniform float heritage=0.;
// Age of the runoff, lee-side falloff, buff dust on top, pearlescent lift.
const vec4 weathering=vec4(.583,.518,1.046,.137);
uniform float wet=0.;

void enamel(vec3 p,vec3 n,float force,out vec3 albedo,out float roughness,out float metal,out float coat,out float ao,out vec2 ripple){
	// Weighted projections keep rain streaks vertical on the doors and tail,
	// while fine scuffs run lengthwise on horizontal panels.
	vec2 side=vec2(p.z*.406+.734*p.x,-p.y*.89);
	vec2 back=vec2(p.x*.5+.5,1.-p.y);
	float vertical=smoothstep(.22,.74,abs(n.y));
	float rear=smoothstep(1.975,2.184,p.z);
	float lower=1.-smoothstep(.243,.831,p.y);
	float arch=1.-smoothstep(.285,.884,abs(abs(p.z)-1.33));
	vec4 grit=texture(patina,side);
	vec4 roof=texture(patina,p.xz*vec2(.418,.752));
	grit=mix(grit,roof,vertical);
	vec4 close=texture(patina,p.xy*vec2(1.833,2.67)+p.z*vec2(.672,.92));
	// Same UVs on the intact car and on each detachable panel. The
	// top half is the tail, the lower quarters are the two handed sides.
	vec4 marks=texture(stains,vec2(back.x,clamp(back.y,.005,.994)*.5));
	vec4 flank=vec4(0.);
	float outboard=heritage*smoothstep(.624,.844,abs(p.x))*(1.-smoothstep(.42,.92,abs(n.y)))*(1.-rear);
	if(heritage>.5){
		vec2 chart=vec2(p.z/4.608+.5,(p.x>.0?.75:.5)+.25*clamp((1.176-p.y)/1.152,.008,.988));
		flank=texture(stains,chart)*outboard;
	}
	float splash=grit.b*(1.-.41*vertical);
	float sediment=clamp(.17+lower*.478+.13*arch+.49*(grit.r-.5)+.28*(grit.a-.5)+.145*splash,0.,1.);
	sediment=mix(sediment,marks.r,rear);
	float rainmark=mix(grit.g*.453*lower,marks.g,rear);
	float oxide=mix(smoothstep(.628,.884,grit.g*.41+grit.r*.49+splash*.29)*lower,marks.b,rear);
	float flakes=mix(grit.a,marks.a,rear);
	float aging=mix(.37,1.,heritage);
	float tail_skin=heritage*rear*(1.-smoothstep(.691,.822,p.y));
	float corrosion=clamp((rainmark*.304+oxide*.417)*aging,0.,1.);
	float soil=clamp((sediment*.623+rainmark*.132)*aging,0.,1.);
	soil*=1.-.238*tail_skin;
	soil=clamp(soil+.397*flank.r+.163*flank.g+.287*flank.a,0.,.933);
	corrosion=clamp(corrosion*(1.+.153*tail_skin)+.096*tail_skin*rainmark+.537*flank.g+.689*flank.b,0.,.741);
	float trunk=smoothstep(.868,1.1,p.z)*smoothstep(.831,.945,p.y)*vertical;
	float cowl=smoothstep(.604,.963,p.y)*vertical;
	// Thin ochre bloom beyond the dark pinholes. Salt wicks along a
	// reverse fold in the pressed panel at the height of the licence lamps.
	float ochre=tail_skin*(1.-smoothstep(.87,.968,abs(p.x)));
	float bath=1.-smoothstep(.369,.658,p.y);
	float line=.461+.024*(marks.r-.5)+.011*(grit.a-.5);
	float ridge_oxide=1.-smoothstep(.003,.051,abs(p.y-line));
	float joint=abs(abs(p.x)-.802-.021*(close.g-.5));
	float chip=(1.-smoothstep(.013,.083,joint))*smoothstep(.489,.719,grit.r*.263+grit.a*.31+flakes*.427);
	float grain=smoothstep(.281,.673,grit.r*.437+flakes*.376+close.g*.187);
	soil*=1.-.171*ochre;
	corrosion*=mix(1.,weathering.x,ochre);
	corrosion+=ochre*(.111*grain*(1.-rainmark)+.198*ridge_oxide*grain+.129*bath*sediment+.418*chip*bath);
	float laps=abs(abs(p.x)-.531);
	float runoff=smoothstep(.46,.79,roof.r*.571+roof.g*.313+roof.a*.22)*trunk;
	float pigment=1.-.276*heritage;
	pigment*=1.+(.5-roof.r)*cowl*.123;
	soil=clamp(soil*(1.-cowl*.373*heritage)+runoff*.151*heritage,0.,.976);
	corrosion=clamp(corrosion+.061*runoff*heritage,0.,.933);
	vec3 base=paint.rgb*pigment*(.864+.218*grit.r+.11*(flakes-.5));
	vec3 earth=mix(vec3(.113,.097,.083),vec3(.245,.224,.183),flakes)*(.616+grit.r*.566);
	base=mix(base,earth,soil);
	vec3 rust=mix(vec3(.055,.023,.011),vec3(.173,.084,.045),clamp(grit.r*.68+flakes*.423,0.,1.));
	rust=mix(rust,mix(vec3(.086,.033,.014),vec3(.277,.132,.052),clamp(grit.r*.72+.286*flakes,0.,1.)),.66*(tail_skin+outboard));
	vec3 bloom=mix(vec3(.149,.079,.041),vec3(.317,.144,.059),grain);
	rust=mix(rust,bloom,ochre*clamp(.718-.591*oxide,.111,.612));
	base=mix(base,rust,corrosion);
	base*=1.-.34*soil-.235*corrosion;
	base=mix(base,vec3(.072,.048,.036)*(.69+.589*flakes),.764*flank.b*flank.b);
	base=mix(base,vec3(.241,.199,.158),.319*flank.a*(1.-flank.b));
	// Dynamic damage is driven by actual panel strain and remains independent
	// of the cosmetic patina and selected garage finish.
	float skin=heritage*(1.-smoothstep(.56,.73,finish.x));
	float upper=skin*weathering.z*(.532*cowl+.426*trunk);
	// A sun-bleached clearcoat has different texture at the rear edge
	// where water dries against the spoiler. Dust is warm in the light.
	float halo=1.-smoothstep(.027,.197,abs(p.z-1.998+.051*(roof.r-.5)));
	float fines=clamp(.204+.476*halo+.288*runoff+.164*grit.b,.0,1.);
	base*=mix(vec3(1.),vec3(1.088,.973,.876),upper);
	base*=1.+upper*(.282*(roof.g-.5)+.263*(flakes-.5)-.103*fines);
	base=mix(base,vec3(.259,.182,.129)*(.783+.358*roof.g),
	         upper*min(.432,.104+.211*fines+.195*runoff));
	float scratch=texture(patina,vec2(p.z+.51*p.x,p.y*11.3)).r;
	float cut=force*(.158+.219*grit.g+.718*grit.r)+1.254*(scratch-.5)+.661*(close.a-.5);
	float bare=smoothstep(.704,.873,cut)*smoothstep(.186,.581,force);
	float primer=smoothstep(.551,.74,cut)*smoothstep(.131,.58,force);
	vec3 steel=mix(vec3(.139,.175,.186),vec3(.614,.706,.737),grit.r);
	base=mix(mix(base,vec3(.041,.036,.034),primer),steel,bare);
	float dull=clamp(.51*soil+.79*corrosion,0.,1.);
	float old=heritage*(1.-smoothstep(.59,.714,finish.x));
	roughness=clamp(mix(finish.x+.067*old,.713,dull)+.151*(flakes-.5)+.084*(grit.r-.5)-wet*.096,.116,.914);
	float bumper=rear*(1.-smoothstep(.553,.679,p.y))*heritage;
	roughness=clamp(roughness+.129*bumper-.067*cowl*old*(1.-.87*soil)+.068*(roof.g-.5)*trunk,.114,.917);
	metal=mix(min(1.,finish.y+.214*old),.069,dull);
	metal*=1.-bumper*.502;
	coat=clamp(finish.z*(1.-dull)*(1.-primer)+.332*wet+.063*cowl*old,0.,1.)*(1.-.441*bumper);
	roughness=mix(roughness,.71,primer)-.352*bare;
	metal=mix(metal,.772,bare);
	ao=mix(.19,1.,smoothstep(.138,.848,p.y))*(1.-.128*oxide);
	float eave=(1.-smoothstep(.002,.047,abs(p.y-.617)))*rear;
	ao*=1.-eave*.211;
	ao=mix(ao,1.,.276*tail_skin);
	float lip=rear*smoothstep(.486,.584,p.y)*(1.-smoothstep(.617,.68,p.y));
	float rainshadow=1.-smoothstep(.131,.451,laps);
	// Rolled lower panel: the thin ridge below the lamps remains bright
	// while the return below it carries road dust in a cool half shadow.
	float return_panel=rear*(1.-smoothstep(.428,.538,p.y))*heritage;
	float ridge=rear*(1.-smoothstep(.007,.021,abs(p.y-.487)))*heritage;
	base*=mix(vec3(1.),vec3(.812,.813,.764),return_panel);
	base*=1.-ridge*.163;
	base*=1.+.238*bumper;
	roughness=clamp(roughness+.166*return_panel,.095,.972);
	base*=1.-(lip*(.146+.084*grit.b)+(.167*bumper*rainshadow))*heritage;
	base*=mix(vec3(1.),vec3(1.135,1.004,.851),.772*bumper*(1.-corrosion));
	float glaze=smoothstep(.526,.899,p.y)*heritage;
	base*=mix(vec3(1.),vec3(1.022,.991,.942),glaze);
	base*=1.-.197*trunk*heritage;
	// The underside rolls back into the shadow of the flared quarters.
	float pocket=ochre*(1.-smoothstep(.303,.526,p.y))*(1.-.464*wet);
	float dusk=weathering.y*pocket;
	ao*=1.-.591*dusk;
	base*=mix(vec3(1.),vec3(.358,.492,.567),dusk);
	float pearl=weathering.w*ochre*smoothstep(.478,.583,p.y)*(1.-oxide);
	base*=1.+pearl*.576;
	base*=mix(vec3(1.),vec3(.891,.978,1.029),ochre*(1.-.31*rainmark));
	metal=mix(metal,.409,ochre*.286*(1.-corrosion));
	coat*=1.-.36*upper;
	roughness=clamp(roughness+.133*upper,.086,.942);
	roughness=clamp(roughness+.078*trunk*old,.092,.962);
	coat*=1.-.243*trunk*old;
	albedo=base*mix(ao,1.,.185+.182*tail_skin)*(1.-wet*.151);
	ripple=(grit.ra-.5)*(.012+.04*dull+.244*flank.b+.095*flank.a)+(.028+.261*wet)*vec2(close.g-.5,grit.a-.5)*(close.b+.176);
}
