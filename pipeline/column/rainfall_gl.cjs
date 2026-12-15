// [FICTIONAL] Project the rain shader from the world lattice through
// the studio cameras. Keep the true camera position as each vehicle turns.
'use strict'
module.exports=function storm({source,count,gain}){
 const head=begin+`
  int INSTANCE_ID;
  uniform vec3 CAMERA_POSITION_WORLD;
  float ALPHA;
 `
 const drop=compile(head+source.slice(0,source.indexOf('void fragment()'))+`
  uniform vec2 lens;
  out vec2 xy;
  out float falloff;
  void main(){
   INSTANCE_ID=gl_InstanceID;
   xy=vec2(gl_VertexID&1,gl_VertexID>>1);
   VERTEX=vec3(xy-.5,.0);
   vertex();
   float level=CAMERA_POSITION_WORLD.y+(mat3(INV_VIEW_MATRIX)*VERTEX).y;
   falloff=opacity*smoothstep(.0,.21,level);
   gl_Position=vec4(VERTEX.xy*lens,-1.003*VERTEX.z-.0501,-VERTEX.z);
  }
 `,head+source.slice(0,source.indexOf('vec3 random3('))+source.slice(source.indexOf('void fragment()'))+`
  in vec2 xy;
  in float falloff;
  out vec4 result;
  void main(){
   opacity=falloff;UV=xy;fragment();
   result=vec4(ALBEDO*vec3(.76,.77,.81),ALPHA);
  }
 `)
 gl.uniform1f(drop('density_gain'),gain)
 globalThis.rain=({camera,travel,t})=>{
  const [x,z,yaw]=travel,c=Math.cos(yaw),s=Math.sin(yaw)
  const rotate=([a,b,d])=>[a*c+d*s,b,d*c-a*s]
  const point=rotate(camera[0])
  drop.use()
  const rig=frame([x+point[0],point[1],z+point[2]],rotate(camera[1]),camera[2],drop)
  gl.uniform3fv(drop('CAMERA_POSITION_WORLD'),rig.eye)
  gl.uniform1f(drop('field_time'),t)
  gl.enable(gl.BLEND)
  gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
  gl.depthMask(false)
  gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,4,count)
  gl.depthMask(true)
  gl.disable(gl.BLEND)
  check()
 }
}
