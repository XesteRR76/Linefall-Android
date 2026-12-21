// Native GDExtension port of LinefallPress for Android (arm64-v8a / x86_64) and Linux x86_64.
// Reconstructed from Linefall's GDScript reference paths in accordance with
// Cryptopiy Attribution License 1.0 (Cryptopiy — https://www.youtube.com/@cryptopiy_).

#include "gdextension_interface.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace {

constexpr int32_t TILE_SIDE = 80;
constexpr int32_t TILE_WIDTH = 1601;
constexpr float TILE_UNIT = 2.5f;

constexpr int32_t ARRAY_VERTEX = 0;
constexpr int32_t ARRAY_NORMAL = 1;
constexpr int32_t ARRAY_COLOR = 3;
constexpr int32_t ARRAY_INDEX = 12;

struct Vec3 {
    float x, y, z;
};

struct Color4 {
    float r, g, b, a;
};

struct Opaque8 {
    alignas(8) uint8_t data[16];
};

struct Opaque16 {
    alignas(16) uint8_t data[24];
};

struct OpaqueVar {
    alignas(8) uint8_t data[32];
};

struct Api {
    GDExtensionClassLibraryPtr library = nullptr;

    GDExtensionInterfaceClassdbRegisterExtensionClass6 classdb_register_class6 = nullptr;
    GDExtensionInterfaceClassdbUnregisterExtensionClass classdb_unregister_class = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClassMethod classdb_register_method = nullptr;
    GDExtensionInterfaceStringNameNewWithLatin1Chars string_name_new = nullptr;
    GDExtensionInterfaceStringNewWithLatin1Chars string_new = nullptr;
    GDExtensionInterfaceVariantGetType variant_get_type = nullptr;
    GDExtensionInterfaceVariantDestroy variant_destroy = nullptr;
    GDExtensionInterfaceVariantGetPtrDestructor variant_get_ptr_destructor = nullptr;
    GDExtensionInterfaceGetVariantToTypeConstructor get_variant_to_type = nullptr;
    GDExtensionInterfaceGetVariantFromTypeConstructor get_variant_from_type = nullptr;
    GDExtensionInterfaceVariantGetPtrBuiltinMethod variant_get_ptr_builtin_method = nullptr;

    GDExtensionInterfaceArrayOperatorIndex array_index = nullptr;
    GDExtensionInterfacePackedVector3ArrayOperatorIndex pv3_index = nullptr;
    GDExtensionInterfacePackedVector3ArrayOperatorIndexConst pv3_index_const = nullptr;
    GDExtensionInterfacePackedColorArrayOperatorIndex pcol_index = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndex pi32_index = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndexConst pi32_index_const = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst pf32_index_const = nullptr;

    GDExtensionPtrDestructor dtor_string = nullptr;
    GDExtensionPtrDestructor dtor_string_name = nullptr;
    GDExtensionPtrDestructor dtor_array = nullptr;
    GDExtensionPtrDestructor dtor_pi32 = nullptr;
    GDExtensionPtrDestructor dtor_pf32 = nullptr;
    GDExtensionPtrDestructor dtor_pv3 = nullptr;
    GDExtensionPtrDestructor dtor_pcol = nullptr;

    GDExtensionTypeFromVariantConstructorFunc to_array = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pi32 = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pf32 = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pv3 = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pcol = nullptr;

    GDExtensionVariantFromTypeConstructorFunc from_int = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_pv3 = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_pcol = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_pi32 = nullptr;

    GDExtensionPtrBuiltInMethod arr_size = nullptr;
    GDExtensionPtrBuiltInMethod arr_is_read_only = nullptr;
    GDExtensionPtrBuiltInMethod pi32_size = nullptr;
    GDExtensionPtrBuiltInMethod pf32_size = nullptr;
    GDExtensionPtrBuiltInMethod pv3_size = nullptr;
    GDExtensionPtrBuiltInMethod pcol_size = nullptr;
} g;

inline int64_t call_size(GDExtensionPtrBuiltInMethod fn, GDExtensionConstTypePtr obj) {
    int64_t out = 0;
    fn(const_cast<GDExtensionTypePtr>(obj), nullptr, &out, 0);
    return out;
}

