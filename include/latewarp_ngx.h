/* SPDX-License-Identifier: MIT
 *
 * latewarp_ngx.h - interface description for NVIDIA Reflex 2 Frame Warp ("Latewarp") as an NGX feature.
 *
 * This file contains no NVIDIA code and is not derived from NVIDIA headers. It was written from what two
 * open-source integrations pass to the runtime:
 *   - skuza-oss/vodka, crates/larp-gpu/src/framewarp.rs (v0.6.0)
 *   - chasmlol/reflex2-warp-lab and chasmlol/reflex2-framewarp-reshade (src/latewarp.h)
 * Names and value types are the ones those projects use against nvngx_latewarp.dll v310.7.0.0. NVIDIA has not
 * published this interface: a newer runtime may change it. Nothing here is endorsed by NVIDIA.
 *
 * What you still need, and must get yourself (none of it is in this repository):
 *   - nvngx_latewarp.dll, the Frame Warp runtime. It ships with THE FINALS. It is NOT part of the NVIDIA
 *     driver or of the public NGX/DLSS SDK.
 *   - NGX itself (the driver's _nvngx.dll, or NVIDIA's public NGX SDK) to create and evaluate the feature.
 *
 * This header does not call NGX. You give it five small functions that set values on your NGX parameter
 * object (LatewarpParamOps), so it works with the NGX SDK's NVSDK_NGX_Parameter_Set* functions or with any
 * other binding, in C or through FFI.
 *
 * Order of calls, Direct3D 12:
 *   1. Initialise NGX with the folder holding nvngx_latewarp.dll in its feature search paths.
 *   2. Allocate an NGX parameter object.
 *   3. latewarp_set_create_params(), then NGX CreateFeature with LATEWARP_NGX_FEATURE_ID on a command list.
 *      Create it again when the output size changes (release the old one with the GPU idle).
 *   4. Each frame, right before present: latewarp_set_eval_params(), then NGX EvaluateFeature on a command
 *      list. NGX replaces the descriptor heaps bound on that list: set yours again afterwards.
 */
#ifndef LATEWARP_NGX_H
#define LATEWARP_NGX_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* NGX feature id of Frame Warp (listed as a reserved id, 15, in NGX's public feature enumeration). */
#define LATEWARP_NGX_FEATURE_ID 15

/* File name NGX looks for. */
#define LATEWARP_RUNTIME_DLL "nvngx_latewarp.dll"

/* ---- Parameter names ---------------------------------------------------------------------------------- */

/* Unsigned 32-bit. Set before CreateFeature. */
#define LATEWARP_P_OUTPUT_WIDTH                 "Latewarp.Output.Width"
#define LATEWARP_P_OUTPUT_HEIGHT                "Latewarp.Output.Height"

/* Direct3D 12 resources (ID3D12Resource*). Optional ones may be null. */
#define LATEWARP_P_HUDLESS_COLOR                "Latewarp.HudlessColor"   /* the picture to warp */
#define LATEWARP_P_DEPTH                        "Depth"                   /* device depth of that picture */
#define LATEWARP_P_OUTPUT                       "Output"                  /* the warped result */
#define LATEWARP_P_BACKBUFFER                   "Latewarp.Backbuffer"     /* optional: picture with the HUD */
#define LATEWARP_P_UI_COLOR_ALPHA               "Latewarp.UIColorAlpha"   /* optional: the HUD's colour+alpha */
#define LATEWARP_P_MOTION_VECTORS               "MotionVectors"           /* optional */
#define LATEWARP_P_NO_WARP_MASK                 "Latewarp.NoWarpMask"     /* optional: red > 0 = leave pixel */
#define LATEWARP_P_MATRIX_BUFFER                "Latewarp.MatrixBuffer"   /* optional, see below */

/* Pointers to 16 floats each, row-major, row-vector convention: clip = world * WorldToView * ViewToClip.
 * The memory must stay valid until EvaluateFeature returns. */
#define LATEWARP_P_TARGET_WORLD_TO_VIEW         "Latewarp.WorldToViewMatrix"
#define LATEWARP_P_TARGET_VIEW_TO_CLIP          "Latewarp.ViewToClipMatrix"
#define LATEWARP_P_RENDERED_WORLD_TO_VIEW       "Latewarp.PrevRenderedWorldToViewMatrix"
#define LATEWARP_P_RENDERED_VIEW_TO_CLIP        "Latewarp.PrevRenderedViewToClipMatrix"

