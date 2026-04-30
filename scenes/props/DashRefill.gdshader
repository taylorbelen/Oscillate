shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(1.0, 0.5, 0.0, 1.0);
uniform float radius : hint_range(0.0, 20.0) = 5.0;
uniform float intensity : hint_range(0.0, 10.0) = 1.0;

void fragment() {
    vec4 col = texture(TEXTURE, UV);
    float alpha = 0.0;
    float total_weight = 0.0;
    
    // Increase this number (e.g., to 16.0) for even more smoothness
    float quality = 8.0; 

    // Circular sampling for smooth blur
    for(float i = 0.0; i < 1.0; i += 1.0 / quality) {
        for(float j = 0.0; j < 1.0; j += 1.0 / quality) {
            float angle = i * 6.283185; // TAU
            vec2 offset = vec2(cos(angle), sin(angle)) * j * radius * TEXTURE_PIXEL_SIZE;
            alpha += texture(TEXTURE, UV + offset).a;
            total_weight += 1.0;
        }
    }
    
    alpha /= total_weight;
    
    // Apply intensity and blend
    vec3 final_glow = glow_color.rgb * alpha * intensity;
    
    // Display original sprite over the glow
    vec4 final_color = mix(vec4(final_glow, alpha * glow_color.a), col, col.a);
    COLOR = final_color;
}