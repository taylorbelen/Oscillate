shader_type canvas_item;

uniform float glitch_strength : hint_range(0.0, 1.0) = 0.5;
uniform float glitch_speed : hint_range(0.0, 10.0) = 2.0;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

// Random function
float random(vec2 st) {
    return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

void fragment() {
    vec2 uv = SCREEN_UV;
    
    // Create glitch trigger (occasional glitches)
    float glitch_time = floor(TIME * glitch_speed);
    float glitch_trigger = step(0.95, random(vec2(glitch_time)));
    
    if (glitch_trigger > 0.0) {
        // Horizontal displacement
        float line = floor(uv.y * 100.0);
        float displacement = (random(vec2(line, glitch_time)) - 0.5) * glitch_strength * 0.1;
        uv.x += displacement;
        
        // RGB split
        vec4 r = texture(screen_texture, uv + vec2(0.005 * glitch_strength, 0.0));
        vec4 g = texture(screen_texture, uv);
        vec4 b = texture(screen_texture, uv - vec2(0.005 * glitch_strength, 0.0));
        
        COLOR = vec4(r.r, g.g, b.b, 1.0);
    } else {
        COLOR = texture(screen_texture, uv);
    }
    
    // Subtle noise overlay
    float noise = random(uv + TIME) * 0.03;
    COLOR.rgb += noise;
}