/* Unsigned 32-bit: the part of each texture that holds the frame, in pixels. */
#define LATEWARP_P_HUDLESS_RECT_X               "Latewarp.HudlessColor.Subrect.Base.X"
#define LATEWARP_P_HUDLESS_RECT_Y               "Latewarp.HudlessColor.Subrect.Base.Y"
#define LATEWARP_P_HUDLESS_RECT_W               "Latewarp.HudlessColor.Subrect.Width"
#define LATEWARP_P_HUDLESS_RECT_H               "Latewarp.HudlessColor.Subrect.Height"
#define LATEWARP_P_OUTPUT_RECT_X                "Latewarp.Output.Subrect.Base.X"
#define LATEWARP_P_OUTPUT_RECT_Y                "Latewarp.Output.Subrect.Base.Y"
#define LATEWARP_P_OUTPUT_RECT_W                "Latewarp.Output.Subrect.Width"
#define LATEWARP_P_OUTPUT_RECT_H                "Latewarp.Output.Subrect.Height"
#define LATEWARP_P_DEPTH_RECT_X                 "Latewarp.Depth.Subrect.Base.X"
#define LATEWARP_P_DEPTH_RECT_Y                 "Latewarp.Depth.Subrect.Base.Y"
#define LATEWARP_P_DEPTH_RECT_W                 "Latewarp.Depth.Subrect.Width"
#define LATEWARP_P_DEPTH_RECT_H                 "Latewarp.Depth.Subrect.Height"

/* Signed 32-bit. */
#define LATEWARP_P_DEPTH_INVERTED               "Latewarp.DepthInverted"    /* 1: near = 1, far = 0 */
#define LATEWARP_P_IS_RENDERED_FRAME            "Latewarp.IsRenderedFrame"  /* both integrations pass 0 */

/* Unsigned 32-bit. */
#define LATEWARP_P_EVAL_FLAGS                   "Latewarp.EvalFlags"             /* both integrations pass 0 */
#define LATEWARP_P_USE_PREMULTIPLY_UI_ALPHA     "Latewarp.UsePremultiplyUIAlpha" /* 0 or 1 */
#define LATEWARP_P_FRAME_ID                     "Latewarp.FrameID"               /* counts up every evaluation */

/* ---- Resource states at EvaluateFeature (Direct3D 12) -------------------------------------------------- *
 * Inputs (colour, depth, backbuffer, UI, mask): D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE.
 * Output:                                       D3D12_RESOURCE_STATE_UNORDERED_ACCESS.
 *
 * ---- Cameras ------------------------------------------------------------------------------------------- *
 * "rendered" is the camera the picture was drawn with; "target" is the camera to warp it to (the newest one
 * you know just before present). Both are given as WorldToView and ViewToClip.
 *
 * Latewarp.MatrixBuffer (optional) is a 128-byte buffer the GPU reads the cameras from when the warp runs,
 * so it can be written later than the four pointers. As reflex2-warp-lab describes it: 32 floats,
 * [0..15] = M (target clip -> rendered clip), [16..31] = inverse(M). Pass null to use the four pointers.
 *
 * ---- HUD ----------------------------------------------------------------------------------------------- *
 * With Backbuffer and UIColorAlpha both set, the runtime keeps the HUD in place. As reflex2-warp-lab
 * describes it: out = backbuffer(here) + (colour(warped from) - colour(here)) * (1 - ui.alpha(here)).
 * Set both or neither.
 *
 * ---- Observed behaviour (from VODKA's notes, not verified here) ----------------------------------------- *
 * With a null MatrixBuffer and a rotation under about 2 degrees the runtime uses a single-pass gather with
 * no holes; larger warps look rougher. Where nothing can be warped to, it leaves the old pixel.
 */

/* Functions that set one named value on your NGX parameter object. `params` is passed through untouched. */
typedef struct LatewarpParamOps {
    void (*set_u32)(void *params, const char *name, uint32_t value);
    void (*set_i32)(void *params, const char *name, int32_t value);
    void (*set_resource)(void *params, const char *name, void *d3d12_resource); /* ID3D12Resource* or null */
    void (*set_pointer)(void *params, const char *name, const void *pointer);
} LatewarpParamOps;

