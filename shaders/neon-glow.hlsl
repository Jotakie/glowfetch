// glowfetch neon bloom + liquid glass for Windows Terminal
// Makes every character on screen glow (tight halo + wide soft bloom) and gives the
// translucent acrylic window a liquid-glass finish: a curved specular sheen, a bright
// rim along the edges and a hint of chromatic refraction on the glow.
// Windows Terminal reloads this file live when you save it, so tweak away.

Texture2D shaderTexture;
SamplerState samplerState;

cbuffer PixelShaderSettings {
    float  Time;
    float  Scale;
    float2 Resolution;
    float4 Background;
};

#define HALO_RADIUS     2.5     // tight glow, in device pixels (scaled with DPI)
#define HALO_STRENGTH   0.85
#define BLOOM_RADIUS    9.0     // wide soft bloom
#define BLOOM_STRENGTH  0.55
#define SCANLINES       0.07    // 0 = off
#define VIGNETTE        0.10    // 0 = off
#define GLASS_SHEEN     0.10    // curved specular highlight across the top-left (0 = off)
#define GLASS_RIM       0.16    // light caught by the window edges (0 = off)
#define GLASS_REFRACT   1.5     // chromatic split of the glow, in pixels (0 = off)

static const float GOLDEN = 2.39996323;

float3 glowRing(float2 uv, float2 px, float radius, int taps)
{
    float3 acc = 0;
    float  wsum = 0;
    [unroll] for (int i = 0; i < taps; i++) {
        float r = sqrt((i + 0.5) / taps) * radius;
        float a = i * GOLDEN;
        float2 o = float2(cos(a), sin(a)) * r * px;
        float3 s = shaderTexture.SampleLevel(samplerState, uv + o, 0).rgb;
        s = max(s - Background.rgb, 0);            // only things brighter than the background glow
        float w = exp(-(r * r) / (radius * radius * 0.6));
        acc += s * w;
        wsum += w;
    }
    return acc / max(wsum, 1e-4);
}

float4 main(float4 pos : SV_POSITION, float2 tex : TEXCOORD) : SV_TARGET
{
    float4 base = shaderTexture.Sample(samplerState, tex);
    float2 px = Scale / Resolution;

    float3 halo  = glowRing(tex, px, HALO_RADIUS * 2.0, 16);
    float3 bloom = glowRing(tex, px, BLOOM_RADIUS * 2.0, 28);

    // refraction: red and blue of the wide bloom are sampled slightly apart, like light through glass
    float2 dir = (tex - 0.5) * GLASS_REFRACT * px;
    bloom.r = glowRing(tex + dir, px, BLOOM_RADIUS * 2.0, 12).r;
    bloom.b = glowRing(tex - dir, px, BLOOM_RADIUS * 2.0, 12).b;

    float3 col = base.rgb + halo * HALO_STRENGTH + bloom * BLOOM_STRENGTH;

    // scanlines (one dark band every 2 device pixels * scale)
    float sl = 0.5 + 0.5 * cos(pos.y * 3.14159265 / max(Scale, 1.0));
    col *= 1.0 - SCANLINES * sl;

    // vignette
    float2 c = tex - 0.5;
    col *= 1.0 - VIGNETTE * dot(c, c) * 2.0;

    // liquid glass: a curved sheen band and an edge rim (added as light, alpha follows it)
    float2 q = tex * float2(Resolution.x / Resolution.y, 1.0);
    float band = q.x * 0.35 + q.y - 0.18 - 0.06 * sin(q.x * 3.0 + Time * 0.15);
    float sheen = GLASS_SHEEN * smoothstep(0.22, 0.0, abs(band)) * (1.0 - tex.y);
    float2 e = min(tex, 1.0 - tex) * Resolution / Scale;           // distance to nearest edge, in pixels
    float rim = GLASS_RIM * (exp(-e.y / 3.0) * 1.0 + exp(-e.x / 3.0) * 0.6) * (1.2 - tex.y);
    float glass = sheen + rim;
    col += glass;

    // soft tone-map so stacked glow does not clip to flat white
    col = col / (1.0 + max(col - 1.0, 0) * 0.6);

    return float4(saturate(col), saturate(base.a + glass));
}
