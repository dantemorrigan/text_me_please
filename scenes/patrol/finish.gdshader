shader_type spatial;
uniform vec3 paint : source_color;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;
uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap;
uniform int surface;
varying vec3 world;
varying vec3 axis;
varying vec3 local;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 axis=abs(mat3(MODEL_MATRIX)*NORMAL);
 local=VERTEX;
}
vec3 patch(vec2 uv,vec2 origin){
 vec2 tile=1.-abs(mod(uv,2.)-1.);
 return texture(atlas,.5*origin+.004+tile*.492).rgb;
}
void fragment(){
 vec2 uv=axis.y>max(axis.x,axis.z)?world.xz:vec2(axis.x>axis.z?world.z:world.x,-world.y);
 float coarse=texture(dirt,uv*.29).r;
 float grit=texture(dirt,uv*2.7).r;
 vec3 c=paint;
 ROUGHNESS=.72;
 if(surface==1){
   c=patch(uv*.5,vec2(1.,1.))*.94;
   if(mod(floor(uv.x*2.),3.)==0. && mod(floor(uv.y*2.),3.)==0.) c*=.53;
   float gap=world.z<0.?min(-world.z,world.z+2.8):min(min(world.z,6.-world.z),4.-abs(world.x));
   c*=.37+.63*smoothstep(.04,.44,gap);
   ROUGHNESS=.28+.29*grit;
 }else if(surface==2){
   if(paint.r>.38){
     c=patch(uv/2.54,vec2(0.)) * vec3(.79,.87,.96);
   }else if(paint.g>paint.r){
     c=patch(uv/1.82,vec2(1.,0.))*vec3(.69,1.,1.18)*(.52+paint.g*3.1);
   }else{
     c*=.38+patch(uv/1.9,vec2(0.))*1.28;
   }
   c*=.32+.68*smoothstep(.0,.48,world.y);
   c*=1.-.47*smoothstep(2.42,3.,world.y);
   c*=1.-.28*exp(-abs(world.y-1.22)*18.);
 }else if(surface==3){
   c=patch(uv*vec2(.51,1.3),vec2(0.,1.))*vec3(1.,1.07,1.12);
   ROUGHNESS=.42;
 }else if(surface==4){
   c*=.49+.54*coarse+.22*grit;
   c*=.83+.28*texture(dirt,uv*vec2(.23,1.)).r;
   ROUGHNESS=.89;
 }else{
   vec2 st=(local.xy+local.zz*vec2(.62,.95))*1.04;
   vec3 grunge=patch(st,vec2(0.));
   c*=.45+grunge.g*1.14+texture(dirt,st*4.).r*.27;
   ROUGHNESS=.54+grunge.g*.3;
 }
 ALBEDO=c*(.81+.24*coarse+.13*grit);
}
