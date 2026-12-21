// Temperature falls with altitude. On the high shelf accumulated snow
// continues from the verge over the banks, rocks, tufts and tree line.
float frost_zone(vec3 p){
	return smoothstep(173.,238.,p.y)*smoothstep(220.,718.,-p.z)*(1.-smoothstep(90.,324.,p.x));
}
