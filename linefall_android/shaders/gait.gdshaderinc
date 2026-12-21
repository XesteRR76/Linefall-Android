// The planted shoe moves backwards at walking speed for half a cycle.
// z is along the pavement, y is clearance above its tangent plane.
vec2 foot_target(float phase,float activity){
    float s=clamp(phase*2.-1.,0.,1.);
    float stride=phase<.5 ? phase*1.216-.304 : .304-.608*smoothstep(.0,1.,s);
    float lift=sin(3.14159265*s)*.116;
    return activity*vec2(stride,lift);
}

float hip_limit(vec2 plane,float side,vec2 foot){
    // Solve the longest permitted hip-to-ankle vector before bending the knee.
    float fall=dot(plane,vec2(.092*side,foot.x));
    return sqrt(max(.01,.8595*.8595-foot.x*foot.x))-.86+fall+foot.y;
}
vec3 upright(vec3 p,vec3 up){
    // Shortest rotation from the path normal to world vertical in the
    // local coordinate system of the slope. The shoes retain the slope.
    vec3 axis=vec3(up.z,.0,-up.x);
    vec3 d=cross(axis,p);
    return p+d+cross(axis,d)/(1.+up.y);
}
