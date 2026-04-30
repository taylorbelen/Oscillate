shader_type canvas_item;

uniform float glow_intensity : hint_range(0.0, 3.0) = 1.5;
uniform vec4 glow_color : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.3;
uniform float time_scale : hint_range(0.0, 5.0) = 1.0;

// Glitch parameters
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.3;
uniform float glitch_speed : hint_range(0.0, 10.0) = 2.0;

// Random function
float random(vec2 st) {
    return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

void fragment() {
    vec2 uv = UV;
    
    // Create glitch trigger (occasional glitches)
    float glitch_time = floor(TIME * glitch_speed);
    float glitch_trigger = step(0.92, random(vec2(glitch_time, 0.5)));
    
    // Apply glitch displacement
    if (glitch_trigger > 0.0) {
        float line = floor(uv.y * 20.0);
        float displacement = (random(vec2(line, glitch_time)) - 0.5) * glitch_strength * 0.05;
        uv.x += displacement;
        
        // RGB split for extra glitch
        vec4 r = texture(TEXTURE, uv + vec2(0.01 * glitch_strength, 0.0));
        vec4 g = texture(TEXTURE, uv);
        vec4 b = texture(TEXTURE, uv - vec2(0.01 * glitch_strength, 0.0));
        
        vec4 tex_color = vec4(r.r, g.g, b.b, g.a);
        
        // Pulsing glow effect
        float pulse = sin(TIME * time_scale) * 0.5 + 0.5;
        float current_intensity = glow_intensity * (1.0 + pulse * pulse_amount);
        vec4 glow = glow_color * tex_color.a * current_intensity;
        
        COLOR = tex_color + glow;
        COLOR.a = tex_color.a;
    } else {
        // Normal rendering with glow
        vec4 tex_color = texture(TEXTURE, uv);
        
        float pulse = sin(TIME * time_scale) * 0.5 + 0.5;
        float current_intensity = glow_intensity * (1.0 + pulse * pulse_amount);
        vec4 glow = glow_color * tex_color.a * current_intensity;
        
        COLOR = tex_color + glow;
        COLOR.a = tex_color.a;
    }
}
