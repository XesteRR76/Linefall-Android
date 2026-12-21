shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/gait.gdshaderinc"

varying vec2 local;
varying vec2 left_foot;
varying vec2 right_foot;
varying float strength;

void vertex(){
    local=VERTEX.xz;
    float phase=INSTANCE_CUSTOM.x;
    float activity=INSTANCE_CUSTOM.y;
    right_foot=foot_target(phase,activity);
    left_foot=foot_target(fract(phase+.5),activity);
    strength=1.-smoothstep(27.,48.,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
    VERTEX.y+=.012;
}
float imprint(vec2 p,float side,vec2 goal){
    vec2 shift=vec2(p.x-.092*side,p.y-goal.x+.063);
    float airborne=clamp(goal.y*8.622,0.,1.);
    vec2 edge=shift/vec2(.079+.105*airborne,.166+.073*airborne);
    float mark=exp2(-dot(edge,edge)*1.59);
    return mark*(.714-.583*airborne);
}
void fragment(){
    vec2 center=local*vec2(4.066,2.699);
    float body=.237*exp2(-dot(center,center));
    float l=imprint(local,-1.,left_foot);
    float r=imprint(local,1.,right_foot);
    ALBEDO=vec3(.008,.006,.003);
    ALPHA=strength*(1.-(1.-body)*(1.-l)*(1.-r));
}
