#[compute]
#version 450
// BC7 (BPTC) mode 6: one line of 16 colours per 4 x 4 block, 7 + 1 bit endpoints. Exact on flat paint, smooth on
// anti-aliased edges. A quarter of the memory of RGBA8. Used once per paint job by common/bc7_encoder.gd.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0, std430) restrict readonly buffer Src { uint px[]; } src;
layout(set = 0, binding = 1, std430) restrict writeonly buffer Dst { uvec4 block[]; } dst;
layout(push_constant, std430) uniform P { uvec2 size; uvec2 pad; } p;

const float W[16] = float[](0., 4., 9., 13., 17., 21., 26., 30., 34., 38., 43., 47., 51., 55., 60., 64.);

uvec4 bits = uvec4(0u);
uint at = 0u;

void put(uint v, uint n) {
	uint i = at >> 5, s = at & 31u;
	bits[i] |= v << s;
	if (s + n > 32u) {
		bits[i + 1u] |= v >> (32u - s);
	}
	at += n;
}

// 7 bits a channel plus one shared low bit: the low bit that fits the three channels best. w = the low bit.
uvec4 quantise(vec3 c) {
	uvec3 q0 = uvec3(clamp(round(c * .5), 0., 127.)), q1 = uvec3(clamp(round((c - 1.) * .5), 0., 127.));
	vec3 e0 = vec3(q0 * 2u) - c, e1 = vec3(q1 * 2u + 1u) - c;
	return dot(e0, e0) <= dot(e1, e1) ? uvec4(q0, 0u) : uvec4(q1, 1u);
}

void main() {
	uvec2 blocks = (p.size + 3u) / 4u, b = gl_GlobalInvocationID.xy;
	if (any(greaterThanEqual(b, blocks))) {
		return;
	}
	vec3 c[16];
	vec3 mean = vec3(0.);
	for (uint i = 0u; i < 16u; i++) {
		uvec2 t = min(b * 4u + uvec2(i & 3u, i >> 2), p.size - 1u);
		uint v = src.px[t.y * p.size.x + t.x];
		c[i] = vec3(float(v & 255u), float((v >> 8) & 255u), float((v >> 16) & 255u));
		mean += c[i] / 16.;
	}
	vec3 xx = vec3(0.), xy = vec3(0.); // covariance: xx yy zz, xy xz yz
	for (uint i = 0u; i < 16u; i++) {
		vec3 d = c[i] - mean;
		xx += d * d;
		xy += vec3(d.x * d.y, d.x * d.z, d.y * d.z);
	}
	vec3 axis = vec3(xx.x + xy.x + xy.y, xx.y + xy.x + xy.z, xx.z + xy.y + xy.z) + vec3(1e-4, 2e-4, 3e-4);
	if (dot(axis, axis) < 1e-3 * dot(xx, xx)) {
		axis = xx; // red against blue: the sum of the rows cancels
	}
	for (int k = 0; k < 6; k++) {
		axis = vec3(dot(axis, vec3(xx.x, xy.x, xy.y)), dot(axis, vec3(xy.x, xx.y, xy.z)), dot(axis, vec3(xy.y, xy.z, xx.z)));
		float m = max(max(abs(axis.x), abs(axis.y)), abs(axis.z));
		axis = m > 0. ? axis / m : vec3(1.);
	}
	axis = normalize(axis);
	float lo = 1e9, hi = -1e9;
	for (uint i = 0u; i < 16u; i++) {
		float t = dot(c[i] - mean, axis);
		lo = min(lo, t);
		hi = max(hi, t);
	}
	uvec4 e0 = quantise(clamp(mean + axis * lo, 0., 255.)), e1 = quantise(clamp(mean + axis * hi, 0., 255.));
	vec3 a = vec3(e0.xyz * 2u + e0.w), z = vec3(e1.xyz * 2u + e1.w);
	uint idx[16];
	for (uint i = 0u; i < 16u; i++) {
		float best = 1e9;
		for (uint k = 0u; k < 16u; k++) {
			vec3 d = floor((a * (64. - W[k]) + z * W[k] + 32.) / 64.) - c[i];
			float e = dot(d, d);
			if (e < best) {
				best = e;
				idx[i] = k;
			}
		}
	}
	if (idx[0] > 7u) { // the first index has only three bits: turn the line round
		uvec4 t = e0;
		e0 = e1;
		e1 = t;
		for (uint i = 0u; i < 16u; i++) {
			idx[i] = 15u - idx[i];
		}
	}
	put(64u, 7u);
	for (int k = 0; k < 3; k++) {
		put(e0[k], 7u);
		put(e1[k], 7u);
	}
	put(127u, 7u);
	put(127u, 7u);
	put(e0.w, 1u);
	put(e1.w, 1u);
	put(idx[0], 3u);
	for (uint i = 1u; i < 16u; i++) {
		put(idx[i], 4u);
	}
	dst.block[b.y * blocks.x + b.x] = bits;
}
