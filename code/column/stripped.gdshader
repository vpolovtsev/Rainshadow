shader_type spatial;
// [FICTIONAL] On a wreck these two original surfaces have been replaced
// by the seam-split set. Collapse the old triangles outside the frustum.
render_mode unshaded, shadows_disabled;
void vertex() {
    POSITION = vec4(0., 0., 2., 1.);
}