inline bool call_is_read_only(GDExtensionPtrBuiltInMethod fn, GDExtensionConstTypePtr obj) {
    GDExtensionBool out = 0;
    fn(const_cast<GDExtensionTypePtr>(obj), nullptr, &out, 0);
    return out != 0;
}

inline void set_int_return(GDExtensionVariantPtr r_ret, int64_t val) {
    g.from_int(r_ret, &val);
}

inline void replace_slot(GDExtensionVariantPtr slot, GDExtensionVariantFromTypeConstructorFunc from_fn, GDExtensionTypePtr obj) {
    g.variant_destroy(slot);
    from_fn(slot, obj);
}

inline float clampf(float v, float lo, float hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

inline float smoothstepf(float e0, float e1, float x) {
    float t = clampf((x - e0) / (e1 - e0), 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}

inline float lerpf(float a, float b, float t) {
    return a + (b - a) * t;
}

inline Vec3 warp_pt(Vec3 v, const float *b, float size_y) {
    float dx0 = v.x - b[0];
    float dy0 = v.y - b[1];
    float dz0 = v.z - b[2];
    float dist = std::sqrt(dx0 * dx0 + dy0 * dy0 + dz0 * dz0);
    float r = b[6];
    float depth = b[7];
    float fade = clampf(1.0f - dist / r, 0.0f, 1.0f);
    if (fade <= 0.0f) return v;
    float crease = std::sin(v.x * 12.41f + v.y * 7.93f + v.z * 10.73f) * 0.071f +
                   std::sin(v.z * 18.6f - v.x * 7.92f) * 0.112f;
    float dirx = b[3], diry = b[4], dirz = b[5];
    float s = depth * fade;
    float k = s * (1.0f + crease);
    float dvx = dirx * k;
    float dvy = diry * k + (std::fabs(dirz) * 0.295f + 0.127f + crease * 1.76f) * s;
    float dvz = dirz * k;
    if (v.y > size_y * 0.71f) {
        dvy -= s * 0.535f;
    }
    return {v.x + dvx, v.y + dvy, v.z + dvz};
}

inline Vec3 brace_pt(Vec3 v, Vec3 p, Vec3 eye) {
    float from_eye = std::fabs(v.z - eye.z);
    if (from_eye > 0.967f || v.y < eye.y - 0.441f) return p;
    float cage = (1.0f - smoothstepf(0.336f, 0.967f, from_eye)) *
                 smoothstepf(eye.y - 0.441f, eye.y - 0.134f, v.y);
    float dx = p.x - v.x, dy = p.y - v.y, dz = p.z - v.z;
    float len2 = dx * dx + dy * dy + dz * dz;
    float spring = 1.0f / std::sqrt(1.0f + len2 * 512.0f);
    float t = lerpf(1.0f, spring, cage);
    return {v.x + dx * t, v.y + dy * t, v.z + dz * t};
}

inline Vec3 shrink_pt(Vec3 p, Vec3 dims) {
    float at = std::fabs(p.z) / dims.z * 2.0f;
    float height = smoothstepf(dims.y * 0.506f, dims.y, p.y);
    float end = smoothstepf(0.45f, 0.97f, at);
    p.y += end * (0.099f + 0.046f * std::sin(9.0f * p.x + 4.01f * p.z)) -
           height * dims.y * (0.213f + 0.061f * std::cos(6.0f * p.z + 2.0f * p.x));
    p.x = p.x * (1.0f - end * 0.178f) + height * 0.073f * std::sin(p.z * 8.42f);
    p.z *= 1.0f - 0.133f * end;
    return p;
}

void method_stamp(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *p_args,
                  GDExtensionInt p_arg_count, GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (r_err) r_err->error = GDEXTENSION_CALL_OK;
    if (p_arg_count != 2 ||
        g.variant_get_type(p_args[0]) != GDEXTENSION_VARIANT_TYPE_ARRAY ||
        g.variant_get_type(p_args[1]) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY) {
        set_int_return(r_ret, -1);
        return;
    }

    Opaque8 data_arr{};
    Opaque16 params{};
    g.to_array(&data_arr, const_cast<GDExtensionVariantPtr>(p_args[0]));
    g.to_pf32(&params, const_cast<GDExtensionVariantPtr>(p_args[1]));

    int64_t plen = call_size(g.pf32_size, &params);
    if (call_is_read_only(g.arr_is_read_only, &data_arr) ||
        call_size(g.arr_size, &data_arr) <= ARRAY_INDEX ||
        plen < 12 || ((plen - 12) % 8) != 0) {
        g.dtor_pf32(&params);
        g.dtor_array(&data_arr);
        set_int_return(r_ret, -1);
        return;
    }

    GDExtensionVariantPtr v_slot = g.array_index(&data_arr, ARRAY_VERTEX);
    GDExtensionVariantPtr n_slot = g.array_index(&data_arr, ARRAY_NORMAL);
    GDExtensionVariantPtr c_slot = g.array_index(&data_arr, ARRAY_COLOR);
    GDExtensionVariantPtr ix_slot = g.array_index(&data_arr, ARRAY_INDEX);

    if (g.variant_get_type(v_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY ||
        g.variant_get_type(n_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY) {
        g.dtor_pf32(&params);
        g.dtor_array(&data_arr);
        set_int_return(r_ret, -1);
        return;
    }

    const float *pf = g.pf32_index_const(&params, 0);
    Vec3 pivot{pf[0], pf[1], pf[2]};
    Vec3 eye{pf[3], pf[4], pf[5]};
    Vec3 dims{pf[6], pf[7], pf[8]};
    bool remains = pf[9] != 0.0f;
    bool painted = pf[10] != 0.0f;
    bool brace = pf[11] != 0.0f;
    int64_t nbends = (plen - 12) / 8;

    Opaque16 verts{};
    Opaque16 before_n{};
    g.to_pv3(&verts, v_slot);
    g.to_pv3(&before_n, n_slot);

    int64_t vc = call_size(g.pv3_size, &verts);
    if (vc <= 0 || call_size(g.pv3_size, &before_n) != vc) {
        g.dtor_pv3(&before_n);
        g.dtor_pv3(&verts);
        g.dtor_pf32(&params);
        g.dtor_array(&data_arr);
        set_int_return(r_ret, -1);
        return;
    }

    bool has_colors = painted && g.variant_get_type(c_slot) == GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY;
    Opaque16 colors{};
    Color4 *c_ptr = nullptr;
    if (has_colors) {
        g.to_pcol(&colors, c_slot);
        if (call_size(g.pcol_size, &colors) != vc) {
            g.dtor_pcol(&colors);
            has_colors = false;
        } else {
            c_ptr = static_cast<Color4 *>(g.pcol_index(&colors, 0));
        }
    }

    Vec3 *v_ptr = static_cast<Vec3 *>(g.pv3_index(&verts, 0));
    int64_t state = 0;

    for (int64_t j = 0; j < vc; ++j) {
        Vec3 orig{v_ptr[j].x + pivot.x, v_ptr[j].y + pivot.y, v_ptr[j].z + pivot.z};
        Vec3 p = orig;
        for (int64_t k = 0; k < nbends; ++k) {
            p = warp_pt(p, pf + 12 + k * 8, dims.y);
        }
        if (remains) {
            p = shrink_pt(p, dims);
        } else if (brace && (p.x != orig.x || p.y != orig.y || p.z != orig.z)) {
            p = brace_pt(orig, p, eye);
        }
        float dx = p.x - orig.x, dy = p.y - orig.y, dz = p.z - orig.z;
        if (dx != 0.0f || dy != 0.0f || dz != 0.0f) {
            v_ptr[j] = {p.x - pivot.x, p.y - pivot.y, p.z - pivot.z};
            if (state == 0) state = 1;
        }
        if (has_colors) {
            float wear = smoothstepf(0.002f, 0.156f, std::sqrt(dx * dx + dy * dy + dz * dz));
            c_ptr[j] = {wear, 1.0f, 1.0f, 1.0f};
            if (wear > 0.018f) state = 2;
        }
    }

    if (state > 0) {
        std::vector<Vec3> acc(static_cast<size_t>(vc), {0.0f, 0.0f, 0.0f});
        bool has_ix = g.variant_get_type(ix_slot) == GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY;
        Opaque16 ix{};
        int64_t ixc = 0;
        const int32_t *ix_ptr = nullptr;
        if (has_ix) {
            g.to_pi32(&ix, ix_slot);
            ixc = call_size(g.pi32_size, &ix);
            if (ixc > 0) ix_ptr = g.pi32_index_const(&ix, 0);
        }
        int64_t total = (ixc > 0) ? ixc : vc;
        for (int64_t j = 0; j + 2 < total; j += 3) {
            int32_t a = (ixc > 0) ? ix_ptr[j] : static_cast<int32_t>(j);
            int32_t b = (ixc > 0) ? ix_ptr[j + 1] : static_cast<int32_t>(j + 1);
            int32_t c = (ixc > 0) ? ix_ptr[j + 2] : static_cast<int32_t>(j + 2);
            if (a < 0 || a >= vc || b < 0 || b >= vc || c < 0 || c >= vc) continue;
            Vec3 va = v_ptr[a], vb = v_ptr[b], vc_ = v_ptr[c];
            float e1x = vc_.x - va.x, e1y = vc_.y - va.y, e1z = vc_.z - va.z;
            float e2x = vb.x - va.x, e2y = vb.y - va.y, e2z = vb.z - va.z;
            float nx = e1y * e2z - e1z * e2y;
            float ny = e1z * e2x - e1x * e2z;
            float nz = e1x * e2y - e1y * e2x;
            acc[a].x += nx; acc[a].y += ny; acc[a].z += nz;
            acc[b].x += nx; acc[b].y += ny; acc[b].z += nz;
            acc[c].x += nx; acc[c].y += ny; acc[c].z += nz;
        }
        if (has_ix) g.dtor_pi32(&ix);

        const Vec3 *bn_ptr = static_cast<const Vec3 *>(g.pv3_index_const(&before_n, 0));
        Opaque16 out_n{};
        g.to_pv3(&out_n, n_slot);
        Vec3 *on_ptr = static_cast<Vec3 *>(g.pv3_index(&out_n, 0));
        for (int64_t j = 0; j < vc; ++j) {
            Vec3 cur = acc[static_cast<size_t>(j)];
            float q = cur.x * cur.x + cur.y * cur.y + cur.z * cur.z;
            if (q <= 1.6e-9f) {
                on_ptr[j] = bn_ptr[j];
                continue;
            }
            float inv = 1.0f / std::sqrt(q);
            Vec3 clean{cur.x * inv, cur.y * inv, cur.z * inv};
            if (q < 1.96e-8f) {
                float t = smoothstepf(0.16f, 1.96f, q * 1e8f);
                Vec3 prev = bn_ptr[j];
                Vec3 mix{lerpf(prev.x, clean.x, t), lerpf(prev.y, clean.y, t), lerpf(prev.z, clean.z, t)};
                float m2 = mix.x * mix.x + mix.y * mix.y + mix.z * mix.z;
                if (m2 > 1e-10f) {
                    float minv = 1.0f / std::sqrt(m2);
                    clean = {mix.x * minv, mix.y * minv, mix.z * minv};
                } else {
                    clean = prev;
                }
            }
            on_ptr[j] = clean;
        }
        replace_slot(v_slot, g.from_pv3, &verts);
        replace_slot(n_slot, g.from_pv3, &out_n);
        g.dtor_pv3(&out_n);
        if (state == 2 && has_colors) {
            replace_slot(c_slot, g.from_pcol, &colors);
        }
    }

    if (has_colors) g.dtor_pcol(&colors);
    g.dtor_pv3(&before_n);
    g.dtor_pv3(&verts);
    g.dtor_pf32(&params);
    g.dtor_array(&data_arr);
    set_int_return(r_ret, state);
}

inline float sample_relief(const float *relief, int32_t ix, int32_t iz) {
    if (ix < 0) ix = 0;
    else if (ix >= TILE_WIDTH) ix = TILE_WIDTH - 1;
    if (iz < 0) iz = 0;
    else if (iz >= TILE_WIDTH) iz = TILE_WIDTH - 1;
    return relief[ix + iz * TILE_WIDTH];
}

void method_tile(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *p_args,
                 GDExtensionInt p_arg_count, GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (r_err) r_err->error = GDEXTENSION_CALL_OK;
    if (p_arg_count != 2 ||
        g.variant_get_type(p_args[0]) != GDEXTENSION_VARIANT_TYPE_ARRAY ||
        g.variant_get_type(p_args[1]) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY) {
        set_int_return(r_ret, -1);
        return;
    }

    Opaque8 block{};
    Opaque16 relief{};
    g.to_array(&block, const_cast<GDExtensionVariantPtr>(p_args[0]));
    g.to_pf32(&relief, const_cast<GDExtensionVariantPtr>(p_args[1]));

    if (call_is_read_only(g.arr_is_read_only, &block) ||
        call_size(g.arr_size, &block) < 3 ||
        call_size(g.pf32_size, &relief) < static_cast<int64_t>(TILE_WIDTH) * TILE_WIDTH) {
        g.dtor_pf32(&relief);
        g.dtor_array(&block);
        set_int_return(r_ret, -1);
        return;
    }

    GDExtensionVariantPtr v_slot = g.array_index(&block, 0);
    GDExtensionVariantPtr n_slot = g.array_index(&block, 1);
    GDExtensionVariantPtr meta_slot = g.array_index(&block, 2);

    if (g.variant_get_type(v_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY ||
        g.variant_get_type(n_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY ||
        g.variant_get_type(meta_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY) {
        g.dtor_pf32(&relief);
        g.dtor_array(&block);
        set_int_return(r_ret, -1);
        return;
    }

    Opaque16 meta{};
    g.to_pi32(&meta, meta_slot);
    if (call_size(g.pi32_size, &meta) < 3) {
        g.dtor_pi32(&meta);
        g.dtor_pf32(&relief);
        g.dtor_array(&block);
        set_int_return(r_ret, -1);
        return;
    }
    const int32_t *mp = g.pi32_index_const(&meta, 0);
    int32_t kx = mp[0], ky = mp[1], stride = mp[2];
    g.dtor_pi32(&meta);

    if (stride <= 0 || (TILE_SIDE % stride) != 0) {
        g.dtor_pf32(&relief);
        g.dtor_array(&block);
        set_int_return(r_ret, -1);
        return;
    }

    int32_t count = TILE_SIDE / stride + 1;
    int32_t total = count * count + 8 * (count - 1);

    Opaque16 verts{};
    Opaque16 norms{};
    g.to_pv3(&verts, v_slot);
    g.to_pv3(&norms, n_slot);
    if (call_size(g.pv3_size, &verts) != total || call_size(g.pv3_size, &norms) != total) {
        g.dtor_pv3(&norms);
        g.dtor_pv3(&verts);
        g.dtor_pf32(&relief);
        g.dtor_array(&block);
        set_int_return(r_ret, -1);
        return;
    }

    // Trigger COW detach safely on both arrays independently (caller passes [blank, blank, ...]).
    Vec3 *vp = static_cast<Vec3 *>(g.pv3_index(&verts, 0));
    Vec3 *np = static_cast<Vec3 *>(g.pv3_index(&norms, 0));
    const float *rp = g.pf32_index_const(&relief, 0);

    for (int32_t j = 0; j < count; ++j) {
        int32_t z = ky * TILE_SIDE + j * stride;
        for (int32_t i = 0; i < count; ++i) {
            int32_t x = kx * TILE_SIDE + i * stride;
            int32_t t = i + j * count;
            vp[t] = {static_cast<float>(i * stride) * TILE_UNIT, sample_relief(rp, x, z), static_cast<float>(j * stride) * TILE_UNIT};
            float nx = sample_relief(rp, x - 1, z) - sample_relief(rp, x + 1, z);
            float ny = TILE_UNIT * 2.0f;
            float nz = sample_relief(rp, x, z - 1) - sample_relief(rp, x, z + 1);
            float inv = 1.0f / std::sqrt(nx * nx + ny * ny + nz * nz);
            np[t] = {nx * inv, ny * inv, nz * inv};
        }
    }

    int32_t edge_len = 4 * (count - 1);
    std::vector<int32_t> edge(static_cast<size_t>(edge_len));
    int32_t p = 0;
    for (int32_t i = 0; i < count - 1; ++i) edge[p++] = i;
    for (int32_t i = 0; i < count - 1; ++i) edge[p++] = (i + 1) * count - 1;
    for (int32_t i = 0; i < count - 1; ++i) edge[p++] = count * count - 1 - i;
    for (int32_t i = 0; i < count - 1; ++i) edge[p++] = (count - 1 - i) * count;

    int32_t out_i = count * count;
    for (int32_t i = 0; i < edge_len; ++i) {
        int32_t a = edge[i];
        int32_t b = edge[(i + 1) % edge_len];
        vp[out_i] = {vp[a].x, vp[a].y - 22.0f, vp[a].z};
        vp[out_i + 1] = {vp[b].x, vp[b].y - 22.0f, vp[b].z};
        np[out_i] = np[a];
        np[out_i + 1] = np[b];
        out_i += 2;
    }

    replace_slot(v_slot, g.from_pv3, &verts);
    replace_slot(n_slot, g.from_pv3, &norms);

    g.dtor_pv3(&norms);
    g.dtor_pv3(&verts);
    g.dtor_pf32(&relief);
    g.dtor_array(&block);
    set_int_return(r_ret, total);
}

void method_collect(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *p_args,
                    GDExtensionInt p_arg_count, GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (r_err) r_err->error = GDEXTENSION_CALL_OK;
    if (p_arg_count != 2 ||
        g.variant_get_type(p_args[0]) != GDEXTENSION_VARIANT_TYPE_ARRAY ||
        g.variant_get_type(p_args[1]) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY) {
        set_int_return(r_ret, -1);
        return;
    }

    Opaque8 query{};
    Opaque16 bounds{};
    g.to_array(&query, const_cast<GDExtensionVariantPtr>(p_args[0]));
    g.to_pf32(&bounds, const_cast<GDExtensionVariantPtr>(p_args[1]));

    int64_t blen = call_size(g.pf32_size, &bounds);
    if (call_is_read_only(g.arr_is_read_only, &query) ||
        call_size(g.arr_size, &query) < 2 ||
        (blen % 5) != 0) {
        g.dtor_pf32(&bounds);
        g.dtor_array(&query);
        set_int_return(r_ret, -1);
        return;
    }

    GDExtensionVariantPtr q_slot = g.array_index(&query, 0);
    GDExtensionVariantPtr id_slot = g.array_index(&query, 1);
    if (g.variant_get_type(q_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY ||
        g.variant_get_type(id_slot) != GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY) {
        g.dtor_pf32(&bounds);
        g.dtor_array(&query);
        set_int_return(r_ret, -1);
        return;
    }

    Opaque16 qp{};
    Opaque16 ids{};
    g.to_pf32(&qp, q_slot);
    g.to_pi32(&ids, id_slot);

    int64_t items = blen / 5;
    if (call_size(g.pf32_size, &qp) < 3 || call_size(g.pi32_size, &ids) < items) {
        g.dtor_pi32(&ids);
        g.dtor_pf32(&qp);
        g.dtor_pf32(&bounds);
        g.dtor_array(&query);
        set_int_return(r_ret, -1);
        return;
    }

    const float *q = g.pf32_index_const(&qp, 0);
    float px = q[0], py = q[1], radius = q[2];
    const float *bp = (items > 0) ? g.pf32_index_const(&bounds, 0) : nullptr;
    int32_t *out = (items > 0) ? g.pi32_index(&ids, 0) : nullptr;

    int32_t found = 0;
    for (int64_t i = 0; i < items; ++i) {
        const float *b = bp + i * 5;
        float dx = b[0] - px;
        float dy = b[1] - py;
        float sq = dx * dx + dy * dy;
        float far = b[2] * radius + b[3];
        float col = b[4];
        if (sq < col * col || sq <= far * far) {
            out[found++] = static_cast<int32_t>(i);
        }
    }

    replace_slot(id_slot, g.from_pi32, &ids);
    g.dtor_pi32(&ids);
    g.dtor_pf32(&qp);
    g.dtor_pf32(&bounds);
    g.dtor_array(&query);
    set_int_return(r_ret, found);
}

void register_static_2arg(GDExtensionConstStringNamePtr cls_name, const char *method_name,
                          const char *arg0, GDExtensionVariantType t0,
                          const char *arg1, GDExtensionVariantType t1,
                          GDExtensionClassMethodCall call_fn) {
    Opaque8 mname{}, a0n{}, a1n{}, empty_sn{};
    Opaque8 hint0{}, hint1{}, hintr{};
    g.string_name_new(&mname, method_name, 0);
    g.string_name_new(&a0n, arg0, 0);
    g.string_name_new(&a1n, arg1, 0);
    g.string_name_new(&empty_sn, "", 0);
    g.string_new(&hint0, "");
    g.string_new(&hint1, "");
    g.string_new(&hintr, "");

    GDExtensionPropertyInfo ret_info{};
    ret_info.type = GDEXTENSION_VARIANT_TYPE_INT;
    ret_info.name = &empty_sn;
    ret_info.class_name = &empty_sn;
    ret_info.hint = 0;
    ret_info.hint_string = &hintr;
    ret_info.usage = 6; // PROPERTY_USAGE_DEFAULT

    GDExtensionPropertyInfo args_info[2]{};
    args_info[0].type = t0;
    args_info[0].name = &a0n;
    args_info[0].class_name = &empty_sn;
    args_info[0].hint = 0;
    args_info[0].hint_string = &hint0;
    args_info[0].usage = 6;

    args_info[1].type = t1;
    args_info[1].name = &a1n;
    args_info[1].class_name = &empty_sn;
    args_info[1].hint = 0;
    args_info[1].hint_string = &hint1;
    args_info[1].usage = 6;

    GDExtensionClassMethodArgumentMetadata args_meta[2]{
        GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
        GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE
    };

    GDExtensionClassMethodInfo info{};
    info.name = &mname;
    info.method_userdata = nullptr;
    info.call_func = call_fn;
    info.ptrcall_func = nullptr;
    info.method_flags = GDEXTENSION_METHOD_FLAG_STATIC;
    info.has_return_value = 1;
    info.return_value_info = &ret_info;
    info.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    info.argument_count = 2;
    info.arguments_info = args_info;
    info.arguments_metadata = args_meta;
    info.default_argument_count = 0;
    info.default_arguments = nullptr;

    g.classdb_register_method(g.library, cls_name, &info);

    g.dtor_string(&hintr);
    g.dtor_string(&hint1);
    g.dtor_string(&hint0);
    g.dtor_string_name(&empty_sn);
    g.dtor_string_name(&a1n);
    g.dtor_string_name(&a0n);
    g.dtor_string_name(&mname);
}

void free_instance(void *, GDExtensionClassInstancePtr) {}

void initialize_level(void *, GDExtensionInitializationLevel p_level) {
    if (p_level != GDEXTENSION_INITIALIZATION_SCENE) return;

    Opaque8 cls_name{}, parent_name{};
    g.string_name_new(&cls_name, "LinefallPress", 0);
    g.string_name_new(&parent_name, "RefCounted", 0);

    GDExtensionClassCreationInfo6 ci{};
    ci.is_virtual = 0;
    ci.is_abstract = 1;
    ci.is_exposed = 1;
    ci.is_runtime = 0;
    ci.free_instance_func = free_instance;

    g.classdb_register_class6(g.library, &cls_name, &parent_name, &ci);

    register_static_2arg(&cls_name, "stamp",
                         "surface", GDEXTENSION_VARIANT_TYPE_ARRAY,
                         "folds", GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
                         method_stamp);
    register_static_2arg(&cls_name, "tile",
                         "buffers", GDEXTENSION_VARIANT_TYPE_ARRAY,
                         "heights", GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
                         method_tile);
    register_static_2arg(&cls_name, "collect",
                         "query", GDEXTENSION_VARIANT_TYPE_ARRAY,
                         "plots", GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
                         method_collect);

    g.dtor_string_name(&parent_name);
    g.dtor_string_name(&cls_name);
}

void deinitialize_level(void *, GDExtensionInitializationLevel p_level) {
    if (p_level != GDEXTENSION_INITIALIZATION_SCENE) return;
    Opaque8 cls_name{};
    g.string_name_new(&cls_name, "LinefallPress", 0);
    g.classdb_unregister_class(g.library, &cls_name);
    g.dtor_string_name(&cls_name);
}

} // namespace

extern "C" GDExtensionBool linefall_press_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization) {

    g.library = p_library;
    g.classdb_register_class6 = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClass6>(p_get_proc_address("classdb_register_extension_class6"));
    g.classdb_unregister_class = reinterpret_cast<GDExtensionInterfaceClassdbUnregisterExtensionClass>(p_get_proc_address("classdb_unregister_extension_class"));
    g.classdb_register_method = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>(p_get_proc_address("classdb_register_extension_class_method"));
    g.string_name_new = reinterpret_cast<GDExtensionInterfaceStringNameNewWithLatin1Chars>(p_get_proc_address("string_name_new_with_latin1_chars"));
    g.string_new = reinterpret_cast<GDExtensionInterfaceStringNewWithLatin1Chars>(p_get_proc_address("string_new_with_latin1_chars"));
    g.variant_get_type = reinterpret_cast<GDExtensionInterfaceVariantGetType>(p_get_proc_address("variant_get_type"));
    g.variant_destroy = reinterpret_cast<GDExtensionInterfaceVariantDestroy>(p_get_proc_address("variant_destroy"));
    g.variant_get_ptr_destructor = reinterpret_cast<GDExtensionInterfaceVariantGetPtrDestructor>(p_get_proc_address("variant_get_ptr_destructor"));
    g.get_variant_to_type = reinterpret_cast<GDExtensionInterfaceGetVariantToTypeConstructor>(p_get_proc_address("get_variant_to_type_constructor"));
    g.get_variant_from_type = reinterpret_cast<GDExtensionInterfaceGetVariantFromTypeConstructor>(p_get_proc_address("get_variant_from_type_constructor"));
    g.variant_get_ptr_builtin_method = reinterpret_cast<GDExtensionInterfaceVariantGetPtrBuiltinMethod>(p_get_proc_address("variant_get_ptr_builtin_method"));

    g.array_index = reinterpret_cast<GDExtensionInterfaceArrayOperatorIndex>(p_get_proc_address("array_operator_index"));
    g.pv3_index = reinterpret_cast<GDExtensionInterfacePackedVector3ArrayOperatorIndex>(p_get_proc_address("packed_vector3_array_operator_index"));
    g.pv3_index_const = reinterpret_cast<GDExtensionInterfacePackedVector3ArrayOperatorIndexConst>(p_get_proc_address("packed_vector3_array_operator_index_const"));
    g.pcol_index = reinterpret_cast<GDExtensionInterfacePackedColorArrayOperatorIndex>(p_get_proc_address("packed_color_array_operator_index"));
    g.pi32_index = reinterpret_cast<GDExtensionInterfacePackedInt32ArrayOperatorIndex>(p_get_proc_address("packed_int32_array_operator_index"));
    g.pi32_index_const = reinterpret_cast<GDExtensionInterfacePackedInt32ArrayOperatorIndexConst>(p_get_proc_address("packed_int32_array_operator_index_const"));
    g.pf32_index_const = reinterpret_cast<GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst>(p_get_proc_address("packed_float32_array_operator_index_const"));

    if (!g.classdb_register_class6 || !g.classdb_register_method || !g.string_name_new || !g.string_new) {
        return 0;
    }

    g.dtor_string = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_STRING);
    g.dtor_string_name = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    g.dtor_array = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_ARRAY);
    g.dtor_pi32 = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    g.dtor_pf32 = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    g.dtor_pv3 = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY);
    g.dtor_pcol = g.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY);

    g.to_array = g.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_ARRAY);
    g.to_pi32 = g.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    g.to_pf32 = g.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    g.to_pv3 = g.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY);
    g.to_pcol = g.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY);

    g.from_int = g.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_INT);
    g.from_pv3 = g.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY);
    g.from_pcol = g.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY);
    g.from_pi32 = g.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);

    Opaque8 sn_size{}, sn_ro{};
    g.string_name_new(&sn_size, "size", 0);
    g.string_name_new(&sn_ro, "is_read_only", 0);

    constexpr GDExtensionInt HASH_SIZE = 3173160232;
    constexpr GDExtensionInt HASH_RO = 3918633141;

    g.arr_size = g.variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_ARRAY, &sn_size, HASH_SIZE);
    g.arr_is_read_only = g.variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_ARRAY, &sn_ro, HASH_RO);
    g.pi32_size = g.variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, &sn_size, HASH_SIZE);
    g.pf32_size = g.variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, &sn_size, HASH_SIZE);
    g.pv3_size = g.variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY, &sn_size, HASH_SIZE);
    g.pcol_size = g.variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY, &sn_size, HASH_SIZE);

    g.dtor_string_name(&sn_ro);
    g.dtor_string_name(&sn_size);

    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    r_initialization->userdata = nullptr;
    r_initialization->initialize = initialize_level;
    r_initialization->deinitialize = deinitialize_level;
    return 1;
}
