// [FICTIONAL] The same lens shader for the contact sheet, quantitative test
// and offline movie. The caller supplies the camera and its studio light.
'use strict'
const {open,put,shader}=require('./rain_gl.cjs')
const fs=require('node:fs')
const work='.work/light49/'
const mounts=JSON.parse(fs.readFileSync(work+'mounts.json','utf8'))
const palette=JSON.parse(fs.readFileSync(work+'palette.json','utf8'))
for(const key in palette.surfaces)if(mounts[key].donor!==90)
 palette.surfaces[key].push(['body'+key+'_springs','depot','trim'])

async function setup(page,ids,body=false,cabin=false){
 for(const style of new Set(ids.map(n=>mounts[n].style)))await put(page,'lens'+style,work+'lens'+style+'.bin')
 for(const id of ids)if(body){
  for(const [stem] of palette.surfaces[id])await put(page,stem,work+stem+'.bin')
 }
 for(const name in palette.swatches){
  if(!body&&!['treeline','enamel'].includes(name))continue
  if(name.startsWith('body')&&!ids.includes(Number(name.slice(4,6))))continue
  await put(page,name,work+name+'.rgba',true)
 }
 await put(page,'fractures','.work/occupied/fractures.rgba',true)
 await page.evaluate(require('./cab_stage.cjs'),{source:shader(cabin?'code/column/cab_glass.gdshader':'code/column/finish.gdshader'),material:palette})
 await page.evaluate(({source,plans})=>{
  const vert=source.slice(0,source.indexOf('vec3 ribs(')).replace(/void fold_finish\([^]+?\n}/,'')
  const vs=begin+vert+`
    layout(location=0) in vec3 position;
    layout(location=1) in vec3 axis;
    layout(location=2) in vec2 chart;
    layout(location=3) in vec4 layer;
    layout(location=4) in vec2 labels;
    out vec3 vNormal,vPoint,local_axis,local_point;
    out vec2 coords;
    out vec3 bezel;
    flat out ivec2 which;
    uniform vec2 lens;
    void main(){
     VERTEX=position;NORMAL=axis;COLOR=layer;UV=chart;UV2=labels;
     vertex();
     local_point=rest_point;local_axis=rest_axis;
     vPoint=(VIEW_MATRIX*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
     vNormal=mat3(VIEW_MATRIX*MODEL_MATRIX)*NORMAL;
     which=ivec2(kind,side);bezel=collar;coords=aperture;
     gl_Position=vec4(vPoint.xy*lens,-1.003*vPoint.z-.0501,-vPoint.z);
    }
  `
  const fs=begin+source+tone+`
    in vec3 vNormal,vPoint,local_axis,local_point;
    in vec2 coords;
    in vec3 bezel;
    flat in ivec2 which;
    out vec4 result;
    uniform int probe;
    void main(){
     VERTEX=vPoint;NORMAL=normalize(vNormal);VIEW=normalize(-vPoint);
     rest_point=local_point;rest_axis=local_axis;
     kind=which.x;side=which.y;collar=bezel;aperture=coords;
     CLEARCOAT=.0;
     fragment();
     vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
     vec3 light=mix(vec3(.91,.93,.96),vec3(.196,.219,.26),evening);
     float lambert=.51+.371*max(.0,dot(n,normalize(vec3(-.38,.76,-.41))))+.173*n.y;
     vec3 c=ALBEDO*light*lambert+EMISSION;
     vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
     float highlight=pow(max(.0,dot(r,normalize(vec3(.79,.51,-.23)))),19.);
     c+=vec3(.74,.83,.93)*highlight*SPECULAR*(1.-ROUGHNESS);
     vec3 mapped=grade(c*1.22);
     if(probe==1)mapped=vec3(1.+float(kind),1.+float(side),1.)/255.;
     if(probe==2)mapped=EMISSION/(vec3(1.)+EMISSION);
     if(any(isnan(c))||any(isinf(c))||abs(length(NORMAL)-1.)>.005)mapped=vec3(1.,.0,1.);
     result=vec4(mapped,1.);
    }
  `
  const headlights=compile(vs,fs)
  const at=headlights,glass={}
  for(const key in buffers)if(key.startsWith('lens'))glass[key.slice(4)]=upload(buffers[key],[3,3,2,4,2])
  gl.uniform1i(at('creases'),3)
  gl.uniform1i(at('cracks'),3)
  gl.uniform1i(at('tree_line'),6)
  gl.uniform1i(at('grain'),7)
  gl.uniform1i(at('wear_fields'),7)
  gl.activeTexture(gl.TEXTURE6)
  gl.bindTexture(gl.TEXTURE_2D,all.treeline)
  gl.activeTexture(gl.TEXTURE7)
  gl.bindTexture(gl.TEXTURE_2D,all.enamel)
  const identity=[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]
  function lamps({id,camera,t,signals=[0,0,0,0],intact=[1,1,1,1],power=1,evening=1,wet=.91,body=identity,probe=0}){
   at.use()
   const aim=frame(...camera,at)
   gl.uniformMatrix4fv(at('MODEL_MATRIX'),false,body)
   gl.uniform1f(at('evening'),evening)
   gl.uniform1f(at('field_time'),t)
   gl.uniform1f(at('wetness'),wet)
   gl.uniform1f(at('roadlight'),power)
   gl.uniform1f(at('patina'),id*.61803399%1)
   gl.uniform4fv(at('intact'),intact)
   gl.uniform4fv(at('signals'),signals)
   gl.uniform1i(at('probe'),probe)
   gl.enable(gl.CULL_FACE)
   const mesh=glass[plans[id].style]
   gl.bindVertexArray(mesh.mesh)
   gl.drawElements(gl.TRIANGLES,mesh.count,gl.UNSIGNED_INT,0)
   gl.disable(gl.CULL_FACE)
   gl.bindVertexArray(null)
   check()
   return aim
  }
  Object.assign(globalThis,{headlights,lamps,plans,identity})
 },{source:'vec2 UV2;\n'+shader('code/column/lamps.gdshader'),plans:mounts})
}
module.exports={work,setup,open,put,shader,palette,mounts}
