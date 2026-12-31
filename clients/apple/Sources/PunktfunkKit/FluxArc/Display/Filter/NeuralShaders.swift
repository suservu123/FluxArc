#if os(macOS)

// MARK: - NeuralShaders
// Metal source of the filter: motion tracking, gathering and applying detail. Links: NeuralStage.swift.
enum NeuralShaders {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    constant bool hdr [[function_constant(0)]];
    constant bool fullChroma [[function_constant(1)]];
    constant bool wideOutput [[function_constant(2)]];

    constexpr sampler smooth(coord::normalized, address::clamp_to_edge, filter::linear, mip_filter::linear);
    constexpr sampler point(coord::normalized, address::clamp_to_edge, filter::nearest, mip_filter::nearest);

    struct Frame {
        float4 r0, r1, r2;
        float4 y0, y1, y2;
        float4 size;
        float4 blend;
        float4 control;
    };

    inline float2 at(uint2 p, uint2 size) { return (float2(p) + 0.5f) / float2(size); }

    // MARK: - Colour
    // Converts decoded planes to colour and brightness.
    inline float3 toRGB(float y, float2 c, constant Frame& f) {
        float3 v = float3(y, c);
        return float3(dot(f.r0.xyz, v) + f.r0.w, dot(f.r1.xyz, v) + f.r1.w, dot(f.r2.xyz, v) + f.r2.w);
    }

    constant float peakWhite = 5.0f;
    constant float cutShare = \(NeuralStage.cutShare);

    inline float3 proxy(float3 v) {
        if (!hdr) return saturate(v);
        float3 e = pow(saturate(v), 1.0f / 78.84375f);
        float3 nits = 10000.0f * pow(max(e - 0.8359375f, 0.0f) / (18.8515625f - 18.6875f * e), 1.0f / 0.1593017578125f);
        float3 x = nits / 203.0f;
        return pow(saturate(x * (1.0f + x / (peakWhite * peakWhite)) / (1.0f + x)), 1.0f / 2.2f);
    }

    inline float3 unproxy(float3 v) {
        if (!hdr) return saturate(v);
        float3 l = pow(saturate(v), 2.2f);
        float w = peakWhite * peakWhite;
        float3 x = 0.5f * w * ((l - 1.0f) + sqrt((1.0f - l) * (1.0f - l) + 4.0f * l / w));
        float3 p = pow(saturate(x * 203.0f / 10000.0f), 0.1593017578125f);
        return pow((0.8359375f + 18.8515625f * p) / (1.0f + 18.6875f * p), 78.84375f);
    }

    kernel void neuralLuma(texture2d<float> luma [[texture(0)]], texture2d<float, access::write> out [[texture(1)]],
                           constant Frame& f [[buffer(0)]], uint2 p [[thread_position_in_grid]]) {
        float2 v = at(p, uint2(out.get_width(), out.get_height())), d = 1.0f / f.size.xy;
        float y = 0.25f * (luma.sample(smooth, v + d * float2(-1, -1)).x + luma.sample(smooth, v + d * float2(1, -1)).x
                         + luma.sample(smooth, v + d * float2(-1, 1)).x + luma.sample(smooth, v + d * float2(1, 1)).x);
        float bright = saturate(y * f.r0.x + 0.5f * (f.r0.y + f.r0.z) + f.r0.w);
        out.write(float4(bright * 1.35f / (bright + 0.35f)), p);
    }

    struct Patch { float v[9]; };

    inline float2 spot(int i, float2 cell) { return float2(i % 3 - 1, i / 3 - 1) * cell; }

    inline Patch patch(texture2d<float> now, float2 v, int l) {
        float2 cell = (l == 0 ? 2.0f : 1.0f) / float2(now.get_width(l), now.get_height(l));
        Patch out;
        for (int i = 0; i < 9; ++i) out.v[i] = now.sample(smooth, v + spot(i, cell), level(float(l))).x;
        return out;
    }

