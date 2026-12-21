shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;
varying float cooling;
void vertex(){
	cooling=INSTANCE_CUSTOM.x;
}
void fragment(){
	float side=abs(UV.x-.5)*2.;
	float hot=1.-smoothstep(.061,.294,side);
	float flare=exp(-side*side*3.4);
	float core=pow(1.-smoothstep(.009,.995,UV.y),1.27);
	float taper=smoothstep(.0,.134,UV.y)*(1.-smoothstep(.68,1.,UV.y));
	float white=(1.-cooling)*core*hot;
	vec3 spark=mix(COLOR.rgb,vec3(1.,.859,.43),white);
	ALBEDO=spark*(1.78+1.6*hot);
	EMISSION=spark*(2.76+4.19*white);
	ALPHA=COLOR.a*taper*(.048*flare+.714*hot)*(.36+.92*core);
}