typedef struct LatewarpEvalInputs {
    void *hudless_color;     /* ID3D12Resource*, required */
    void *depth;             /* ID3D12Resource*, required */
    void *output;            /* ID3D12Resource*, required */
    void *backbuffer;        /* optional, with ui_color_alpha */
    void *ui_color_alpha;    /* optional, with backbuffer */
    void *motion_vectors;    /* optional */
    void *no_warp_mask;      /* optional */
    void *matrix_buffer;     /* optional; null = use the four matrices below */
    uint32_t width, height;             /* picture and output, pixels */
    uint32_t depth_width, depth_height; /* part of the depth texture that holds the frame */
    int32_t  depth_inverted;            /* 0 or 1 */
    uint32_t use_premultiplied_ui_alpha;/* 0 or 1 */
    uint32_t frame_id;                  /* increase by one per evaluation */
    const float *target_world_to_view;  /* 16 floats each */
    const float *target_view_to_clip;
    const float *rendered_world_to_view;
    const float *rendered_view_to_clip;
} LatewarpEvalInputs;

/* Before NGX CreateFeature(LATEWARP_NGX_FEATURE_ID). */
static inline void latewarp_set_create_params(const LatewarpParamOps *ops, void *params,
                                              uint32_t width, uint32_t height)
{
    ops->set_u32(params, LATEWARP_P_OUTPUT_WIDTH, width);
    ops->set_u32(params, LATEWARP_P_OUTPUT_HEIGHT, height);
}

/* Before every NGX EvaluateFeature. */
static inline void latewarp_set_eval_params(const LatewarpParamOps *ops, void *params,
                                            const LatewarpEvalInputs *in)
{
    ops->set_resource(params, LATEWARP_P_HUDLESS_COLOR, in->hudless_color);
    ops->set_resource(params, LATEWARP_P_DEPTH, in->depth);
    ops->set_resource(params, LATEWARP_P_OUTPUT, in->output);
    ops->set_resource(params, LATEWARP_P_BACKBUFFER, in->backbuffer);
    ops->set_resource(params, LATEWARP_P_UI_COLOR_ALPHA, in->ui_color_alpha);
    ops->set_resource(params, LATEWARP_P_MOTION_VECTORS, in->motion_vectors);
    ops->set_resource(params, LATEWARP_P_NO_WARP_MASK, in->no_warp_mask);
    ops->set_resource(params, LATEWARP_P_MATRIX_BUFFER, in->matrix_buffer);

    ops->set_pointer(params, LATEWARP_P_TARGET_WORLD_TO_VIEW, in->target_world_to_view);
    ops->set_pointer(params, LATEWARP_P_TARGET_VIEW_TO_CLIP, in->target_view_to_clip);
    ops->set_pointer(params, LATEWARP_P_RENDERED_WORLD_TO_VIEW, in->rendered_world_to_view);
    ops->set_pointer(params, LATEWARP_P_RENDERED_VIEW_TO_CLIP, in->rendered_view_to_clip);

    ops->set_u32(params, LATEWARP_P_HUDLESS_RECT_X, 0);
    ops->set_u32(params, LATEWARP_P_HUDLESS_RECT_Y, 0);
    ops->set_u32(params, LATEWARP_P_HUDLESS_RECT_W, in->width);
    ops->set_u32(params, LATEWARP_P_HUDLESS_RECT_H, in->height);
    ops->set_u32(params, LATEWARP_P_OUTPUT_RECT_X, 0);
    ops->set_u32(params, LATEWARP_P_OUTPUT_RECT_Y, 0);
    ops->set_u32(params, LATEWARP_P_OUTPUT_RECT_W, in->width);
    ops->set_u32(params, LATEWARP_P_OUTPUT_RECT_H, in->height);
    ops->set_u32(params, LATEWARP_P_DEPTH_RECT_X, 0);
    ops->set_u32(params, LATEWARP_P_DEPTH_RECT_Y, 0);
    ops->set_u32(params, LATEWARP_P_DEPTH_RECT_W, in->depth_width);
    ops->set_u32(params, LATEWARP_P_DEPTH_RECT_H, in->depth_height);

    ops->set_i32(params, LATEWARP_P_DEPTH_INVERTED, in->depth_inverted);
    ops->set_i32(params, LATEWARP_P_IS_RENDERED_FRAME, 0);
    ops->set_u32(params, LATEWARP_P_EVAL_FLAGS, 0);
    ops->set_u32(params, LATEWARP_P_USE_PREMULTIPLY_UI_ALPHA, in->use_premultiplied_ui_alpha);
    ops->set_u32(params, LATEWARP_P_FRAME_ID, in->frame_id);
}

#ifdef __cplusplus
}
#endif

#endif /* LATEWARP_NGX_H */
