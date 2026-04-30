shader_type canvas_item;

uniform float scanline_count : hint_range(100.0, 1000.0) = 400.0;
uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.15;
uniform float scanline_speed : hint_range(0.0, 2.0) = 0.5;
uniform float scan_brightness : hint_range(0.0, 1.0) = 0.1;

void fragment() {
    vec2 screen_uv = SCREEN_UV;
    
    // Moving scanlines
    float scanline = sin((screen_uv.y + TIME * scanline_speed) * scanline_count * 3.14159);
    scanline = scanline * 0.5 + 0.5;
    
    // Apply scanline effect
    float darken = 1.0 - (scanline * scanline_intensity);
    
    // Occasional bright scan line
    float bright_scan = smoothstep(0.98, 1.0, scanline) * scan_brightness;
    
    COLOR = vec4(vec3(bright_scan), darken);
}
