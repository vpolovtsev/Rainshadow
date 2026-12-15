// [FICTIONAL] Decorative losses in the outer wall finish only. Keep a
// separate material for the handful of marked buildings. The ordinary
// building shader can still use an opaque early depth pass.
varying flat vec3 cut_eye;
uniform sampler2D cut_mask : filter_linear, repeat_disable;
instance uniform vec4 loss0=vec4(.0);
instance uniform vec4 loss1=vec4(.0);
instance uniform vec4 loss2=vec4(.0);

// XYZ is a wall centre. The integer part of W holds the face and
// silhouette. The fraction holds the radius of the supported patch.
vec4 flaked(vec4 patch_id,vec3 art,vec3 local_eye,inout vec3 slope){
	if(patch_id.w<.5) return vec4(.0);
	float code=floor(patch_id.w)-1.;
	float side=mod(code,4.);
	float number=floor(code*.25);
	float radius=fract(patch_id.w);
	vec3 n=side<.5?vec3(.0,.0,-1.):(side<1.5?vec3(1.,.0,.0):(side<2.5?vec3(.0,.0,1.):vec3(-1.,.0,.0)));
	vec3 x=vec3(n.z,.0,-n.x);
	vec3 d=(art-patch_id.xyz)/radius;
	vec3 p=vec3(dot(d,x),d.y,dot(d,n));
	if(max(abs(p.x),abs(p.y))>.994 || p.z>.016 || p.z<-.244) return vec4(.0);
	vec2 at=(vec2(mod(number,4.),floor(number*.25))+.5+.5*p.xy)*.25;
	vec4 mask=textureLod(cut_mask,at,.0);
	// The normal remains continuous across face triangles and replicated
	// elevations. Fade out subpixel cracks when they get too fine.
	float scale=length(local_eye-art);
	vec2 pixel=vec2(1./1280.,.0);
	if(scale<37.){
		float h=textureLod(cut_mask,at+pixel.xy,.0).b-textureLod(cut_mask,at-pixel.xy,.0).b;
		float k=textureLod(cut_mask,at+pixel.yx,.0).b-textureLod(cut_mask,at-pixel.yx,.0).b;
		slope+=(x*h+vec3(.0,k,.0))*.56*(1.-smoothstep(12.,37.,scale));
	}
	mask.b*=1.-smoothstep(26.,54.,scale);
	return mask;
}

vec4 lost_surface(vec3 p,vec3 local_eye,inout vec3 slope){
	vec4 a=flaked(loss0,p,local_eye,slope);
	if(loss1.w>.5) a=max(a,flaked(loss1,p,local_eye,slope));
	if(loss2.w>.5) a=max(a,flaked(loss2,p,local_eye,slope));
	return a;
}
