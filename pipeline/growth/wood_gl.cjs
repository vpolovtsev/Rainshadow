// [FICTIONAL] Software material check for game vegetation and fractured wood.
// The studio uses the actual bend, cut, landing, wood, leaf and litter code.
// Its sun, backdrop and single shadow map are review lighting only.
'use strict'
const fs=require('node:fs')
const {withRenderer,loadMaterials,shade}=require('../terrain/soil_gl.cjs')
const folder='.work/wood47/'
const forest=JSON.parse(fs.readFileSync(folder+'wood.json','utf8'))
const parse=name=>fs.readFileSync('code/growth/'+name,'utf8')
const convert=src=>src
 .replace(/^#include "res:\/\/code\/terrain\/.*$/gm,'')
 .replace(/^(shader_type|render_mode)[^\n]+/gm,'')
 .replace(/^(global |instance )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
const foliage=convert(parse('broken.gdshader')
 .replace(/#include .*foliage\.gdshaderinc"/,parse('foliage.gdshaderinc'))
 .replace(/#include .*rind\.gdshaderinc"/,parse('rind.gdshaderinc'))
 .replace(/#include .*fracture\.gdshaderinc"/,parse('fracture.gdshaderinc')))
const lo=foliage.indexOf('if (ground_cover) {'),hi=foliage.indexOf('if (culled) {',lo)
if(lo<0||hi<=lo)throw Error('Missing vegetation path')
const source=foliage.slice(0,lo)+`
 if(neighbours && species<8 && dot(base.xz-vec2(96.,-96.),base.xz-vec2(96.,-96.))<37. && field_time>=.0){
  vec2 stamp=rs_stamp(base.xz);
  base.y+=stamp.x;
  stem*=1.-stamp.y;
 }
 `+foliage.slice(hi)
const relief=convert(parse('../terrain/relief.gdshaderinc'))
// [FICTIONAL] The studio has no active match. Dress the edge with a
// seeded band of the field's scanned LODs and real turf instances.
const outskirts={
 fir_wood:[9,14,.79,1.42], spruce_wood:[10,13,.97,1.64],
 lime_wood:[11,8,.65,1.16], alder_wood:[13,9,.79,1.48],
 oak_wood:[14,9,1.05,1.51], hedge_wood:[8,123,.47,1.23],
 turf:[0,4620,.74,1.66],pasture:[0,1106,.41,1.21],
 fern_far:[5,218,.69,1.94],nettle_far:[2,390,.8,1.43],
 daisy_far:[3,230,.49,1.46],blades:[0,1090,.7,1.29],
 spike:[1,135,.74,1.52],flint:[7,63,.5,1.63]
}

const shavings=convert(parse('litter.gdshader'))

async function scene({source,relief,shavings,outskirts,measure,items,shard}){
 const {gl,get,link,lighting,buffer,check}=globalThis.lab
 function program(text,chip=false){
  const v=text.indexOf('void vertex()'),f=text.indexOf('void fragment()')
  const fields=text.slice(0,v)
  let vertex=fields.replace(/^varying /gm,'out ').replace(/vec3 open_wood\([\s\S]*?\n\}/,'').replace(/void wood_relief\([\s\S]*?\n\}/,'')+text.slice(v,f)
  if(!chip)vertex=vertex.replace('marking=foliage_tone','marking=neighbours ? INSTANCE_CUSTOM : foliage_tone').replace('garden=old_root.xz','garden=neighbours ? base.xz : old_root.xz')
  const fragment=fields.replace(/^varying /gm,'in ').replace(/vec4 land_bough\([\s\S]*?\n\}/,'')+text.slice(f)
  let vs=`
  layout(location=0) in vec3 pos;
  layout(location=1) in vec3 normal;
  layout(location=2) in vec2 uv;
  layout(location=3) in vec2 tag;
  layout(location=4) in vec4 tone;
  layout(location=5) in mat4 actor;
  layout(location=9) in vec4 attrib;
  layout(location=10) in vec4 pigment;
  uniform mat4 camera, pose;
  uniform bool neighbours;
  uniform vec3 observer;
  mat4 MAIN_CAM_INV_VIEW_MATRIX;
  out vec3 point,N;
  out vec2 st,uv2;
  out vec4 colour;
  mat3 MODEL_NORMAL_MATRIX;
  mat4 MODEL_MATRIX;
  vec3 VERTEX,NORMAL;
  vec2 UV,UV2;
  vec4 COLOR,INSTANCE_CUSTOM;
  `+(chip?'':relief)+vertex+`
  void main(){
    MAIN_CAM_INV_VIEW_MATRIX=mat4(1.);
    MAIN_CAM_INV_VIEW_MATRIX[3].xyz=observer;
    MODEL_MATRIX=`+(chip?'actor':'(neighbours?actor:pose)')+`;
    MODEL_NORMAL_MATRIX=transpose(inverse(mat3(MODEL_MATRIX)));
    VERTEX=pos;NORMAL=normal;UV=uv;UV2=tag;COLOR=`+(chip?'pigment':'tone')+`;
    INSTANCE_CUSTOM=attrib;
    vertex();
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    N=normalize(MODEL_NORMAL_MATRIX*NORMAL);st=UV;uv2=UV2;colour=COLOR;
    gl_Position=camera*vec4(point,1.);
  }`
  const frag=`
  in vec3 point,N;
  in vec2 st,uv2;
  in vec4 colour;
  uniform vec3 observer;
  #define UV st
  #define UV2 uv2
  #define COLOR colour
  #define FRONT_FACING gl_FrontFacing
  vec3 VIEW,NORMAL,VERTEX,ALBEDO,BACKLIGHT,NORMAL_MAP=vec3(.5,.5,1.);
  float ALPHA=1.,ROUGHNESS,SPECULAR,AO=1.,ALPHA_SCISSOR_THRESHOLD=.0,ALPHA_ANTIALIASING_EDGE,NORMAL_MAP_DEPTH=0.;
  vec2 ALPHA_TEXTURE_COORDINATE;
  `+fragment+lighting+`
  void main(){
    VIEW=normalize(observer-point);
    VERTEX=point-observer;
    NORMAL=normalize(N);
    fragment();
    if(ALPHA<ALPHA_SCISSOR_THRESHOLD)discard;
    if(only_shadow)return;
    vec3 x=dFdx(point),y=dFdy(point);
    vec2 s=dFdx(st),t=dFdy(st);
    vec3 g=cross(y,NORMAL),h=cross(NORMAL,x);
    vec3 T=g*s.x+h*t.x,B=g*s.y+h*t.y;
    vec2 bumps=NORMAL_MAP.xy*2.-1.;
    vec3 target=NORMAL+NORMAL_MAP_DEPTH*(T*bumps.x-B*bumps.y)*inversesqrt(max(1.e-18,max(dot(T,T),dot(B,B))));
    vec3 n=normalize(target);
    frame=illuminate(point,observer,n,ALBEDO,SPECULAR,ROUGHNESS,AO);
    vec3 reflected=pow(frame.rgb,vec3(2.2));
    reflected+=BACKLIGHT*(.116+max(.0,dot(-n,sun))*1.68);
    frame.rgb=pow(reflected,vec3(.4545));
  }`
  const outputs=[]
  if(measure&&!chip){
   vs=vs.replace('out vec3 point,N;', 'out vec3 point,N;out vec4 gauge;')
    .replace('N=normalize(MODEL_NORMAL_MATRIX*NORMAL);','gauge=vec4(point.y-relief(point.xz),above_tear,UV2.x,ground_shade);N=normalize(MODEL_NORMAL_MATRIX*NORMAL);')
   outputs.push('gauge')
  }
  const handle=link(vs,frag,outputs)
  return {handle,u:k=>gl.getUniformLocation(handle,k)}
 }
 const tree=program(source),shardProgram=program(shavings,true)
 const quad=`
 out vec2 vertex;
 void main(){
  vertex=vec2((gl_VertexID<<1)&2,gl_VertexID&2)*2.-1.;
  gl_Position=vec4(vertex,1.,1.);
 }`
 const skyPass=link(quad,`
 in vec2 vertex;
 uniform sampler2D forest_sky;
 uniform vec3 rightward,upward,back;
 uniform float sky_pan,tone;
 out vec4 frame;
 void main(){
  vec3 ray=normalize(rightward*vertex.x+upward*vertex.y-back);
  vec2 uv=vec2(.5+atan(ray.x,ray.z)*.15915494+sky_pan,.5-asin(ray.y)*.31830989+.014);
  vec3 c=textureLod(forest_sky,uv,1.83).rgb;
  frame=vec4(pow(c*vec3(.91,.94,.91)*tone,vec3(.45454)),1.);
 }`)
 const vao0=gl.createVertexArray()
 const use=(target,k,slot)=>gl.uniform1i(gl.getUniformLocation(target,k),slot)
 const unit=gl.TEXTURE0
 const mat=async(key,id,srgb,edge=false)=>{
  gl.activeTexture(unit+id)
  gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
  const image=await createImageBitmap(new Blob([await get(key)]),{colorSpaceConversion:'none',premultiplyAlpha:'none'})
  gl.texImage2D(gl.TEXTURE_2D,0,srgb?gl.SRGB8_ALPHA8:gl.RGBA8,gl.RGBA,gl.UNSIGNED_BYTE,image)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
  if(edge)gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  gl.generateMipmap(gl.TEXTURE_2D)
  image.close()
  check()
 }
 if(gl.getParameter(gl.MAX_COMBINED_TEXTURE_IMAGE_UNITS)<26)throw Error('Insufficient texture units')
 await mat('backdrop',16,true,true)
 await mat('wildflower',24,true,true)
 await mat('meadow',25,true,true)
 await mat('rind',23,false)
 await mat('canopy',17,true)
 await mat('micro',18,false)
 await mat('cloudlets',19,false)
 await mat('groves',20,true)
 gl.useProgram(skyPass)
 use(skyPass,'forest_sky',16)
 gl.useProgram(tree.handle)
 for(const [i,k] of ['canopy','micro','cloudlets','groves'].entries())use(tree.handle,k,17+i)
 for(const [i,k] of ['rs_network','rs_earthworks','rs_mounds','rs_forms','rs_elevation','rs_cover'].entries())use(tree.handle,k,i)
 use(tree.handle,'rind',23)
 gl.uniform1i(tree.u('rs_region'),1)
 gl.uniform1i(tree.u('depth_test'),10)
 gl.useProgram(shardProgram.handle)
 gl.uniform1i(shardProgram.u('depth_test'),10)
 const bind=(n,m,stride=0,pos=0,step=0)=>{
  gl.enableVertexAttribArray(n)
  gl.vertexAttribPointer(n,m,gl.FLOAT,false,stride*4,pos*4)
  gl.vertexAttribDivisor(n,step)
 }
 const db={}
 for(const [key,item] of Object.entries({...items,...outskirts})){
  for(const tag of (item.tree?['','_cap','_heel']:[''])){
   const data=await get(key+tag)
   const [n,ni]=new Uint32Array(data,0,2)
   if(data.byteLength!==8+n*56+ni*4)throw Error('Bad layout for '+key+tag)
   const vao=gl.createVertexArray()
   gl.bindVertexArray(vao)
   buffer(gl.ARRAY_BUFFER,new Float32Array(data,8,n*14))
   bind(0,3);bind(1,3,0,3*n);bind(2,2,0,6*n);bind(3,2,0,8*n);bind(4,4,0,10*n)
   buffer(gl.ELEMENT_ARRAY_BUFFER,new Uint32Array(data,8+n*56,ni))
   db[key+tag]={vao,count:ni,vertices:n}
   check()
  }
  if(!item.pieces?.length)continue
  const vao=gl.createVertexArray()
  gl.bindVertexArray(vao)
  buffer(gl.ARRAY_BUFFER,new Float32Array(shard.vertices))
  bind(0,3,8);bind(1,3,8,3);bind(2,2,8,6)
  buffer(gl.ELEMENT_ARRAY_BUFFER,new Uint32Array(shard.indices))
  buffer(gl.ARRAY_BUFFER,new Float32Array(item.pieces.flat()))
  for(let i=0;i<6;i++)bind(5+i,4,24,4*i,1)
  db[key+'_shards']={vao,count:shard.indices.length,n:item.pieces.length}
  check()
 }

 function copses(map){
  let seed=0x64bdc9f1
  const roll=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296)
  for(const [key,[kind,n,lo,hi]] of Object.entries(map)){
   const batch=db[key],placements=[]
   for(let j=0;j<n;j++){
    let x,z
    if(kind>=8){
     const theta=(j+roll())*6.283185/n
     const r=kind===8?9.8+roll()*6.45:12.6+roll()*4.37
     x=Math.cos(theta)*r;z=Math.sin(theta)*r
     if(x>1.1&&Math.abs(z)<3.9&&x<14.)continue
     if(x>10.7&&z<-1.5&&z>-9.36)continue
     if(z<-6.4&&x>-7.7&&x<12.9)continue
    }else{
     const fine=key==='blades'||key==='spike'||key==='flint'
     x=roll()*(fine?10:26)+(fine?2:-10)
     z=(roll()-.5)*(fine?10:23)
     const corn=.47+.23*Math.cos(x*1.29+z*.87)+.11*Math.sin(2.66*z-x)+.173*Math.cos(x*.77-z*.6)
     if(kind>0&&kind!==7&&roll()*.93>corn)continue
     if(key==='pasture'&&roll()*.77>corn)continue
    }
    const a=roll()*6.283185,c=Math.cos(a),s=Math.sin(a)
    const h=lo+(hi-lo)*roll(),t=h*(.87+roll()*.289),w=h*(.88+roll()*.286)
    placements.push(t*c,0,-t*s,0,0,h,0,0,w*s,0,w*c,0,96+x,(kind>=8?-.071:-.008)*h,-96+z,1,
       roll()*.86,roll()*.66+.166,roll(),kind>8?.19+roll()*.75:.0)
   }
   if(key==='hedge_wood'){
    // Bank of clustered hedges across the far boundary of the patch.
    // Keep the extra row separate so forest views remain open.
    batch.initial=placements.length/20
    for(let j=0;j<73;j++){
     const a=.19+2.76*j/72,c=Math.cos(a),s=Math.sin(a)
     const z=16.3+.94*Math.cos(6.*a)+.83*roll()
     const theta=roll()*6.28,v=Math.sin(theta),u=Math.cos(theta)
     const wide=.89+roll()*1.733,high=.65+roll()*.84+.18*Math.sin(9.*a)
     placements.push(wide*u,0,-wide*v,0,0,high,0,0,wide*v,0,wide*u,0,
       96+c*z,-.071,-96+s*z,1,roll()*.72,roll()*.65+.23,.31+roll()*.69,.0)
    }
   }
   batch.n=placements.length/20
   gl.bindVertexArray(batch.vao)
   buffer(gl.ARRAY_BUFFER,new Float32Array(placements))
   for(let i=0;i<5;i++)bind(5+i,4,20,4*i,1)
  }
  check()
 }
 copses(outskirts)
 const dust=link(`
 uniform mat4 camera;
 uniform vec3 windU,windV,location;
 uniform vec4 phase;
 uniform vec2 size;
 out vec2 uv;
 void main(){
  vec2 corn=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
  uv=vec2(.5+(corn.x-.5)*sign(phase.w),1.-corn.y);
  float c=cos(phase.z),s=sin(phase.z);
  vec2 plane=mat2(c,s,-s,c)*(corn-.5)*size;
  gl_Position=camera*vec4(location+plane.x*windU+plane.y*windV,1.);
 }`,`
 uniform sampler2DArray dust_map;
 uniform vec4 phase;
 uniform vec3 sun,windU,windV;
 uniform float opacity;
 in vec2 uv;
 out vec4 frame;
 void main(){
  if(any(greaterThan(abs(uv-.5),vec2(.5))))discard;
  float i=floor(phase.x);
  vec4 q=mix(texture(dust_map,vec3(uv,i)),texture(dust_map,vec3(uv,i+1.)),phase.x-i);
  vec3 grain=mix(vec3(.64,.508,.395),vec3(.799,.754,.679),abs(phase.w)-1.);
  vec2 v=(q.gb*2.-1.)*vec2(sign(phase.w),1.);
  float c=cos(phase.z),s=sin(phase.z);
  vec2 a=mat2(c,s,-s,c)*v;
  vec3 n=normalize((windU*a.x+windV*a.y)*1.86+.55*cross(windU,windV)+vec3(.0,.64,.0));
  vec3 base=grain*(.4+.92*q.a)*(.52+.78*max(.0,dot(n,sun)));
  frame=vec4(pow(base,vec3(.45454)),min(.982,opacity*phase.y*q.r*(1.27-.27*q.r)));
 }`)
 gl.useProgram(dust)
 use(dust,'dust_map',21)
 const air=gl.TEXTURE_2D_ARRAY
 gl.activeTexture(unit+21)
 gl.bindTexture(air,gl.createTexture())
 gl.texImage3D(air,0,gl.RGBA8,192,192,24,0,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(await get('dust')))
 gl.texParameteri(air,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
 gl.texParameteri(air,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
 gl.generateMipmap(air)
 gl.activeTexture(unit+22)
 gl.bindTexture(gl.TEXTURE_2D,gl.createTexture())
 const rows=(await get('edits')).byteLength/4096
 gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA32F,256,rows,0,gl.RGBA,gl.FLOAT,null)
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
 gl.bindVertexArray(null)
 gl.activeTexture(unit+10)
 gl.useProgram(globalThis.lab.pass)
 check()
 globalThis.stand={
  contacts({key,sample,time}){
   const a=items[key],u=tree.u
   gl.useProgram(tree.handle)
   gl.uniform3fv(u('observer'),[99.,2.1,-101.])
   gl.uniform1i(u('species'),8+a.kind)
   gl.uniform4fv(u('split_at'),a.pivot)
   gl.uniform4fv(u('old_root'),a.root)
   gl.uniform4fv(u('foliage_tone'),a.shade)
   gl.uniform4fv(u('bed_axis'),a.bed)
   gl.uniform4fv(u('bed_curve'),a.curve)
   gl.uniform4fv(u('bed_slope'),a.slope)
   gl.uniform1f(u('field_time'),time)
   gl.uniform1i(u('neighbours'),0)
   gl.uniformMatrix4fv(u('pose'),false,new Float32Array(sample.arm))
   gl.uniform4fv(u('collapse'),[a.tree?2:a.kind===4?4:3,...sample.rock])
   const probe=tag=>{
    const row=db[key+tag]
    gl.bindVertexArray(row.vao)
    const results=gl.createBuffer(),buf=gl.TRANSFORM_FEEDBACK_BUFFER
    gl.bindBuffer(buf,results)
    gl.bufferData(buf,16*row.vertices,gl.STREAM_READ)
    gl.bindBufferBase(buf,0,results)
    gl.enable(gl.RASTERIZER_DISCARD)
    gl.beginTransformFeedback(gl.POINTS)
    gl.drawArrays(gl.POINTS,0,row.vertices)
    gl.endTransformFeedback()
    gl.disable(gl.RASTERIZER_DISCARD)
    gl.bindBufferBase(buf,0,null)
    gl.bindBuffer(buf,results)
    const readings=new Float32Array(4*row.vertices)
    gl.getBufferSubData(buf,0,readings)
    gl.deleteBuffer(results)
    check()
    let valid=0,lowest=100,buried=0,soft=100,highest=-100,compressed=0
    for(let n=0;n<readings.length;n+=4){
     const h=readings[n],keep=readings[n+1],tile=readings[n+2],weight=readings[n+3]
     if(!Number.isFinite(h+keep+tile+weight))throw Error(key+' invalid position')
     if(a.tree&&keep<0)continue
     valid++
     lowest=Math.min(lowest,h)
     if(h<-.00015)buried++
     if(tile>=9.5&&tile<=21.5)soft=Math.min(soft,h)
     highest=Math.max(highest,h)
     if(weight<.99)compressed++
    }
    return {valid,lowest,highest,buried,soft,compressed}
   }
   return a.tree?[probe(''),probe('_cap')]:[probe('')]
  },
  sky({x,y,z,dx,dy,forest}){
   gl.bindVertexArray(vao0)
   gl.useProgram(skyPass)
   const u=k=>gl.getUniformLocation(skyPass,k)
   gl.uniform3fv(u('rightward'),x.map(v=>v/dx))
   gl.uniform3fv(u('upward'),y.map(v=>v/dy))
   gl.uniform3fv(u('back'),z)
   use(skyPass,'forest_sky',forest.meadow?23+forest.meadow:16)
   gl.uniform1f(u('sky_pan'),forest.pan||.0)
   gl.uniform1f(u('tone'),forest.gain||.8)
   gl.disable(gl.DEPTH_TEST)
   gl.drawArrays(gl.TRIANGLES,0,3)
   gl.enable(gl.DEPTH_TEST)
  },
  draw({forest,shadowed,uniforms,x,y,z,eye,time}){
   const {key,sample}=forest
   const a=items[key],u=tree.u
   gl.useProgram(tree.handle)
   gl.frontFace(gl.CW)
   uniforms(u,shadowed)
   const four=(k,v)=>gl.uniform4fv(u(k),v)
   if(forest.grove!==false){
    gl.uniform1i(u('neighbours'),1)
    four('collapse',[0,0,0,0])
    four('split_at',[0,0,0,1])
    for(const [k,[sp]] of Object.entries(outskirts)){
     if(forest.meadow && sp>8)continue
     const row=db[k]
     gl.uniform1i(u('species'),sp)
     gl.uniform1i(u('blades'),Number(k==='blades'))
     gl.bindVertexArray(row.vao)
     gl.drawElementsInstanced(gl.TRIANGLES,row.count,gl.UNSIGNED_INT,0,forest.meadow?row.n:(row.initial||row.n))
    }
    gl.uniform1i(u('neighbours'),0)
    gl.uniform1i(u('blades'),0)
    check()
   }
   gl.uniform1i(u('species'),8+a.kind)
   four('split_at',a.pivot)
   four('old_root',a.root)
   four('foliage_tone',a.shade)
   four('bed_axis',a.bed)
   four('bed_curve',a.curve)
   four('bed_slope',a.slope)
   const piece=(tag,pose,role)=>{
    const obj=db[key+tag]
    gl.bindVertexArray(obj.vao)
    gl.uniformMatrix4fv(u('pose'),false,new Float32Array(pose))
    four('collapse',role===1?[1,0,0,0]:[role,...sample.rock])
    gl.drawElements(gl.TRIANGLES,obj.count,gl.UNSIGNED_INT,0)
   }
   piece('',sample.arm,!sample.active?0:(a.tree?2:a.kind===4?4:3))
   if(a.tree&&sample.active){
    piece('_heel',sample.foot,1)
    piece('_cap',sample.arm,2)
    const pieces=db[key+'_shards']
    gl.useProgram(shardProgram.handle)
    const at=shardProgram.u
    uniforms(at,shadowed)
    gl.uniform1f(at('break_time'),a.start_time)
    gl.uniform1f(at('impact_time'),a.impact)
    gl.bindVertexArray(pieces.vao)
    gl.drawElementsInstanced(gl.TRIANGLES,pieces.count,gl.UNSIGNED_INT,0,pieces.n)
   }
   check()
   gl.frontFace(gl.CCW)
   if(!shadowed&&sample.air.length&&forest.haze!==0){
    gl.bindVertexArray(vao0)
    gl.useProgram(dust)
    const at=k=>gl.getUniformLocation(dust,k)
    uniforms(at,false)
    gl.uniform3fv(at('windU'),x)
    gl.uniform3fv(at('windV'),y)
    gl.uniform1f(at('opacity'),forest.haze??.8)
    gl.enable(gl.BLEND)
    gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA)
    gl.depthMask(false)
    const distance=q=>(q[0]-eye[0])*z[0]+(q[1]-eye[1])*z[1]+(q[2]-eye[2])*z[2]
    for(const cloud of sample.air.sort((a,b)=>distance(a)-distance(b))){
     gl.uniform3fv(at('location'),cloud.slice(0,3))
     gl.uniform2fv(at('size'),cloud.slice(3,5))
     gl.uniform4fv(at('phase'),cloud.slice(5,9))
     gl.drawArrays(gl.TRIANGLES,0,3)
    }
    gl.depthMask(true)
    gl.disable(gl.BLEND)
    check()
   }
  }
 }
}

async function studio(names,callback,width=1024,measure=false){
 const assets={backdrop:'reference/growth/niederwihl_forest.jpg',
   meadow:'reference/growth/small_rural_road_02.jpg',wildflower:'reference/growth/wildflower_field.jpg',dust:folder+'dust.rgba'}
 const items={}
 for(const key of Object.keys(outskirts))assets[key]=folder+key+'.bin'
 for(const key of names){
  const {frames,...item}=forest[key]
  items[key]=item
  for(const tag of item.tree?['','_cap','_heel']:[''])assets[key+tag]=folder+key+tag+'.bin'
 }
 for(const key of ['cloudlets','rind','canopy','micro','groves'])assets[key]=folder+key+'.png'
 await withRenderer(true,async page=>{
  await loadMaterials(page)
  await page.evaluate(scene,{source,relief,shavings,outskirts,measure,items,shard:forest.shard})
  await callback(async({key,time,eye,center,fov,span,sun,...etc})=>{
    const series=forest[key].frames
    const sample=series[Math.min(series.length-1,Math.max(0,Math.round(time*60)))]
    const forestShot={key,sample,span,sun,...etc}
    await page.evaluate(intact=>globalThis.lab.set('rs_earthworks',intact?22:1),time<0)
    const png=await page.evaluate(shade,{mode:2,eye,center,fov,time,forest:forestShot})
    return Buffer.from(png.split(',')[1],'base64')
  },page)
 },width,assets)
}
module.exports={forest,studio}
