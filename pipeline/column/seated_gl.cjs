// [FICTIONAL] Render a seated skeleton and the fittings in cab space.
// All mesh and bone data is exported by the headless game, including
// the deformed knuckles, expression controls and the wheel orientation.
'use strict'
const fs=require('node:fs')
const {put,shader,setup}=require('./lights_gl.cjs')
const work='.work/driver50/'
const people='.work/people46/'
const read=(root,name)=>JSON.parse(fs.readFileSync(root+name+'.json','utf8'))
const cars=read(work,'seating')
async function interior(page,ids){
 const geometry=read(people,'geometry')
 const textures=read(people,'textures')
 await setup(page,ids,true,true)
 for(const id of ids){
  await put(page,'seat'+id,work+'seat'+id+'.bin')
  await put(page,'spokes'+id,work+'spokes'+id+'.bin')
  const n=id%10
  await put(page,'crew'+n,people+'crew'+n+'.bin')
 }
 for(const name of ['fibre','finish','portraits','skin',...ids.map(x=>'cloth_'+(x%10))])
  await put(page,name,people+name+'.tex',true)
 const cloth=shader('code/people/cloth.gdshader')
 const vertex=cloth.indexOf('void vertex()'),end=cloth.indexOf('\n}',vertex)+2
 const common=cloth.slice(0,vertex)
 const vars=fs.readFileSync('code/people/cloth.gdshader','utf8').match(/^varying .+;/gm).map(v=>v.slice(8))
 const declarations=mode=>vars.reduce((s,v)=>s.replace(v,mode+' '+v),common)
 const v=declarations('out')+cloth.slice(vertex,end)
 const f=declarations('in')+cloth.slice(end)
 await page.evaluate(({v,f,trim,geometry,textures,cars,ids})=>{
  const header=`
   uniform mat4 MODEL_MATRIX,VIEW_MATRIX,INV_VIEW_MATRIX;
   uniform vec2 lens;
   uniform float evening;
  `
  const vs=header+`
   layout(location=0) in vec3 src_pos;
   layout(location=1) in vec3 src_normal;
   layout(location=2) in vec4 src_tan;
   layout(location=3) in vec2 UV;
   layout(location=4) in vec2 UV2;
   layout(location=5) in vec4 COLOR;
   layout(location=6) in ivec4 bone;
   layout(location=7) in vec4 weight;
   uniform mat4 bones[20],chair;
   out vec3 point,normal,tangent,bitangent;
   out vec2 tex0,tex1;
   out vec4 rgba;
   mat3 MODEL_NORMAL_MATRIX;
   vec3 VERTEX,NORMAL;
   ${v}
   void main(){
    mat4 model=weight.x*bones[bone.x]+weight.y*bones[bone.y]+weight.z*bones[bone.z]+weight.w*bones[bone.w];
    VERTEX=(model*vec4(src_pos,1.)).xyz;
    NORMAL=normalize(mat3(model)*src_normal);
    MODEL_NORMAL_MATRIX=mat3(MODEL_MATRIX*chair);
    vertex();
    mat4 local=VIEW_MATRIX*MODEL_MATRIX*chair;
    point=(local*vec4(VERTEX,1.)).xyz;
    normal=normalize(mat3(local)*NORMAL);
    tangent=normalize(mat3(local)*mat3(model)*src_tan.xyz);
    bitangent=cross(normal,tangent)*src_tan.w;
    tex0=UV;tex1=UV2;rgba=COLOR;
    gl_Position=vec4(point.xy*lens,-1.003*point.z-.0501,-point.z);
   }
  `
  const fs=header+tone+`
   in vec3 point,normal,tangent,bitangent;
   in vec2 tex0,tex1;
   in vec4 rgba;
   out vec4 result;
   #define UV tex0
   #define UV2 tex1
   #define COLOR rgba
   vec3 VIEW,NORMAL,TANGENT,BINORMAL,VERTEX;
   vec3 ALBEDO=vec3(.0),NORMAL_MAP=vec3(.5,.5,1.);
   float NORMAL_MAP_DEPTH=1.,SSS_STRENGTH=.0,ROUGHNESS=.7,SPECULAR=.5,METALLIC=.0,RIM=.0,RIM_TINT=.0;
   mat4 PROJECTION_MATRIX;
   uniform int passNo;
   ${f}
   void main(){
    TANGENT=normalize(tangent);
    BINORMAL=normalize(bitangent);
    NORMAL=normalize(normal);
    VIEW=normalize(-point);VERTEX=point;
    PROJECTION_MATRIX=mat4(lens.y);
    fragment();
    vec2 n2=vec2(NORMAL_MAP.x*2.-1.,1.-NORMAL_MAP.y*2.);
    vec3 bump=NORMAL*sqrt(max(.0,1.-dot(n2,n2)))+TANGENT*n2.x+BINORMAL*n2.y;
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*mix(NORMAL,bump,NORMAL_MAP_DEPTH));
    vec3 v=mat3(INV_VIEW_MATRIX)*VIEW;
    vec3 sun=normalize(daylight);
    float key=max(.0,dot(n,sun));
    float up=.5+.5*n.y;
    float wrap=clamp((dot(n,sun)+.31)/1.31,.0,1.);
    float diffuse=mix(key,wrap,clamp(SSS_STRENGTH+.19,.0,.88));
    vec3 ambient=mix(vec3(.225,.196,.163),vec3(.285,.345,.399),up);
    vec3 lamp=ambient*.78+vec3(.581,.524,.408)*diffuse;
    float shine=pow(max(.0,dot(normalize(sun+v),n)),mix(114.,6.,ROUGHNESS));
    float grazing=pow(1.-max(.0,dot(n,v)),3.);
    vec3 lit=ALBEDO*lamp+vec3(.216,.196,.161)*shine*SPECULAR*(1.-ROUGHNESS);
    lit+=ALBEDO*grazing*RIM;
    lit*=mix(vec3(.37,.419,.494),vec3(1.),shade(point));
    vec3 c=mix(lit,lit*vec3(.138,.188,.233),evening);
    result=vec4(grade(c*1.347),1.);
    if(passNo==1)result=vec4(1.,0.,0.,1.);
    if(any(isnan(c))||any(isinf(c)))result=vec4(1.,.0,1.,1.);
   }
  `
  const person=compile(vs,fs)
  const wardrobe={}
  function material(layer,channel,n){
   const {width,height,srgb}=textures[layer]
   return bind(person,channel,n,layer,width,height,{mip:true,srgb})
  }
  material('finish','finish',4)
  material('skin','skin_map',5)
  material('portraits','portraits',15)
  const targets={}
  const outfit=material('fibre','fibres',1)
  for(const id of ids){
   const k=id%10
   wardrobe[k]=material('cloth_'+k,'print_map',0)
   const vao=gl.createVertexArray()
   const buffer=buffers['crew'+k],info=geometry[k]
   gl.bindVertexArray(vao)
   for(const [n,[start,count]] of info.layout.entries()){
    const target=n===6?gl.ELEMENT_ARRAY_BUFFER:gl.ARRAY_BUFFER
    gl.bindBuffer(target,gl.createBuffer())
    gl.bufferData(target,buffer.subarray(start,start+count),gl.STATIC_DRAW)
    if(n===7||n===8){
     gl.enableVertexAttribArray(n-1)
     if(n===7)gl.vertexAttribIPointer(6,4,gl.INT,0,0)
     else gl.vertexAttribPointer(7,4,gl.FLOAT,false,0,0)
    }else if(n<6){
     gl.enableVertexAttribArray(n)
     gl.vertexAttribPointer(n,[3,3,4,2,2,4][n],gl.FLOAT,false,0,0)
    }
   }
   targets[id]={vao,info}
   check()
  }
  gl.bindVertexArray(null)
  function driver({id,t,camera,pose,wet,evening,probe=0}){
   const profile=cars[id],{info,vao}=targets[id]
   person.use()
   frame(...camera,person)
   gl.uniform4fv(person('head_frame'),pose.head)
   for(const [tag,data] of Object.entries({iris_dye:profile.iris,cadence:profile.cadence,dye:profile.dye}))
    gl.uniform3fv(person(tag),data)
   for(const [tag,value] of Object.entries({sheltered:1,portrait:profile.face,wetness:wet,field_time:t,evening}))
    gl.uniform1f(person(tag),value)
   gl.uniform4f(person('water_marks'),0,0,-100,-100)
   gl.uniformMatrix4fv(person('MODEL_MATRIX'),false,pose.body)
   gl.uniformMatrix4fv(person('chair'),false,profile.chair)
   gl.uniformMatrix4fv(person('bones[0]'),false,pose.bones)
   gl.uniform1i(person('passNo'),probe)
   gl.activeTexture(gl.TEXTURE0)
   gl.bindTexture(gl.TEXTURE_2D,wardrobe[id%10])
   gl.activeTexture(gl.TEXTURE1)
   gl.bindTexture(gl.TEXTURE_2D,outfit)
   gl.bindVertexArray(vao)
   gl.drawElements(gl.TRIANGLES,info.index_count,gl.UNSIGNED_INT,0)
   gl.bindVertexArray(null)
   check()
  }
  const tvs=begin+trim.slice(0,trim.indexOf('void fragment()'))+`
   layout(location=0) in vec3 p;
   layout(location=1) in vec3 axis;
   layout(location=2) in vec4 pigment;
   uniform vec2 lens;
   uniform mat4 assembly;
   out vec3 toViewer,location,mainAxis;
   out vec4 tintCol;
   void main(){
    VERTEX=p;NORMAL=axis;COLOR=pigment;
    vertex();
    mat4 view=VIEW_MATRIX*MODEL_MATRIX*assembly;
    toViewer=(view*vec4(VERTEX,1.)).xyz;
    tintCol=COLOR;mainAxis=mat3(view)*NORMAL;location=cabin;
    gl_Position=vec4(toViewer.xy*lens,-1.003*toViewer.z-.0501,-toViewer.z);
   }
  `
  const tfs=begin+trim+tone+`
   in vec3 toViewer,location,mainAxis;
   in vec4 tintCol;
   out vec4 result;
   void main(){
    VERTEX=toViewer;NORMAL=normalize(mainAxis);COLOR=tintCol;
    cabin=location;
    fragment();
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 sun=normalize(daylight);
    vec3 light=vec3(.41,.453,.49)*(.67+.26*n.y)+vec3(.713,.648,.594)*max(.0,dot(n,sun));
    vec3 c=ALBEDO*light*mix(vec3(1.),vec3(.148,.21,.262),evening);
    result=vec4(grade(EMISSION+c*(.574+.526*shade(toViewer))),1.);
   }
  `
  const furnishings=compile(tvs,tfs)
  gl.uniform1i(furnishings('grain'),7)
  const meshes={}
  for(const k in buffers)if(k.startsWith('seat')||k.startsWith('spokes'))meshes[k]=upload(buffers[k],[3,3,4])
  function room({id,camera,pose,evening}){
   furnishings.use()
   frame(...camera,furnishings)
   gl.uniform1f(furnishings('evening'),evening)
   gl.uniform2fv(furnishings('motion'),pose.motion)
   gl.uniformMatrix4fv(furnishings('MODEL_MATRIX'),false,pose.body)
   gl.enable(gl.CULL_FACE)
   for(const [mesh,turn] of [[meshes['seat'+id],identity],[meshes['spokes'+id],pose.wheel]]){
    if(!mesh)continue
    gl.uniformMatrix4fv(furnishings('assembly'),false,turn)
    gl.bindVertexArray(mesh.mesh)
    gl.drawElements(gl.TRIANGLES,mesh.count,gl.UNSIGNED_INT,0)
   }
   gl.disable(gl.CULL_FACE)
   gl.bindVertexArray(null)
   check()
  }
  Object.assign(globalThis,{driver,room,cars,actorLight:person,trimLight:furnishings})
 },{v,f,trim:shader('code/column/cab_trim.gdshader'),geometry,textures,ids,cars})
}
module.exports={interior,cars,work}
