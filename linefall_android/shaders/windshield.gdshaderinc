// The glass is parameterized by distance from the lower centre on the
// tangent plane. Distances are in metres in this file and both materials.
uniform vec3 foot=vec3(0.,1.,-1.);
uniform vec3 axis=vec3(.0,.5,.866);
uniform vec2 span=vec2(.81,.698);
uniform float phase=0.;
float blade_radius(float side){
	return min(span.x*(.917-.059*side),span.y*(.908-.056*side));
}
vec2 pivot(float side){
	return vec2((-.032+.823*side)*span.x,(.019+.026*side)*span.y);
}
float park_angle(float side){return .069+.026*side;}
float swing(float side){return 1.413-.082*side;}
