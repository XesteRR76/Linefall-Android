shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#define WEAR_SLOPE
#include "res://shaders/stone_surface.gdshaderinc"
