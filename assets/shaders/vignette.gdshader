shader_type canvas_item;

uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.4;
uniform float vignette_size : hint_range(0.0, 2.0) = 0.8;
uniform float grain_amount : hint_range(0.0, 0.5) = 0.08;
uniform float grain_size : hint_range(1.0, 16.0) = 2.0;

// Simple hash function for noise
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Pixelated/grainy noise (static, no animation)
float grain_noise(vec2 screen_uv, vec2 screen_size) {
	vec2 pixel_uv = floor(screen_uv * screen_size / grain_size) * grain_size / screen_size;
	return hash(pixel_uv) * 2.0 - 1.0;
}

void fragment() {
	vec2 screen_size = vec2(1.0) / SCREEN_PIXEL_SIZE;
	float aspect = screen_size.x / screen_size.y;
	vec2 centered = (SCREEN_UV - vec2(0.5)) * vec2(aspect, 1.0);
	float dist = length(centered);
	
	// Create vignette
	float vignette = smoothstep(vignette_size, vignette_size - 0.5, dist);
	vignette = 1.0 - ((1.0 - vignette) * vignette_intensity);
	
	// Add static grainy noise
	float grain = grain_noise(SCREEN_UV, screen_size) * grain_amount;
	
	// Combine vignette and grain
	float final_darkness = vignette + grain;
	final_darkness = clamp(final_darkness, 0.0, 1.0);
	
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - final_darkness);
}
