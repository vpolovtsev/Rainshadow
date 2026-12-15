// [FICTIONAL] Wheel material and tyre deflection from the running game.
// The virtual room supplies only studio lighting and camera matrices.
'use strict'
module.exports=function rolling(source){
 const prefix=begin+'\nconst vec4 INSTANCE_CUSTOM=vec4(.0,.0,.51,.0);\n'
 const vert=prefix+source.slice(0,source.indexOf('void fragment()'))+`
  layout(location=0) in vec3 position;
  layout(location=1) in vec3 axis;
  layout(location=2) in vec2 chart;
  layout(location=3) in vec4 pigment;
  out vec3 vNormal,vPoint,vTexel;
  out vec4 vColour;
  out vec3 vTread;
  uniform vec2 lens;
  void main(){
   VERTEX=position;NORMAL=axis;COLOR=pigment;UV=chart;
   vertex();
   vPoint=(VIEW_MATRIX*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
   vNormal=transpose(inverse(mat3(VIEW_MATRIX*MODEL_MATRIX)))*NORMAL;
   vTexel=texel;vColour=COLOR;vTread=vec3(weather,loading,contact);
   gl_Position=vec4(vPoint.xy*lens,-1.003*vPoint.z-.0501,-vPoint.z);
  }
 `
 const frag=prefix+source+tone+`
  in vec3 vNormal,vPoint,vTexel;
  in vec4 vColour;
  in vec3 vTread;
  out vec4 result;
  void main(){
   VERTEX=vPoint;NORMAL=normalize(vNormal);VIEW=normalize(-vPoint);
   FRONT_FACING=gl_FrontFacing;
   COLOR=vColour;texel=vTexel;weather=vTread.x;loading=vTread.y;contact=vTread.z;
   fragment();
   vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
   vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
   float up=.52+.38*n.y;
   vec3 sky=vec3(.68,.76,.83)*(.43+.78*up);
   sky+=vec3(.46)*max(.0,dot(n,normalize(vec3(-.37,1.,-.35))));
   float bevel=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),4.);
   float spark=smoothstep(-.11,.36,r.y)*(1.-ROUGHNESS*.81)*(.026+.189*METALLIC+.097*CLEARCOAT+bevel*.22);
   vec3 c=ALBEDO*sky+vec3(.73,.82,.91)*spark;
   vec3 dim=c*vec3(.164,.22,.29)+ALBEDO*vec3(.42,.26,.13)*max(.0,n.x);
   result=vec4(grade(mix(c,dim,evening)),1.);
   if(any(isinf(c))||any(isnan(c)))result=vec4(1.,.0,1.,1.);
  }
 `
 const wheel=compile(vert,frag)
 gl.uniform1i(wheel('grain'),7)
 gl.uniform1i(wheel('sediment'),7)
 gl.uniform1i(wheel('pneumatic'),1)
 gl.uniform3f(wheel('axle_up'),0,1,0)
 gl.uniform3f(wheel('enamel'),.117,.128,.095)
 const geometry=upload(buffers.tyre)
 globalThis.rubber=function(camera,body,evening,wet){
  wheel.use()
  frame(...camera,wheel)
  gl.uniform1f(wheel('wetness'),wet)
  gl.uniform1f(wheel('evening'),evening)
  gl.bindVertexArray(geometry.mesh)
  for(const transform of body.wheels){
   // A reflected left wheel has the opposite winding.
   if(transform[0]<0)gl.frontFace(gl.CCW)
   else gl.frontFace(gl.CW)
   gl.uniformMatrix4fv(wheel('MODEL_MATRIX'),false,transform)
   gl.drawElements(gl.TRIANGLES,geometry.count,gl.UNSIGNED_INT,0)
  }
  gl.frontFace(gl.CW)
  gl.bindVertexArray(null)
  check()
 }
}
