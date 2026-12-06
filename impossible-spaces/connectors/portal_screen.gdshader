// Portal opening (B-01). Owner: B (Narmeen).
// Shows the portal camera's image at the same screen position, so the other
// room lines up with the view around the portal. Mono: both eyes get one image.
//
// style 0 (FRAME):  the whole quad is the opening.
// style 1 (MYSTIC): an oval opening inside a ring of spinning sparks.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix;

uniform sampler2D portal_tex : source_color, filter_linear, repeat_disable;
uniform int style = 0;
// 1 = show the other room in the opening, 0 = see-through (back side).
uniform float show_view = 1.0;
// Quad and opening size in metres (radii = half the opening).
uniform vec2 quad_size = vec2(1.0, 2.1);
uniform vec2 radii = vec2(0.5, 1.05);
uniform float ring_width = 0.2;
uniform vec4 ring_color : source_color = vec4(1.0, 0.45, 0.05, 1.0);
// 0 = closed, 1 = fully open (animated when the portal appears).
uniform float open_amount = 1.0;
// Blur of the other room, as a fraction of the screen width (0 = sharp).
// portal.gd sets it from your distance to the door: blurry from afar, sharp
// as you reach it. Only the other room is blurred, never the one you are in.
uniform float blur = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

// Smooth 1D noise that repeats every `period` units, so it wraps around the ring.
float ring_noise(float x, float period) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(hash(mod(i, period)), hash(mod(i + 1.0, period)), u);
}

// Centre plus two rings of 8 taps (17 samples): a cheap soft blur.
vec3 blurred(vec2 uv, vec2 r) {
	vec3 sum = texture(portal_tex, uv).rgb;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * TAU / 8.0;
		sum += texture(portal_tex, uv + vec2(cos(a), sin(a)) * r).rgb;
		float b = a + TAU / 16.0;
		sum += texture(portal_tex, uv + vec2(cos(b), sin(b)) * r * 0.5).rgb;
	}
	return sum / 17.0;
}

void fragment() {
	vec3 view;
	if (blur > 0.0005) {
		view = blurred(SCREEN_UV, vec2(blur, blur * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y));
	} else {
		view = texture(portal_tex, SCREEN_UV).rgb;
	}

	if (style == 0) {
		if (show_view < 0.5) {
			discard;
		}
		ALBEDO = view;
	} else {
		vec2 pos = (UV - 0.5) * quad_size;
		pos.y = -pos.y;
		vec2 r = max(radii * open_amount, vec2(0.001));
		float e = length(pos / r);                  // 1.0 on the opening's edge
		float turns = atan(pos.y, pos.x) / TAU + 0.5; // 0..1 around the ring
		float mean_r = 0.5 * (r.x + r.y);
		float d = (e - 1.0) * mean_r;                // metres past the edge

		// Two layers of streaks spinning in opposite directions, twisted outwards.
		float s1 = ring_noise(turns * 23.0 + TIME * 4.0 + d * 25.0, 23.0);
		float s2 = ring_noise(turns * 37.0 - TIME * 6.5 - d * 40.0, 37.0);
		float streaks = pow(max(s1, s2), 4.0);
		float flicker = 0.85 + 0.15 * sin(TIME * 23.0 + turns * 60.0);

		// Streaks live in a band from just inside the edge out to ring_width.
		float band = smoothstep(-0.03, 0.0, d)
			* (1.0 - smoothstep(0.0, ring_width * open_amount + 0.001, d));
		float core = exp(-abs(d) * 45.0);
		float ring = (core * 1.3 + streaks * band * 2.2) * flicker * smoothstep(0.0, 0.3, open_amount);
		vec3 hot = mix(ring_color.rgb, vec3(1.0, 0.92, 0.65), clamp(core * 0.8, 0.0, 1.0));
		float glow = clamp(ring, 0.0, 1.0);

		if (d < 0.0) {
			float inside = show_view > 0.5 ? 1.0 : 0.0;
			float alpha = max(inside, glow);
			if (alpha < 0.02) {
				discard;
			}
			ALBEDO = mix(view * inside, hot * 1.5, glow);
			ALPHA = alpha;
		} else {
			if (glow < 0.02) {
				discard;
			}
			ALBEDO = hot * (1.0 + ring);
			ALPHA = glow;
		}
	}
}
