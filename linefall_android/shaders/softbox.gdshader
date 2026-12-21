shader_type sky;
uniform sampler2D light_bay : repeat_enable, filter_linear_mipmap;
void sky(){
	vec3 d=EYEDIR;
	vec2 sky_uv=vec2(atan(d.z,-d.x)*.15915494+.417,acos(clamp(d.y,-1.,1.))*.31830989);
	vec3 color=textureLod(light_bay,sky_uv,1.).rgb*.717;
	vec2 uv=d.xz/max(.001,d.y);
	float panel=(1.-smoothstep(.086,.119,abs(abs(uv.x)-.653)))*(1.-smoothstep(.195,.238,abs(uv.y)));
	color+=vec3(.832,.942,1.)*panel*4.21*smoothstep(.08,.277,d.y);
	float x=max(max(abs(d.x),abs(d.z)),.01);
	float column=min(abs(d.z),abs(d.x))/x;
	float light=1.-smoothstep(.011,.026,abs(fract((column+.061)*3.154)-.5));
	color+=vec3(.98,.974,.931)*light*smoothstep(.088,.103,d.y)*(1.-smoothstep(.488,.526,d.y))*2.28;
	COLOR=color;
}
