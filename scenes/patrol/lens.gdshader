shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_linear;
void fragment(){
 vec2 p=SCREEN_UV-.5;
 vec3 c=texture(frame,SCREEN_UV).rgb;
 float grain=fract(52.982*fract(dot(FRAGCOORD.xy+floor(TIME*18.),vec2(.06711,.005837))));
 c=mix(c,vec3(dot(c,vec3(.3,.59,.11))),.13);
 c*=1.05-.85*dot(p,p);
 COLOR=vec4(c+(grain-.5)*.032,1.);
}