    inline float mismatch(thread const Patch& now, texture2d<float> then, float2 v, float2 d, int l) {
        float2 cell = (l == 0 ? 2.0f : 1.0f) / float2(then.get_width(l), then.get_height(l));
        float sum = 0;
        for (int i = 0; i < 9; ++i) sum += abs(now.v[i] - then.sample(smooth, v + d + spot(i, cell), level(float(l))).x);
        return sum / 9.0f;
    }

    inline float squared(thread const Patch& now, texture2d<float> then, float2 v, float2 d) {
        float2 cell = 1.5f / float2(then.get_width(), then.get_height());
        float sum = 0;
        for (int i = 0; i < 9; ++i) { float e = now.v[i] - then.sample(smooth, v + d + spot(i, cell), level(0.0f)).x; sum += e * e; }
        return sum;
    }

    inline float2 settle(texture2d<float> now, texture2d<float> then, float2 v, float2 d) {
        float2 cell = 1.0f / float2(now.get_width(), now.get_height());
        Patch here;
        for (int i = 0; i < 9; ++i) here.v[i] = now.sample(smooth, v + spot(i, cell * 1.5f), level(0.0f)).x;
        for (int turn = 0; turn < 2; ++turn) {
            float2 h = cell * (turn == 0 ? 0.7f : 0.35f);
            float mid = squared(here, then, v, d);
            float2 down = float2(squared(here, then, v, d - float2(h.x, 0)), squared(here, then, v, d - float2(0, h.y)));
            float2 up = float2(squared(here, then, v, d + float2(h.x, 0)), squared(here, then, v, d + float2(0, h.y)));
            float2 bend = down + up - 2.0f * mid;
            float2 move = clamp(0.5f * (down - up) / max(bend, 1e-7f), -1.0f, 1.0f) * step(2e-5f, bend);
            float2 to = d + move * h;
            if (squared(here, then, v, to) <= mid) d = to;
        }
        return d;
    }
    // End: Colour

    // MARK: - Motion
    // Finds how the picture moved since the last frame.
    kernel void neuralMotion(texture2d<float> now [[texture(0)]], texture2d<float> then [[texture(1)]],
                             texture2d<float> last [[texture(2)]], texture2d<float, access::write> out [[texture(3)]],
                             uint2 p [[thread_position_in_grid]]) {
        float2 v = at(p, uint2(out.get_width(), out.get_height()));
        float2 best = 0;
        int top = int(now.get_num_mip_levels()) - 1;
        float cost = 0;
        for (int l = top; l >= 0; --l) {
            float2 cell = 1.0f / float2(now.get_width(l), now.get_height(l));
            float2 base = best;
            Patch here = patch(now, v, l);
            cost = mismatch(here, then, v, base, l) - 0.001f;
            int reach = l == top ? 2 : 1;
            for (int y = -reach; y <= reach; ++y) for (int x = -reach; x <= reach; ++x) {
                if (x == 0 && y == 0) continue;
                float2 d = base + float2(x, y) * cell;
                float c = mismatch(here, then, v, d, l) + 0.0015f * length(float2(x, y));
                if (c < cost) { cost = c; best = d; }
            }
            if (l == 2) {
                float2 guesses[3] = { 0, last.sample(smooth, v).xy, last.sample(smooth, v + last.sample(smooth, v).xy).xy };
                for (int i = 0; i < 3; ++i) {
                    float c = mismatch(here, then, v, guesses[i], l) - (i == 0 ? 0.002f : 0.0f);
                    if (c < cost) { cost = c; best = guesses[i]; }
                }
            }
        }
        float2 half_ = 0.5f / float2(now.get_width(), now.get_height());
        float2 base = best;
        Patch here = patch(now, v, 0);
        for (int i = 0; i < 4; ++i) {
            float2 d = base + half_ * float2(i == 0 ? 1 : i == 1 ? -1 : 0, i == 2 ? 1 : i == 3 ? -1 : 0);
            float c = mismatch(here, then, v, d, 0) + 0.0003f;
            if (c < cost) { cost = c; best = d; }
        }
        out.write(float4(settle(now, then, v, best), max(cost, 0.0f), 1), p);
    }

