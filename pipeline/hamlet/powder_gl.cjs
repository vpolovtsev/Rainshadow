// [FICTIONAL] Reuse the billow shader and the same sampled cloud packets
// as the player. Supply a separate depth field for soft intersections.
'use strict'
module.exports=function clouds(source){
 const body=source.replace(/^(shader_type|render_mode)[^\n]+/gm,'')
  .replace(/^(global )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
 const head=body.slice(0,body.indexOf('void vertex('))
 const vert=head.replaceAll('varying flat','flat out')+`
  uniform mat4 VIEW_MATRIX,MODEL_MATRIX;
  uniform vec2 lens;
  uniform vec4 INSTANCE_CUSTOM;
  layout(location=0) in vec2 corner;
  out vec2 panel;
  vec3 VERTEX;
 `+body.slice(body.indexOf('void vertex('),body.indexOf('void fragment('))+`
  void main(){
   VERTEX=vec3(corner,.0);
   panel=vec2(.5)+corner*vec2(1.,-1.);
   vertex();
   gl_Position=vec4(VERTEX.xy*lens,-1.003*VERTEX.z-.0501,-VERTEX.z);
  }
 `
 const frag=head.replaceAll('varying flat','flat in')+`
  uniform mat4 VIEW_MATRIX;
  uniform vec2 screen;
  in vec2 panel;
  out vec4 pixel;
  vec2 UV,SCREEN_UV;
  vec3 VERTEX,NORMAL,ALBEDO,EMISSION;
  float ALPHA;
 `+body.slice(body.indexOf('void fragment('))
  .replace(/vec4 opaque[^]+?float dz=.*;/,'float dz=VERTEX.z-.0501/(2.*depth-2.003);')+`
  void main(){
   UV=panel;
   SCREEN_UV=gl_FragCoord.xy/screen;
   VERTEX=vec3(.0,.0,.0501/(2.*gl_FragCoord.z-2.003));
   fragment();
   vec3 c=ALBEDO*vec3(.738,.758,.799)+EMISSION;
   vec3 film=c*(1.55+.35*c)/(1.+c*1.9);
   pixel=vec4(pow(max(vec3(.0),film-.0035),vec3(.45455)),ALPHA);
  }
 `
 const at=compile(vert,frag)
 const target=gl.TEXTURE_2D
 gl.activeTexture(gl.TEXTURE14)
 const layer=gl.createFramebuffer()
 gl.bindFramebuffer(gl.FRAMEBUFFER,layer)
 function make(format,type,channels,attachment){
  const tex=gl.createTexture()
  gl.bindTexture(target,tex)
  gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(target,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  gl.texImage2D(target,0,format,w,h,0,channels,type,null)
  gl.framebufferTexture2D(gl.FRAMEBUFFER,attachment,target,tex,0)
  return tex
 }
 const base=make(gl.RGBA8,gl.UNSIGNED_BYTE,gl.RGBA,gl.COLOR_ATTACHMENT0)
 const depth=make(gl.DEPTH_COMPONENT24,gl.UNSIGNED_INT,gl.DEPTH_COMPONENT,gl.DEPTH_ATTACHMENT)
 if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Scene depth')
 gl.bindTexture(target,null)
 gl.bindFramebuffer(gl.FRAMEBUFFER,null)
 gl.uniform1i(at('scene_depth'),14)
 gl.uniform2f(at('screen'),w,h)
 const quad=gl.createVertexArray()
 gl.bindVertexArray(quad)
 gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer())
 gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-.5,.5,-.5,-.5,.5,.5,.5,-.5]),gl.STATIC_DRAW)
 gl.enableVertexAttribArray(0)
 gl.vertexAttribPointer(0,2,gl.FLOAT,false,8,0)
 bind(at,'rolls',15,'clouds',192,192,{mip:true})
 delete assets.clouds
 globalThis.opaqueTarget=layer
 globalThis.dust=(frame,live,rain)=>{
  gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER,null)
  gl.blitFramebuffer(0,0,w,h,0,0,w,h,gl.COLOR_BUFFER_BIT,gl.NEAREST)
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  if(!live.length)return
  gl.disable(gl.DEPTH_TEST);gl.disable(gl.CULL_FACE)
  gl.enable(gl.BLEND)
  gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA)
  gl.activeTexture(gl.TEXTURE14)
  gl.bindTexture(target,depth)
  at.use()
  gl.uniform1f(at('wetness'),rain)
  gl.uniform2fv(at('lens'),frame.lens)
  gl.uniformMatrix4fv(at('VIEW_MATRIX'),false,frame.view)
  gl.bindVertexArray(quad)
  const along=v=>v[0]*frame.view[2]+v[1]*frame.view[6]+v[2]*frame.view[10]
  for(const air of live.slice().sort((a,b)=>along(a)-along(b))){
   const [x,y,z,s,t]=air
   gl.uniformMatrix4fv(at('MODEL_MATRIX'),false,[s,0,0,0,0,t,0,0,0,0,1,0,x,y,z,1])
   gl.uniform4fv(at('INSTANCE_CUSTOM'),air.slice(5))
   gl.drawArrays(gl.TRIANGLE_STRIP,0,4)
  }
  gl.bindTexture(target,null)
  gl.disable(gl.BLEND);gl.enable(gl.DEPTH_TEST)
 }
}
