// [FICTIONAL] Shared offline bindings for the software art studies.
// Keep runtime and studio data separate. Block network traffic.
'use strict'
const fs=require('node:fs'),path=require('node:path')
const {chromium}=require('playwright-core')

function shader(file){
 const src=fs.readFileSync(file,'utf8')
 return src.replace(/^#include "res:\/\/(.+)".*$/gm,(_,p)=>shader(p))
  .replace(/^(shader_type|render_mode)[^\n]+/gm,'')
  .replace(/^(global |instance )?uniform ([^:;=\n]+)[^;\n]*;/gm,'uniform $2;')
  .replace(/^varying (flat )?/gm,'')
}

async function put(page,key,name,keep=false){
 const bytes=fs.readFileSync(name)
 for(let start=0;start<bytes.length;start+=2097152){
  const clip=bytes.subarray(start,start+2097152).toString('base64')
  await page.evaluate(({key,start,clip,count,keep})=>{
   const slot=keep?globalThis.assets:globalThis.buffers
   if(!start)slot[key]=new Uint8Array(count)
   slot[key].set(Uint8Array.fromBase64(clip),start)
  },{key,start,clip,count:bytes.length,keep})
 }
}

async function open(w,h,workload,{rigs=[],wash=''}={}){
 const exe=path.resolve(process.env['ProgramFiles(x86)'],'Microsoft/Edge/Application/msedge.exe')
 const browser=await chromium.launch({headless:true,executablePath:exe,args:[
  '--disable-gpu','--use-angle=swiftshader','--disable-background-networking',
  '--disable-sync','--no-first-run','--disable-features=msEdgeFirstRunExperience','--disable-extensions']})
 try{
  const page=await browser.newPage()
  await page.route('**/*',r=>r.abort())
  await page.evaluate(({w,h,rigs,wash})=>{
   const canvas=document.createElement('canvas')
   canvas.width=w
   canvas.height=h
   const gl=canvas.getContext('webgl2',{antialias:false,preserveDrawingBuffer:true,premultipliedAlpha:false,alpha:false})
   if(!gl)throw Error('No software GL')
   const info=gl.getExtension('WEBGL_debug_renderer_info')
   const device=info&&gl.getParameter(info.UNMASKED_RENDERER_WEBGL)
   if(!device?.includes('SwiftShader'))throw Error('Need the software renderer')
   gl.disable(gl.DITHER)
   const check=()=>{const e=gl.getError(); if(e)throw Error('Software GL '+e)}
   function compile(vs,fs,outputs=[]){
    const program=gl.createProgram()
    for(const [kind,body] of [[gl.VERTEX_SHADER,vs],[gl.FRAGMENT_SHADER,fs]]){
     const stage=gl.createShader(kind)
     const head='#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2D;\nprecision highp sampler2DArray;\n'
     gl.shaderSource(stage,head+body)
     gl.compileShader(stage)
     if(!gl.getShaderParameter(stage,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(stage))
     gl.attachShader(program,stage)
    }
    if(outputs.length)gl.transformFeedbackVaryings(program,outputs,gl.INTERLEAVED_ATTRIBS)
    gl.linkProgram(program)
    if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
    gl.useProgram(program)
    const at=name=>gl.getUniformLocation(program,name)
    at.use=()=>gl.useProgram(program)
    at.program=program
    return at
   }
   function setRig(at,id){
    const row=rigs.find(r=>r[0]===id)
    const values=row[2].length?row[2]:Array(8).fill(0)
    gl.uniform4fv(at('washer'),values.slice(0,4))
    gl.uniform4fv(at('linkage'),values.slice(4))
    return values
   }
   function bind(at,key,n,file,width,height,{srgb=false,repeat=false,mip=false}={}){
    const bytes=assets[file], z=bytes.length/(width*height*4)
    if(z<1||!Number.isInteger(z))throw Error('Wrong buffer '+file+' x'+z)
    const dst=z>1?gl.TEXTURE_2D_ARRAY:gl.TEXTURE_2D
    const tex=gl.createTexture()
    gl.uniform1i(at(key),n)
    gl.activeTexture(gl.TEXTURE0+n)
    gl.bindTexture(dst,tex)
    gl.texParameteri(dst,gl.TEXTURE_WRAP_S,repeat?gl.REPEAT:gl.CLAMP_TO_EDGE)
    gl.texParameteri(dst,gl.TEXTURE_WRAP_T,repeat?gl.REPEAT:gl.CLAMP_TO_EDGE)
    gl.texParameteri(dst,gl.TEXTURE_MIN_FILTER,mip?gl.LINEAR_MIPMAP_LINEAR:gl.LINEAR)
    gl.texParameteri(dst,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
    const format=srgb?gl.SRGB8_ALPHA8:gl.RGBA8
    if(z>1)gl.texImage3D(dst,0,format,width,height,z,0,gl.RGBA,gl.UNSIGNED_BYTE,bytes)
    else gl.texImage2D(dst,0,format,width,height,0,gl.RGBA,gl.UNSIGNED_BYTE,bytes)
    if(mip)gl.generateMipmap(dst)
    check()
    return tex
   }
   function upload(bytes,layout=[3,3,2,4]){
    const [verts,count]=new Uint32Array(bytes.buffer,0,2)
    const input=gl.createBuffer()
    const mesh=gl.createVertexArray()
    const element=gl.createBuffer()
    gl.bindVertexArray(mesh)
    gl.bindBuffer(gl.ARRAY_BUFFER,input)
    gl.bufferData(gl.ARRAY_BUFFER,bytes,gl.STATIC_DRAW)
    let off=8
    const attrib=[]
    layout.forEach((k,i)=>{
     gl.enableVertexAttribArray(i)
     gl.vertexAttribPointer(i,k,gl.FLOAT,false,0,off)
     attrib.push(new Float32Array(bytes.buffer,off,k*verts))
     off+=4*k*verts
    })
    const indices=new Uint32Array(bytes.buffer,off,count)
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,element)
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,indices,gl.STATIC_DRAW)
    if(bytes.byteLength!==off+count*4)throw Error('Mismatched layout')
    check()
    return {verts,count,attrib,indices,mesh,drop(){
     gl.bindVertexArray(null)
     gl.deleteBuffer(input);gl.deleteBuffer(element);gl.deleteVertexArray(mesh)
    }}
   }
   Object.assign(globalThis,{assets:{},buffers:{},gl,canvas,device,check,compile,setRig,bind,upload,wash,rigs,w,h})
  },{w,h,rigs,wash})
  return await workload(page)
 }finally{await browser.close()}
}
module.exports={open,shader,put}
