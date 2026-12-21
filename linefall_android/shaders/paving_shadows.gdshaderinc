// Ground shadow of stationary furniture and permanently parked cars.
// The first 48 rows contain the physical page addresses. Consecutive
// world tiles may end up far apart in the atlas. Four texels of shared
// border on each side permit linear reconstruction to level two.
uniform sampler2D cobble_shade : filter_linear_mipmap,repeat_disable,hint_default_black;
float street_contact(vec2 p,float dist){
    if(dist>226.)return .0;
    bool coast=p.x>510.;
    vec2 grid=(p-(coast?vec2(1216.,-1600.):vec2(-256.,-384.)))*.25;
    if(any(lessThan(grid,vec2(.0))) || any(greaterThanEqual(grid,vec2(128.,384.))))return .0;
    ivec2 tile=ivec2(floor(grid));
    int offset=tile.y*512+tile.x*2+(coast?256:0);
    ivec2 address=ivec2(offset%4096,offset/4096);
    float col=round(texelFetch(cobble_shade,address,0).r*255.);
    if(col<.5)return .0;
    float row=round(texelFetch(cobble_shade,address+ivec2(1,0),0).r*255.);
    vec2 uv=vec2(col-1.,row)*96.+vec2(4.,68.)+fract(grid)*88.;
    float level=clamp(log2(max(dist*.0276,1.)),.0,2.);
    float shade=textureLod(cobble_shade,uv/vec2(textureSize(cobble_shade,0)),level).r;
    return shade*(1.-smoothstep(169.,226.,dist));
}
