shader_type spatial;
// [FICTIONAL] Audio and visual effects use authored game timing and response curves.
render_mode skip_vertex_transform, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled;

global uniform float field_time;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 earth : source_color;
uniform bool snowy;

varying vec2 quadrant;
varying vec2 rotation;
varying vec3 tint;
varying float density;
varying float edge_depth;
varying float heat;
varying float erosion;

void vertex() {
    // Packed: birth, reciprocal duration, material + random fraction, opacity.
    float elapsed = max(0.0, field_time - INSTANCE_CUSTOM.x);
    float age = elapsed * INSTANCE_CUSTOM.y;
    float kind = floor(INSTANCE_CUSTOM.z);
    float seed = fract(INSTANCE_CUSTOM.z);
    float angle = 6.283185 * seed + (1.6 * seed - 0.8) * age;
    rotation = vec2(cos(angle), sin(angle));
    bool smoke = kind == 1.0;
    bool cinder = kind == 2.0;
    bool splash = kind == 3.0;
    bool flame = kind == 4.0;
    bool flash = kind == 5.0;
    vec3 velocity = 24.0 * (COLOR.rgb - vec3(0.5));
    float drag = 1.0 - exp(-elapsed * (smoke ? 0.47 : 1.6));
    vec3 origin = MODEL_MATRIX[3].xyz;
    vec3 centre = origin + velocity * drag * (smoke ? 2.13 : 0.625);
    centre += vec3(0.49, smoke ? 0.38 : 0.11, -0.18) * elapsed;
    if (cinder || splash) {
        centre = origin + elapsed * velocity;
        centre.y -= 4.9 * elapsed * elapsed;
    }
    float scale = length(MODEL_MATRIX[0].xyz);
    float width = scale * (splash ? (0.3 + age) : (0.35 + 1.04 * sqrt(age)));
    vec3 eye = (VIEW_MATRIX * vec4(centre, 1.0)).xyz;
    vec2 offset = mat2(rotation, vec2(-rotation.y, rotation.x)) * VERTEX.xy;
    eye.xy += offset * width * vec2(1.0, splash ? 1.48 : 1.0);
    edge_depth = clamp(width * 0.22, 0.012, 0.95);
    erosion = age * age * 0.22;
    density = INSTANCE_CUSTOM.w * (1.0 - smoothstep(0.07, 1.0, age));
    density *= smoothstep(0.13, 0.68 + width * 0.3, -eye.z);
    if (!cinder && !splash && !flash) {
        density *= smoothstep(0.0, 0.075, elapsed + 0.014);
    }
    tint = smoke ? vec3(0.055, 0.054, 0.053) + vec3(0.142 * age) : earth;
    if (splash) { tint = vec3(0.52, 0.62, 0.71); }
    if (snowy && !smoke) { tint = vec3(0.77, 0.79, 0.81); }
    heat = cinder ? 3.4 * pow(1.0 - min(1.0, age), 2.0) : 0.0;
    if (flame || flash) {
        heat = (flash ? 27. : 7.8)*(1.-smoothstep(.03,.92,age));
        tint = vec3(.41,.103,.018);
        erosion += age*.23;
    }
    quadrant = vec2(mod(floor(4.0 * seed), 2.0), floor(2.0 * seed));
    VERTEX = density > 0.002 ? eye : vec3(0.0, 0.0, 1.0);
}

void fragment() {
    float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
    vec4 opaque = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
    float contact = smoothstep(0.0, edge_depth, VERTEX.z - opaque.z / opaque.w);
    vec3 tex = texture(sheet, 0.5 * (quadrant + UV * 0.994 + 0.003)).rgb;
    vec2 slope = mat2(rotation, vec2(-rotation.y, rotation.x)) * (tex.gb * 2.0 - 1.0);
    NORMAL = normalize(vec3(slope, 0.78) + mat3(VIEW_MATRIX) * vec3(0.0, 1.05, 0.0));
    ALBEDO = tint;
    EMISSION = heat * mix(vec3(1.,.126,.015),vec3(1.,.67,.25),smoothstep(.29,.87,tex.r)) * tex.r;
    ALPHA = density * contact * max(0.0, tex.r - erosion);
}
