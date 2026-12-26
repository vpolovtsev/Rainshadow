// [FICTIONAL] A directional component for sunlight scattered toward
// the observer. Use the scene sun and its current linear-light colour.
float dust_forward(float alignment){
    float facing=clamp(alignment,0.,1.);
    float low_sun=1.-smoothstep(.063,.682,ridge_sun.y);
    return (pow(facing,5.)*.147+pow(facing,18.)*(.083+.417*low_sun))
        *smoothstep(.048,.646,ridge_sun.w);
}