    kernel void neuralMedian(texture2d<float> in [[texture(0)]], texture2d<float, access::write> out [[texture(1)]],
                             uint2 p [[thread_position_in_grid]]) {
        int2 top = int2(in.get_width(), in.get_height()) - 1;
        float4 v[9];
        int n = 0;
        for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) v[n++] = in.read(uint2(clamp(int2(p) + int2(x, y), int2(0), top)));
        float least = INFINITY;
        float4 best = v[4];
        float2 aspect = float2(in.get_width(), in.get_height());
        for (int i = 0; i < 9; ++i) {
            float sum = i == 4 ? -0.02f : 0.0f;
            for (int j = 0; j < 9; ++j) sum += length((v[i].xy - v[j].xy) * aspect);
            if (sum < least) { least = sum; best = v[i]; }
        }
        out.write(best, p);
    }

    kernel void neuralTrack(texture2d<float> now [[texture(0)]], texture2d<float> captured [[texture(1)]],
                            texture2d<float> motion [[texture(2)]], texture2d<float> last [[texture(3)]],
                            texture2d<float, access::write> out [[texture(4)]], constant float4& scene [[buffer(0)]],
                            uint2 p [[thread_position_in_grid]]) {
        uint2 size = uint2(out.get_width(), out.get_height());
        float2 v = at(p, size), cell = 1.0f / float2(size);
        float2 best = 0;
        float cost = INFINITY;
        Patch here = patch(now, v, 0);
        const int2 around[5] = { int2(0), int2(1, 0), int2(-1, 0), int2(0, 1), int2(0, -1) };
        for (int i = 0; i < 5; ++i) {
            float2 m = motion.sample(point, v + float2(around[i]) * cell).xy;
            float2 d = m + last.sample(smooth, v + m).xy;
            float c = mismatch(here, captured, v, d, 0) + (i == 0 ? 0.0f : 0.001f);
            if (c < cost) { cost = c; best = d; }
        }
        float2 stay = last.sample(point, v).xy;
        float kept = mismatch(here, captured, v, stay, 0) + 0.001f;
        if (kept < cost) { cost = kept; best = stay; }
        for (int l = 1; l >= 0; --l) {
            float2 step = 1.0f / float2(now.get_width(l), now.get_height(l)) * (l == 0 ? 0.5f : 1.0f);
            float2 base = best;
            for (int i = 1; i < 5; ++i) {
                float2 d = base + float2(around[i]) * step;
                float c = mismatch(here, captured, v, d, 0) + 0.0006f;
                if (c < cost) { cost = c; best = d; }
            }
        }
        float2 far = 0;
        for (int i = 0; i < 8; ++i) {
            float2 side = float2(cos(float(i) * 0.7854f), sin(float(i) * 0.7854f)) * (i & 1 ? 2.0f : 4.0f) * cell;
            float2 m = motion.sample(smooth, v + side).xy;
            far += (m + last.sample(smooth, v + side + m).xy) * 0.125f;
        }
        float shared = mismatch(here, captured, v, far, 0);
        if (shared < cost + 0.0015f) { cost = shared; best = far; }
        float alive = scene.z > cutShare ? 0.0f : last.sample(point, v).w;
        out.write(float4(settle(now, captured, v, best), max(cost, 0.0f), alive), p);
    }
    // End: Motion

    // MARK: - Scene statistics
    // Still areas and scene cuts.
    kernel void neuralStill(texture2d<float, access::write> out [[texture(0)]], uint2 p [[thread_position_in_grid]]) {
        out.write(float4(0, 0, 0, 1), p);
    }

    kernel void neuralStats(texture2d<float> motion [[texture(0)]], texture2d<float> now [[texture(1)]],
                            device float* out [[buffer(0)]], uint p [[thread_position_in_grid]]) {
        float sum = 0, light = 0, lost = 0;
        for (int y = 0; y < 18; ++y) for (int x = 0; x < 32; ++x) {
            float2 v = (float2(x, y) + 0.5f) / float2(32, 18);
            float cost = motion.sample(point, v).z, bright = now.sample(smooth, v, level(4)).x;
            sum += cost; light += bright; lost += cost > 0.02f + 0.1f * bright ? 1.0f : 0.0f;
        }
        out[0] = sum / 576.0f; out[1] = light / 576.0f; out[2] = lost / 576.0f;
    }
    // End: Scene statistics

    // MARK: - Network input
    // Pictures the network reads, filled in by NeuralStage.swift.
    kernel void neuralCapture(texture2d<float> luma [[texture(0)]], texture2d<float> chroma [[texture(1)]],
                              texture2d<float, access::write> out [[texture(2)]], constant Frame& f [[buffer(0)]],
                              constant float4& region [[buffer(1)]], uint2 p [[thread_position_in_grid]]) {
        uint2 size = uint2(out.get_width(), out.get_height());
        float2 v = region.xy + at(p, size) * region.zw;
        float2 span = region.zw / float2(size);
        int n = clamp(int(ceil(span.x * f.size.x * 0.5f)), 1, 4);
        float3 sum = 0;
        for (int y = 0; y < n; ++y) for (int x = 0; x < n; ++x) {
            float2 s = v + ((float2(x, y) + 0.5f) / float(n) - 0.5f) * span;
            sum += toRGB(luma.sample(smooth, s).x, chroma.sample(smooth, s).xy, f);
        }
        out.write(float4(proxy(sum / float(n * n)), 1), p);
    }

    kernel void neuralDifference(texture2d<float> before [[texture(0)]], texture2d<float> after [[texture(1)]],
                                 texture2d<float, access::write> out [[texture(2)]], uint2 p [[thread_position_in_grid]]) {
        out.write(float4(after.read(p).rgb - before.read(p).rgb, 0), p);
    }

    inline float3 soft(float3 v, float limit) { return limit * tanh(v / limit); }

    inline float3 limited(float3 v, float limit) {
        float m = max3(abs(v.x), abs(v.y), abs(v.z));
        return m > 1e-5f ? v * (limit * tanh(m / limit) / m) : v;
    }

    struct Bake { float4 region, oldRegion, control; };

    inline float3 calm(float3 v, float person) {
        float light = dot(v, float3(0.2126f, 0.7152f, 0.0722f));
        return light + (v - light) * mix(0.35f, 0.8f, person);
    }
    // End: Network input

    // MARK: - Alignment
    // Lines the network result up with the frame it was made from.
    kernel void neuralBake(texture2d<float> difference [[texture(0)]], texture2d<float> color [[texture(1)]],
                           texture2d<float> oldResidual [[texture(2)]], texture2d<float> oldColor [[texture(3)]],
                           texture2d<float> track [[texture(4)]], texture2d<float, access::write> out [[texture(5)]],
                           constant Bake& b [[buffer(0)]],
                           uint2 p [[thread_position_in_grid]]) {
        uint2 size = uint2(out.get_width(), out.get_height());
        float2 u = at(p, size), v = b.region.xy + u * b.region.zw, cell = 1.0f / float2(size);
        float3 d = difference.read(p).rgb;
        float3 low = 0;
        for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x)
            low += difference.sample(smooth, u + float2(x, y) * cell * 8.0f, level(3.0f)).rgb * (x == 0 ? 2 : 1) * (y == 0 ? 2 : 1);
        low /= 16.0f;
        const float3 weights = float3(0.2126f, 0.7152f, 0.0722f);
        float light = dot(low, weights);
        float3 now = color.read(p).rgb;
        float person = b.region.z < 0.999f ? 1.0f : 0.5f;
        float3 around = now;
        for (int i = 0; i < 4; ++i) around += color.sample(smooth, u + cell * 6.0f * float2(i & 1 ? 1 : -1, i & 2 ? 1 : -1)).rgb;
        float warm = smoothstep(0.0f, 0.3f, (around.r - around.b));
        float3 tone = light + (low - light) * mix(0.5f, 0.75f, person * warm);
        tone = max(limited(tone * mix(1.0f, b.control.w, person), mix(0.16f, 0.4f, person)), -mix(0.3f, 0.6f, person * warm) * now);
        float3 fine = limited(calm(d - low, person) * (1.0f + b.control.x * person), 0.4f);
        float3 value = tone + fine;
        if (b.control.z > 0.5f) {
            float4 t = track.sample(smooth, v);
            float2 q = (v + t.xy - b.oldRegion.xy) / b.oldRegion.zw;
            if (all(q > cell) && all(q < 1.0f - cell)) {
                float seen = length(now - oldColor.sample(smooth, q).rgb) * 0.577f;
                float trust = (1.0f - smoothstep(0.02f, 0.09f, seen)) * (1.0f - smoothstep(0.02f, 0.07f, t.z));
                float3 lowest = value, highest = value;
                int2 top = int2(size) - 1;
                for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) {
                    float3 n = difference.read(uint2(clamp(int2(p) + int2(x, y), int2(0), top))).rgb;
                    float3 near = tone + calm(n - low, person) * (1.0f + b.control.x * person);
                    lowest = min(lowest, near); highest = max(highest, near);
                }
                float3 past = clamp(oldResidual.sample(smooth, q).rgb, lowest - 0.01f, highest + 0.01f);
                value = mix(value, past, trust * b.control.y * 0.8f);
            }
        }
        out.write(float4(value, person), p);
    }

    inline float3 align(texture2d<float> luma, float2 tint, texture2d<float> color, constant Frame& f,
                        float4 region, float2 v, float2 d, float2 h, int turns) {
        float s[4][4];
        for (int y = 0; y < 4; ++y) for (int x = 0; x < 4; ++x) {
            s[y][x] = dot(proxy(toRGB(luma.sample(smooth, v + (float2(x, y) - 1.5f) * h).x, tint, f)), float3(0.2126f, 0.7152f, 0.0722f));
        }
        float2 best = d, move = 0;
        float least = INFINITY;
        for (int turn = 0; turn < turns; ++turn) {
            float2 tried = d + move * h, pull = 0;
            float xx = 3e-4f, xy = 0, yy = 3e-4f, sum = 0;
            for (int y = 0; y < 3; ++y) for (int x = 0; x < 3; ++x) {
                float a = s[y][x], b = s[y][x + 1], c = s[y + 1][x], e = s[y + 1][x + 1];
                float2 g = 0.5f * float2(b + e - a - c, c + e - a - b);
                float2 q = (v + (float2(x, y) - 1.0f) * h + tried - region.xy) / region.zw;
                float off = 0.25f * (a + b + c + e) - dot(color.sample(smooth, q).rgb, float3(0.2126f, 0.7152f, 0.0722f));
                xx += g.x * g.x; xy += g.x * g.y; yy += g.y * g.y;
                pull += g * off; sum += off * off;
            }
            if (sum < least) { least = sum; best = tried; }
            float2 next = float2(yy * pull.x - xy * pull.y, xx * pull.y - xy * pull.x) / max(xx * yy - xy * xy, 1e-9f);
            move = clamp(move + next, -1.5f, 1.5f);
        }
        return float3(best, sqrt(least / 9.0f));
    }

    kernel void neuralSelect(texture2d<float> luma [[texture(0)]], texture2d<float> chroma [[texture(1)]],
                             texture2d<float> track [[texture(2)]], texture2d<float> color [[texture(3)]],
                             texture2d<float> motion [[texture(4)]], texture2d<float> last [[texture(5)]],
                             texture2d<float, access::write> out [[texture(6)]], constant Frame& f [[buffer(0)]],
                             constant float4* region [[buffer(1)]], uint2 p [[thread_position_in_grid]]) {
        uint2 size = uint2(out.get_width(), out.get_height());
        float2 v = at(p, size);
        float2 place = (v - region[0].xy) / region[0].zw;
        if (any(place < -0.1f) || any(place > 1.1f)) { out.write(float4(0), p); return; }
        float3 now = proxy(toRGB(luma.sample(smooth, v).x, chroma.sample(smooth, v).xy, f));
        float2 grid = float2(track.get_width(), track.get_height());
        float2 corner = (floor(v * grid - 0.5f) + 0.5f) / grid;
        float2 best = 0;
        float cost = INFINITY, fit = 0, loose = 0;
        for (int i = 0; i < 5 && cost > 0.03f; ++i) {
            float4 t = i == 0 ? track.sample(smooth, v) : track.sample(point, corner + float2((i - 1) & 1, (i - 1) >> 1) / grid);
            float2 q = (v + t.xy - region[0].xy) / region[0].zw;
            float e = length(now - color.sample(smooth, q).rgb) + (i == 0 ? 0.0f : 0.012f);
            if (e < cost) { cost = e; best = t.xy; fit = t.z; }
        }
        float2 cell = 1.0f / float2(color.get_width(), color.get_height());
        if (region[0].z < 0.999f && cost > 0.008f && cost < 0.3f) {
            float3 found = align(luma, chroma.sample(smooth, v).xy, color, f, region[0], v, best, max(1.5f / float2(size), 1.5f * region[0].zw * cell), int(region[1].w));
            best = found.xy; loose = found.z;
        }
        float2 q = (v + best - region[0].xy) / region[0].zw;
        float3 lowest = 1, highest = 0;
        for (int i = 0; i < 5; ++i) {
            float3 c = color.sample(smooth, q + cell * float2(i == 1 ? 1 : i == 2 ? -1 : 0, i == 3 ? 1 : i == 4 ? -1 : 0)).rgb;
            lowest = min(lowest, c); highest = max(highest, c);
        }
        float3 outside = max(max(lowest - now, now - highest), 0.0f);
        float margin = 0.02f + 0.05f * dot(now, float3(0.333f));
        float trust = 1.0f - smoothstep(margin, margin * 3.0f, max3(outside.x, outside.y, outside.z));
        trust *= 1.0f - smoothstep(0.04f, 0.09f, fit);
        trust *= 1.0f - smoothstep(margin * 0.7f, margin * 1.6f, loose);
        float2 centre = track.sample(smooth, v).xy;
        float tear = 0;
        for (int i = 0; i < 4; ++i) {
            float2 side = float2(i == 0 ? 1 : i == 1 ? -1 : 0, i == 2 ? 1 : i == 3 ? -1 : 0) * 1.5f / grid;
            float2 other = track.sample(smooth, v + side).xy;
            float3 there = abs(now - color.sample(smooth, (v + other - region[0].xy) / region[0].zw).rgb);
            float differs = smoothstep(margin * 0.7f, margin * 2.0f, max3(there.x, there.y, there.z));
            tear = max(tear, differs * length((other - centre) * float2(size)));
        }
        trust *= 1.0f - smoothstep(2.0f, 7.0f, tear);
        float alive = track.sample(point, v).w;
        trust *= alive;
        float2 inside = min(q, 1.0f - q);
        float2 open = select(float2(1), smoothstep(0.0f, region[1].x, inside), region[0].zw < 0.999f);
        open *= step(0.0f, inside);
        trust *= open.x * open.y;
        if (region[1].y > 0.5f && alive > 0.5f) {
            float2 m = motion.sample(smooth, v).xy;
            float past = last.sample(smooth, v + m).z;
            trust = mix(past, trust, trust < past ? 0.7f : region[1].z);
        }
        out.write(float4(best, trust, open.x * open.y), p);
    }

    inline float3 cubic(texture2d<float> t, float2 u) {
        float2 size = float2(t.get_width(), t.get_height());
        float2 s = u * size, c = floor(s - 0.5f) + 0.5f, f = s - c;
        float2 w0 = f * (-0.5f + f * (1.0f - 0.5f * f)), w1 = 1.0f + f * f * (-2.5f + 1.5f * f);
        float2 w2 = f * (0.5f + f * (2.0f - 1.5f * f)), w3 = f * f * (-0.5f + 0.5f * f);
        float2 w = w1 + w2, a = (c - 1.0f) / size, m = (c + w2 / w) / size, b = (c + 2.0f) / size;
        float4 sum = float4(t.sample(smooth, m).rgb, 1) * w.x * w.y
            + float4(t.sample(smooth, float2(m.x, a.y)).rgb, 1) * w.x * w0.y
            + float4(t.sample(smooth, float2(m.x, b.y)).rgb, 1) * w.x * w3.y
            + float4(t.sample(smooth, float2(a.x, m.y)).rgb, 1) * w0.x * w.y
            + float4(t.sample(smooth, float2(b.x, m.y)).rgb, 1) * w3.x * w.y;
        return sum.rgb / sum.a;
    }
    // End: Alignment

    // MARK: - Accumulation
    // Keeps added detail over several frames.
    kernel void neuralGather(array<texture2d<float>, 3> residual [[texture(0)]], array<texture2d<float>, 3> pick [[texture(3)]],
                             texture2d<float> motion [[texture(6)]], texture2d<float> last [[texture(7)]],
                             texture2d<float, access::write> out [[texture(8)]], constant Frame& f [[buffer(0)]],
                             constant float4* layers [[buffer(1)]], constant float4& scene [[buffer(2)]], uint2 p [[thread_position_in_grid]]) {
        float2 v = at(p, uint2(out.get_width(), out.get_height()));
        float4 m = motion.sample(smooth, v), next = 0;
        float bare = 1.0f;
        for (int i = 1; i < 3; ++i) bare *= 1.0f - saturate(layers[3][i] * 4.0f) * pick[i].read(p).w;
        for (int i = 0; i < 3; ++i) {
            float share = layers[3][i];
            if (share < 0.002f) continue;
            float4 chosen = pick[i].read(p);
            float2 texel = 1.0f / float2(out.get_width(), out.get_height());
            float even = chosen.z * 2.0f;
            for (int k = 0; k < 8; ++k) {
                float2 ring = float2(cos(float(k) * 0.7854f), sin(float(k) * 0.7854f)) * (k & 1 ? 5.0f : 10.0f);
                even += pick[i].sample(smooth, v + ring * texel).z;
            }
            share *= even * 0.1f * smoothstep(0.0f, 0.25f, chosen.z) * (i == 0 ? bare : 1.0f);
            if (share < 0.002f) continue;
            float3 value = cubic(residual[i], (v + chosen.xy - layers[i].xy) / layers[i].zw);
            float3 lowest = INFINITY, highest = -INFINITY;
            int2 edge = int2(out.get_width(), out.get_height()) - 1;
            for (int k = 0; k < 4; ++k) {
                float2 near = pick[i].read(uint2(clamp(int2(p) + int2(k == 0 ? 2 : k == 1 ? -2 : 0, k == 2 ? 2 : k == 3 ? -2 : 0), int2(0), edge))).xy;
                float3 other = residual[i].sample(smooth, (v + near - layers[i].xy) / layers[i].zw).rgb;
                lowest = min(lowest, other); highest = max(highest, other);
            }
            value = clamp(value, lowest - 0.03f, highest + 0.03f);
            next = mix(next, float4(value, 1), share);
        }
        float trust = next.a;
        float2 from = v + m.xy;
        bool known = f.blend.z > 0.5f && scene.z <= cutShare && all(from > 0.0f) && all(from < 1.0f);
        if (known) {
            float4 past = last.sample(smooth, from);
            if (past.a + trust < 0.002f) { out.write(float4(0), p); return; }
            past.rgb = cubic(last, from);
            float speed = past.a - trust > 0.15f ? max(f.blend.y, 0.45f) : f.blend.y;
            next = mix(past, next, mix(speed, 1.0f, smoothstep(0.04f, 0.1f, m.z)));
        }
        out.write(next, p);
    }
    // End: Accumulation

    // MARK: - Apply
    // Adds the detail to the newest frame.
    kernel void neuralApply(texture2d<float> luma [[texture(0)]], texture2d<float> chroma [[texture(1)]],
                            texture2d<float> gathered [[texture(2)]], texture2d<float, access::write> outLuma [[texture(3)]],
                            texture2d<float, access::write> outChroma [[texture(4)]],
                            constant Frame& f [[buffer(0)]], uint2 p [[thread_position_in_grid]]) {
        uint n = fullChroma ? 1 : 2;
        float2 v = (float2(p) + 0.5f) * float(n) / f.size.xy;
        float2 c = chroma.read(p).xy;
        bool idle = gathered.sample(smooth, v).a * f.control.x < 0.004f;
        float3 total = 0;
        for (uint i = 0; i < n * n; ++i) {
            uint2 q = p * n + uint2(i % n, i / n);
            float y = luma.read(q).x;
            if (idle) { outLuma.write(float4(y), q); continue; }
            float3 r = cubic(gathered, (float2(q) + 0.5f) / f.size.xy) * f.control.x;
            float3 rgb = toRGB(y, c, f);
            float room = 0.015f + 0.5f * dot(proxy(rgb), float3(0.2126f, 0.7152f, 0.0722f));
            float shade = dot(r, float3(0.2126f, 0.7152f, 0.0722f)), bright = dot(proxy(rgb), float3(0.2126f, 0.7152f, 0.0722f));
            float skin = smoothstep(0.15f, 0.45f, (rgb.r - rgb.b) / max(max3(rgb.r, rgb.g, rgb.b), 0.02f));
            float vivid = 1.0f - min(rgb.r, min(rgb.g, rgb.b)) / max(max3(rgb.r, rgb.g, rgb.b), 0.02f);
            float3 plain = proxy(rgb) * shade / max(bright, 0.02f), tint = r - plain;
            float pink = tint.r - tint.g, most = 0.05f * bright;
            tint *= pink > most ? (most + 0.15f * (pink - most)) / pink : 1.0f;
            r = plain + tint * (1.0f - smoothstep(0.7f, 0.95f, vivid));
            r *= min(1.0f, bright * mix(0.22f, 0.45f, skin) / max(-shade, 1e-4f));
            r *= min(1.0f, room / max(max3(abs(r.x), abs(r.y), abs(r.z)), 1e-4f));
            float3 change = hdr ? unproxy(proxy(rgb) + r) - saturate(rgb) : saturate(rgb + r) - saturate(rgb);
            total += change;
            float value = y + dot(f.y0.xyz, change);
            if (!wideOutput) {
                float noise = fract(52.9829189f * fract(dot(float2(q), float2(0.06711056f, 0.00583715f)))) - 0.5f;
                value += noise / 255.0f * saturate(length(change) * 255.0f);
            }
            outLuma.write(float4(value), q);
        }
        total /= float(n * n);
        outChroma.write(float4(c.x + dot(f.y1.xyz, total), c.y + dot(f.y2.xyz, total), 0, 0), p);
    }
    // End: Apply
    """
}
// End: NeuralShaders
#endif
