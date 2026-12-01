#include "csunset_kernels.h"

#include <string.h>

#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif

/// One pixel, the definition: per channel (c * a + d * (255 - a) + 127) / 255, the result opaque; coverage 0 leaves the pixel alone.
static inline uint32_t blend_pixel(uint32_t below, uint32_t alpha, uint32_t r, uint32_t g, uint32_t b) {
    uint32_t inverse = 255 - alpha;
    uint32_t red = (r * alpha + (below & 0xFF) * inverse + 127) / 255;
    uint32_t green = (g * alpha + ((below >> 8) & 0xFF) * inverse + 127) / 255;
    uint32_t blue = (b * alpha + ((below >> 16) & 0xFF) * inverse + 127) / 255;
    return 0xFF000000u | (blue << 16) | (green << 8) | red;
}

void sunset_blend_coverage_scalar(uint32_t *destination, const uint8_t *coverage, size_t count, uint32_t color) {
    uint32_t r = color & 0xFF, g = (color >> 8) & 0xFF, b = (color >> 16) & 0xFF;
    for (size_t i = 0; i < count; i++) {
        uint32_t alpha = coverage[i];
        if (alpha != 0) destination[i] = blend_pixel(destination[i], alpha, r, g, b);
    }
}

#if defined(__ARM_NEON)
/// Exact `(x + 127) / 255` for all `x = c * a + d * (255 - a)` in `0...65025` (verified exhaustively across all
/// 256^3 = 16,777,216 `(c, d, a)` triples): `t = x + 128; (t + (t >> 8)) >> 8` compiles to 3 NEON ops (`add`,
/// `usra`, `shrn`) instead of 4.
static inline uint8x8_t div255_u8x8(uint16x8_t x) {
    uint16x8_t t = vaddq_u16(x, vdupq_n_u16(128));
    return vshrn_n_u16(vsraq_n_u16(t, t, 8), 8);
}

/// Blends 16 pixels of one channel using widening multiply-accumulate (`umull`/`umlal`).
static inline uint8x16_t blend16_channel(
    uint8x16_t c, uint8x16_t d, uint8x16_t alpha, uint8x16_t inverse
) {
    uint16x8_t lo = vmlal_u8(vmull_u8(vget_low_u8(c), vget_low_u8(alpha)), vget_low_u8(d), vget_low_u8(inverse));
    uint16x8_t hi = vmlal_high_u8(vmull_high_u8(c, alpha), d, inverse);
    return vcombine_u8(div255_u8x8(lo), div255_u8x8(hi));
}

/// Sixteen pixels at once: full 128-bit `vld4q_u8` / `vst4q_u8` RGBA deinterleaving.
static inline void blend16(
    uint32_t *destination, uint8x16_t alpha, uint8x16_t cr, uint8x16_t cg, uint8x16_t cb, uint8x16_t v255
) {
    uint8x16x4_t pixel = vld4q_u8((const uint8_t *)destination);
    uint8x16_t inverse = vsubq_u8(v255, alpha);
    uint8x16x4_t out;
    out.val[0] = blend16_channel(cr, pixel.val[0], alpha, inverse);
    out.val[1] = blend16_channel(cg, pixel.val[1], alpha, inverse);
    out.val[2] = blend16_channel(cb, pixel.val[2], alpha, inverse);
    // Coverage 0 gives back the destination channel exactly ((d * 255 + 127) / 255 = d), and the destination is opaque.
    out.val[3] = v255;
    vst4q_u8((uint8_t *)destination, out);
}

/// Eight pixels: the 8...15-pixel step and the padded 1...7-pixel tail.
static inline void blend8(
    uint32_t *destination, uint8x8_t alpha, uint8x8_t cr, uint8x8_t cg, uint8x8_t cb, uint8x8_t v255
) {
    uint8x8x4_t pixel = vld4_u8((const uint8_t *)destination);
    uint8x8_t inverse = vsub_u8(v255, alpha);
    uint8x8x4_t out;
    out.val[0] = div255_u8x8(vmlal_u8(vmull_u8(cr, alpha), pixel.val[0], inverse));
    out.val[1] = div255_u8x8(vmlal_u8(vmull_u8(cg, alpha), pixel.val[1], inverse));
    out.val[2] = div255_u8x8(vmlal_u8(vmull_u8(cb, alpha), pixel.val[2], inverse));
    out.val[3] = v255;
    vst4_u8((uint8_t *)destination, out);
}

void sunset_blend_coverage(uint32_t *destination, const uint8_t *coverage, size_t count, uint32_t color) {
    uint8x16_t cr16 = vdupq_n_u8((uint8_t)(color & 0xFF));
    uint8x16_t cg16 = vdupq_n_u8((uint8_t)((color >> 8) & 0xFF));
    uint8x16_t cb16 = vdupq_n_u8((uint8_t)((color >> 16) & 0xFF));
    uint8x16_t v255 = vdupq_n_u8(255);
    uint32x4_t solid_color = vdupq_n_u32(0xFF000000u | (color & 0x00FFFFFFu));

    size_t i = 0;
    for (; i + 16 <= count; i += 16) {
        // GPR word-level check avoids the 6-cycle NEON-to-GPR `umaxv`/`uminv` stall on Apple Silicon.
        uint64_t a0, a1;
        memcpy(&a0, coverage + i, sizeof(a0));
        memcpy(&a1, coverage + i + 8, sizeof(a1));
        if ((a0 | a1) == 0) continue;
        if ((a0 & a1) == ~0ULL) {
            vst1q_u32(destination + i, solid_color);
            vst1q_u32(destination + i + 4, solid_color);
            vst1q_u32(destination + i + 8, solid_color);
            vst1q_u32(destination + i + 12, solid_color);
            continue;
        }
        blend16(destination + i, vld1q_u8(coverage + i), cr16, cg16, cb16, v255);
    }

    uint8x8_t cr = vget_low_u8(cr16);
    uint8x8_t cg = vget_low_u8(cg16);
    uint8x8_t cb = vget_low_u8(cb16);
    uint8x8_t v255_8 = vget_low_u8(v255);

    if (i + 8 <= count) {
        uint64_t a0;
        memcpy(&a0, coverage + i, sizeof(a0));
        if (a0 == ~0ULL) {
            vst1q_u32(destination + i, solid_color);
            vst1q_u32(destination + i + 4, solid_color);
        } else if (a0 != 0) {
            blend8(destination + i, vld1_u8(coverage + i), cr, cg, cb, v255_8);
        }
        i += 8;
    }

    size_t rest = count - i;
    if (rest != 0) {
        uint8_t padded_coverage[8] = {0, 0, 0, 0, 0, 0, 0, 0};
        uint32_t padded[8] = {
            0xFF000000u, 0xFF000000u, 0xFF000000u, 0xFF000000u,
            0xFF000000u, 0xFF000000u, 0xFF000000u, 0xFF000000u
        };
        for (size_t k = 0; k < rest; k++) {
            padded_coverage[k] = coverage[i + k];
            padded[k] = destination[i + k];
        }
        uint64_t a0;
        memcpy(&a0, padded_coverage, sizeof(a0));
        if (a0 != 0) {
            blend8(padded, vld1_u8(padded_coverage), cr, cg, cb, v255_8);
            for (size_t k = 0; k < rest; k++) destination[i + k] = padded[k];
        }
    }
}
#else
void sunset_blend_coverage(uint32_t *destination, const uint8_t *coverage, size_t count, uint32_t color) {
    sunset_blend_coverage_scalar(destination, coverage, count, color);
}
#endif
