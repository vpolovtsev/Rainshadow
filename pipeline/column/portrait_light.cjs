// [FICTIONAL] The driver studio needs a real shadow from the moving
// wiper, roof and helmet. Reuse the drawn triangles to build a short
// perspective depth map, centring the source on the cab.
'use strict'
module.exports=function studio(){
 globalThis.shadowCode=`
  uniform sampler2D shadeMask;
  uniform vec2 beamLens;
  uniform mat4 shadeView;
  uniform bool shadeReady;
  uniform vec3 daylight;
  float shade(vec3 local){
   if(!shadeReady)return 1.;
   vec3 p=(shadeView*INV_VIEW_MATRIX*vec4(local,1.)).xyz;
   vec2 uv=.5-.5*p.xy*beamLens/p.z;
   if(any(greaterThan(abs(uv-.5),vec2(.495))))return 1.;
   float depth=.5+.5*(1.003+.0501/p.z);
   vec2 slope=vec2(dFdx(depth),dFdy(depth));
   float bias=clamp(.0000021+length(slope)*.741,.0000024,.0000127);
   float cover=.0;
   for(int i=0;i<13;i++){
    float t=float(i)*2.3999632;
    vec2 st=uv+vec2(cos(t),sin(t))*sqrt(.5+float(i))*.000417;
    float delta=depth-textureLod(shadeMask,st,.0).r;
    cover+=smoothstep(-bias*.96,bias*.62,bias*.82-delta);
   }
   return cover/13.;
  }
 `
 const size=1536
 const fbo=gl.createFramebuffer()
 gl.bindFramebuffer(gl.FRAMEBUFFER,fbo)
 gl.activeTexture(gl.TEXTURE13)
 const target=gl.TEXTURE_2D
 const depth=gl.createTexture()
 gl.bindTexture(target,depth)
 gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
 gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
 gl.texParameteri(target,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
 gl.texParameteri(target,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
 gl.texImage2D(target,0,gl.DEPTH_COMPONENT24,size,size,0,gl.DEPTH_COMPONENT,gl.UNSIGNED_INT,null)
 gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,target,depth,0)
 gl.drawBuffers([gl.NONE])
 gl.readBuffer(gl.NONE)
 if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Depth attachment')
 gl.bindTexture(target,null)
 gl.bindFramebuffer(gl.FRAMEBUFFER,null)
 function publish(camera,day,ready){
  for(const at of [cab,actorLight,trimLight]){
   at.use()
   const lens=frame(...camera,at)
   gl.uniform3fv(at('daylight'),day)
   gl.uniform2f(at('beamLens'),lens.f,lens.f*w/h)
   gl.uniform1i(at('shadeMask'),13)
   gl.uniform1i(at('shadeReady'),+ready)
   gl.uniformMatrix4fv(at('shadeView'),false,lens.view)
  }
 }
 globalThis.shadowPass=(spec,draw)=>{
  const yaw=spec.pose.travel[2]-.11
  const u=-.674,c=Math.cos(yaw),s=Math.sin(yaw)
  const light=normalize([u*c+.849*s,.516,u*s-.849*c])
  const camera=[spec.pose.eye,light.map(x=>x*6.4),3.23]
  publish(camera,light,false)
  gl.activeTexture(gl.TEXTURE13)
  gl.bindTexture(target,null)
  gl.bindFramebuffer(gl.FRAMEBUFFER,fbo)
  gl.viewport(0,0,size,size)
  gl.clear(gl.DEPTH_BUFFER_BIT)
  gl.enable(gl.DEPTH_TEST)
  gl.depthFunc(gl.LEQUAL)
  draw({...spec,camera})
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  gl.viewport(0,0,w,h)
  gl.activeTexture(gl.TEXTURE13)
  gl.bindTexture(target,depth)
  publish(camera,light,true)
  check()
 }
}
