/* A look at one graphics way without a game: does it start, does it draw what it was told, and do macOS's locks hold
 * after a signal? Runs in Wine, opens no window, plays no sound, touches no game (docs/ENTWURF-SELBSTTEST.md).
 *
 *   way-check.exe dx11 <seconds>   Direct3D 11: DXMT, DXVK or WineD3D, whichever Wine loads for this program
 *   way-check.exe dx12 <seconds>   Direct3D 12: Apple's D3DMetal
 *   … <seconds> -<scene>           leaves that scene out: a part the way is known to lack
 *   … <seconds> <scene>            draws that scene only, and halts nothing: for looking into a part by hand
 *
 * One line per step on stdout, "ok <step>" or "no <step> <why>", and "done" at the end. A crash is a line too, "no <step>
 * crash", and never a window: the program takes it itself, before Wine's debugger would. So is a step that doesn't come
 * back, "no <step> hang" – locks that don't hold end in either. "can't <why>" says that the check itself had no footing
 * here (no shader compiler), which tells nothing about the way. Exit code: 0 every step ok, 1 a step not, 3 a crash or a
 * hang, 4 can't tell.
 *
 * The lock step: a helper thread halts the drawing thread again and again (SuspendThread, a signal under Wine) while it
 * has shaders translated and pipelines built. That is what a game meets when it grows a stack inside D3DMetal, and what
 * ended REANIMAL and Black Myth: Wukong there (wrapper/d3dmetal-registers.c).
 */
#define COBJMACROS
#define INITGUID
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3d11.h>
#include <d3d12.h>
#include <d3dcompiler.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { EDGE = 64 };
static int failures, cant;
static const char *step_now = "start";

static void ok(const char *step) { printf("ok %s\n", step); fflush(stdout); }
static void no(const char *step, const char *why, HRESULT hr) { printf("no %s %s 0x%08lx\n", step, why, (unsigned long)hr); fflush(stdout); failures++; }

/* The last word where the process can't be relied on any more: one plain write, no stdio, no lock. */
static void ends(const char *how, DWORD code)
{
    char line[96];
    DWORD written;
    int length = wsprintfA(line, "no %s %s 0x%08lx\n", step_now, how, code);
    WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), line, length, &written, NULL);
    TerminateProcess(GetCurrentProcess(), 3);
}

/* A crash of the way's own code ends here: no debugger, no "Program Error" window. */
static LONG WINAPI crashed(EXCEPTION_POINTERS *what)
{
    ends("crash", what->ExceptionRecord->ExceptionCode);
    return EXCEPTION_EXECUTE_HANDLER;
}

static DWORD WINAPI watching(void *milliseconds)
{
    Sleep((DWORD)(ULONG_PTR)milliseconds);
    ends("hang", 0);
    return 0;
}

/* The picture: red grows to the right, green downwards, blue fixed. Another number in the source makes another shader. */
static const char vertex[] =
    "float4 main(uint i : SV_VertexID) : SV_Position { return float4(i == 1 ? 3 : -1, i == 2 ? -3 : 1, 0, 1); }";
static const char pixel[] =
    "float4 main(float4 p : SV_Position) : SV_Target { float s = 0; [loop] for (int i = 0; i < 9; i++) s += sin(p.x * i * %d.0) * 0.0; "
    "return float4(p.x / 64.0, p.y / 64.0, 0.5, 1) + s; }";

typedef HRESULT (WINAPI *Compile)(const void *, SIZE_T, const char *, const D3D_SHADER_MACRO *, ID3DInclude *, const char *,
                                  const char *, UINT, UINT, ID3DBlob **, ID3DBlob **);
static Compile compile;

static ID3DBlob *shader(const char *source, const char *target)
{
    ID3DBlob *code = NULL, *errors = NULL;
    if (FAILED(compile(source, strlen(source), NULL, NULL, NULL, "main", target, 0, 0, &code, &errors))) {
        if (errors) fprintf(stderr, "%s\n", (char *)ID3D10Blob_GetBufferPointer(errors));
        return NULL;
    }
    return code;
}

static ID3DBlob *pixel_shader(int number)
{
    char source[512];
    snprintf(source, sizeof source, pixel, number);
    return shader(source, "ps_5_0");
}

/* Whether the picture is the one asked for, a step of 3 allowed for rounding. */
static int right(const unsigned char *data, unsigned pitch)
{
    for (int y = 0; y < EDGE; y++)
        for (int x = 0; x < EDGE; x++) {
            const unsigned char *p = data + y * pitch + x * 4;
            int r = (int)((x + 0.5) / EDGE * 255), g = (int)((y + 0.5) / EDGE * 255);
            if (abs(p[0] - r) > 3 || abs(p[1] - g) > 3 || abs(p[2] - 128) > 3 || p[3] != 255) {
                fprintf(stderr, "picture: at %d %d it is %d %d %d %d, not %d %d 128 255\n", x, y, p[0], p[1], p[2], p[3], r, g);
                return 0;
            }
        }
    return 1;
}

/* The same picture again, each time by another part of the way that games lean on. Whatever part fails, its name stands in
 * the line. The compute shader fills a buffer only where its groups' shared memory and atomics came out right.
 * `lacking`: drawn only when asked for by name. Tessellation, 23.12.2026 on an M5 Pro with macOS 27.3: DXMT 0.80 draws
 * nothing, D3DMetal 3.0 crashes in Apple's libdxilconv.dylib on the hull shader; DXVK 1.10.3 draws it right, so the scene
 * is sound (docs/ENTWURF-SELBSTTEST.md 5). */
struct pass { const char *vs, *hs, *ds, *gs, *ps; D3D_PRIMITIVE_TOPOLOGY how; UINT vertices, instances; int depth, add; };
struct scene { const char *name, *cs; struct pass passes[2]; int lacking; };

#define CORNER "struct V { float4 p : SV_Position; float4 color : COLOR; }; " \
    "V corner(float2 at) { V v; v.p = float4(at.x * 2 - 1, 1 - at.y * 2, 0.5, 1); v.color = float4(at, 0.5, 1); return v; } "
static const char full_near[] = "float4 main(uint i : SV_VertexID) : SV_Position { return float4(i == 1 ? 3 : -1, i == 2 ? -3 : 1, 0.25, 1); }";
static const char full_far[] = "float4 main(uint i : SV_VertexID) : SV_Position { return float4(i == 1 ? 3 : -1, i == 2 ? -3 : 1, 0.75, 1); }";
static const char gradient[] = "float4 main(float4 p : SV_Position) : SV_Target { return float4(p.xy / 64.0, 0.5, 1); }";
static const char half_gradient[] = "float4 main(float4 p : SV_Position) : SV_Target { return float4(p.xy / 128.0, 0.25, 1); }";
static const char wrong_color[] = "float4 main(float4 p : SV_Position) : SV_Target { return float4(1, 0, 1, 1); }";
static const char given_color[] = CORNER "float4 main(V v) : SV_Target { return v.color; }";
static const char from_texture[] = "Texture2D<float4> t : register(t0); SamplerState s : register(s0); "
    "float4 main(float4 p : SV_Position) : SV_Target { return t.Sample(s, p.xy / 64.0); }";
static const char from_buffer[] = "StructuredBuffer<float4> b : register(t1); "
    "float4 main(float4 p : SV_Position) : SV_Target { uint2 q = uint2(p.xy); return b[q.y * 64 + q.x]; }";
static const char stripes[] = CORNER "V main(uint i : SV_VertexID, uint n : SV_InstanceID) { "
    "float2 at = float2(i == 1 || i == 3 || i == 4 ? 1 : 0, i == 2 || i == 4 || i == 5 ? 1 : 0); return corner(float2((at.x + n) / 8, at.y)); }";
static const char tiles[] = "struct T { float2 at : TILE; }; T main(uint i : SV_VertexID) { T t; t.at = float2(i % 8, i / 8); return t; }";
static const char tile_to_quad[] = CORNER "struct T { float2 at : TILE; }; [maxvertexcount(4)] void main(point T t[1], inout TriangleStream<V> out_) { "
    "out_.Append(corner(t[0].at / 8)); out_.Append(corner((t[0].at + float2(1, 0)) / 8)); "
    "out_.Append(corner((t[0].at + float2(0, 1)) / 8)); out_.Append(corner((t[0].at + 1) / 8)); }";
static const char patch_corner[] = "struct T { float2 at : TILE; }; T main(uint i : SV_VertexID) { T t; t.at = float2(i % 2, i / 2); return t; }";
static const char patch_hull[] = "struct T { float2 at : TILE; }; struct F { float edge[4] : SV_TessFactor; float inside[2] : SV_InsideTessFactor; }; "
    "F factors(InputPatch<T, 4> p) { F f; f.edge[0] = f.edge[1] = f.edge[2] = f.edge[3] = 5; f.inside[0] = f.inside[1] = 5; return f; } "
    "[domain(\"quad\")] [partitioning(\"integer\")] [outputtopology(\"triangle_cw\")] [outputcontrolpoints(4)] [patchconstantfunc(\"factors\")] "
    "T main(InputPatch<T, 4> p, uint i : SV_OutputControlPointID) { T t; t.at = p[i].at; return t; }";
static const char patch_domain[] = CORNER "struct T { float2 at : TILE; }; struct F { float edge[4] : SV_TessFactor; float inside[2] : SV_InsideTessFactor; }; "
    "[domain(\"quad\")] V main(F f, float2 uv : SV_DomainLocation, const OutputPatch<T, 4> p) { "
    "return corner(lerp(lerp(p[0].at, p[1].at, uv.x), lerp(p[2].at, p[3].at, uv.x), uv.y)); }";
static const char fills[] = "RWStructuredBuffer<float4> b : register(u0); groupshared uint total; "
    "[numthreads(8, 8, 1)] void main(uint3 at : SV_DispatchThreadID, uint n : SV_GroupIndex) { "
    "if (n == 0) total = 0; GroupMemoryBarrierWithGroupSync(); uint was; InterlockedAdd(total, n + 1, was); GroupMemoryBarrierWithGroupSync(); "
    "b[at.y * 64 + at.x] = total == 2080 ? float4((at.xy + 0.5) / 64.0, 0.5, 1) : float4(1, 0, 1, 1); }";

static const struct scene scenes[] = {
    {"texture", NULL, {{vertex, NULL, NULL, NULL, from_texture, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 3, 1, 0, 0}}, 0},
    {"compute", fills, {{vertex, NULL, NULL, NULL, from_buffer, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 3, 1, 0, 0}}, 0},
    {"instances", NULL, {{stripes, NULL, NULL, NULL, given_color, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 6, 8, 0, 0}}, 0},
    {"depth", NULL, {{full_near, NULL, NULL, NULL, gradient, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 3, 1, 1, 0},
                     {full_far, NULL, NULL, NULL, wrong_color, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 3, 1, 1, 0}}, 0},
    {"blend", NULL, {{vertex, NULL, NULL, NULL, half_gradient, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 3, 1, 0, 1},
                     {vertex, NULL, NULL, NULL, half_gradient, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST, 3, 1, 0, 1}}, 0},
    {"geometry", NULL, {{tiles, NULL, NULL, tile_to_quad, given_color, D3D_PRIMITIVE_TOPOLOGY_POINTLIST, 64, 1, 0, 0}}, 0},
    {"tessellation", NULL, {{patch_corner, patch_hull, patch_domain, NULL, given_color, D3D_PRIMITIVE_TOPOLOGY_4_CONTROL_POINT_PATCHLIST, 4, 1, 0, 0}}, 1},
};
enum { SCENES = sizeof scenes / sizeof *scenes };
struct code { ID3DBlob *vs, *hs, *ds, *gs, *ps; };

/* All of a pass's shaders; 0 where the compiler here doesn't know one, which tells nothing about the way. */
static int coded(const struct pass *pass, struct code *code)
{
    code->vs = shader(pass->vs, "vs_5_0");
    code->hs = pass->hs ? shader(pass->hs, "hs_5_0") : NULL;
    code->ds = pass->ds ? shader(pass->ds, "ds_5_0") : NULL;
    code->gs = pass->gs ? shader(pass->gs, "gs_5_0") : NULL;
    code->ps = shader(pass->ps, "ps_5_0");
    return code->vs && code->ps && !pass->hs == !code->hs && !pass->ds == !code->ds && !pass->gs == !code->gs;
}

/* 1 right, 0 wrong (`why`, `hr`), -1 can't tell. */
typedef int (*Draws)(void *context, const struct scene *scene, const char **why, HRESULT *hr);
static const char *chosen; /* the third argument */
static void shaders(Draws draws, void *context)
{
    int bad = 0;
    const char *only = chosen && *chosen != '-' ? chosen : NULL, *without = chosen && *chosen == '-' ? chosen + 1 : "";
    for (int i = 0; i < SCENES; i++) {
        static char line[64];
        const char *why = "wrong";
        HRESULT hr = S_OK;
        int got;
        if (only ? strcmp(only, scenes[i].name) != 0 : scenes[i].lacking || !strcmp(without, scenes[i].name)) continue;
        snprintf(line, sizeof line, "shaders %s", scenes[i].name);
        step_now = line;
        got = draws(context, &scenes[i], &why, &hr);
        if (got < 0) fprintf(stderr, "shaders: no compiler for %s\n", scenes[i].name);
        if (got == 0) { no(line, why, hr); bad = 1; }
    }
    if (!bad) ok("shaders");
}

/* The gradient as a texture's bytes. */
static void painted(unsigned char *data)
{
    for (int y = 0; y < EDGE; y++)
        for (int x = 0; x < EDGE; x++, data += 4) {
            data[0] = (unsigned char)((x + 0.5) / EDGE * 255 + 0.5); data[1] = (unsigned char)((y + 0.5) / EDGE * 255 + 0.5);
            data[2] = 128; data[3] = 255;
        }
}

/* Halts a thread and lets it go, over and over. */
struct halts { HANDLE thread; volatile LONG stop, count; };
static DWORD WINAPI halting(void *context)
{
    struct halts *halts = context;
    while (!halts->stop) {
        CONTEXT where = {.ContextFlags = CONTEXT_CONTROL};
        if (SuspendThread(halts->thread) != (DWORD)-1) {
            GetThreadContext(halts->thread, &where);
            ResumeThread(halts->thread);
            InterlockedIncrement(&halts->count);
        }
        for (volatile int i = 0; i < 20000; i++) {}
    }
    return 0;
}

struct work { int (*piece)(void *, int); void *context; double seconds; int made, failed; };
static DWORD WINAPI working(void *context)
{
    struct work *work = context;
    LARGE_INTEGER hz, from, now;
    QueryPerformanceFrequency(&hz);
    QueryPerformanceCounter(&from);
    do {
        if (work->piece(work->context, work->made)) work->made++; else work->failed++;
        QueryPerformanceCounter(&now);
    } while ((now.QuadPart - from.QuadPart) / (double)hz.QuadPart < work->seconds && work->failed < 5);
    return 0;
}

static void locks(int (*piece)(void *, int), void *context, double seconds)
{
    struct work work = {piece, context, seconds, 0, 0};
    struct halts halts = {0};
    HANDLE worker = CreateThread(NULL, 0, working, &work, 0, NULL), halter;
    halts.thread = worker;
    halter = CreateThread(NULL, 0, halting, &halts, 0, NULL);
    WaitForSingleObject(worker, INFINITE);
    halts.stop = 1;
    WaitForSingleObject(halter, INFINITE);
    fprintf(stderr, "locks: %d pipelines, %ld halts\n", work.made, (long)halts.count);
    if (work.failed || !work.made) no("locks", "pipeline", E_FAIL); else ok("locks");
}

/* Direct3D 11 */

struct eleven { ID3D11Device *device; ID3D11DeviceContext *context; ID3D11RenderTargetView *view; ID3D11Texture2D *target, *copy; ID3D11VertexShader *vs;
    ID3D11ShaderResourceView *texture, *read; ID3D11UnorderedAccessView *write; ID3D11DepthStencilView *depth; ID3D11DepthStencilState *near_wins;
    ID3D11BlendState *adds; ID3D11RasterizerState *both; ID3D11SamplerState *sampler; };

static int draw11(struct eleven *g, ID3DBlob *code, int check)
{
    ID3D11PixelShader *ps = NULL;
    D3D11_VIEWPORT port = {0, 0, EDGE, EDGE, 0, 1};
    D3D11_MAPPED_SUBRESOURCE map;
    int good = 0;
    if (FAILED(ID3D11Device_CreatePixelShader(g->device, ID3D10Blob_GetBufferPointer(code), ID3D10Blob_GetBufferSize(code), NULL, &ps))) return 0;
    ID3D11DeviceContext_OMSetRenderTargets(g->context, 1, &g->view, NULL);
    ID3D11DeviceContext_RSSetViewports(g->context, 1, &port);
    ID3D11DeviceContext_IASetPrimitiveTopology(g->context, D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
    ID3D11DeviceContext_VSSetShader(g->context, g->vs, NULL, 0);
    ID3D11DeviceContext_PSSetShader(g->context, ps, NULL, 0);
    ID3D11DeviceContext_Draw(g->context, 3, 0);
    ID3D11DeviceContext_CopyResource(g->context, (ID3D11Resource *)g->copy, (ID3D11Resource *)g->target);
    if (SUCCEEDED(ID3D11DeviceContext_Map(g->context, (ID3D11Resource *)g->copy, 0, D3D11_MAP_READ, 0, &map))) {
        good = !check || right(map.pData, map.RowPitch);
        ID3D11DeviceContext_Unmap(g->context, (ID3D11Resource *)g->copy, 0);
    }
    ID3D11PixelShader_Release(ps);
    return good;
}

static int piece11(void *context, int number)
{
    ID3DBlob *code = pixel_shader(number + 2);
    int good = code && draw11(context, code, 1);
    if (code) ID3D10Blob_Release(code);
    return good;
}

static int scene11(void *context, const struct scene *scene, const char **why, HRESULT *hr)
{
    struct eleven *g = context;
    static const float magenta[4] = {1, 0, 1, 1};
    static unsigned char bytes[EDGE * EDGE * 4];
    D3D11_VIEWPORT port = {0, 0, EDGE, EDGE, 0, 1};
    D3D11_MAPPED_SUBRESOURCE map;
    ID3D11UnorderedAccessView *none = NULL;
    ID3D11ShaderResourceView *views[2] = {NULL, NULL}, *nothing[2] = {NULL, NULL};
    int good = 0;
    ID3D11DeviceContext_ClearState(g->context);
    ID3D11DeviceContext_ClearRenderTargetView(g->context, g->view, magenta);
    if (!g->sampler) {
        D3D11_TEXTURE2D_DESC desc = {EDGE, EDGE, 1, 1, DXGI_FORMAT_R8G8B8A8_UNORM, {1, 0}, D3D11_USAGE_IMMUTABLE, D3D11_BIND_SHADER_RESOURCE, 0, 0};
        D3D11_SUBRESOURCE_DATA data = {bytes, EDGE * 4, 0};
        D3D11_BUFFER_DESC buffer = {EDGE * EDGE * 16, D3D11_USAGE_DEFAULT, D3D11_BIND_SHADER_RESOURCE | D3D11_BIND_UNORDERED_ACCESS, 0, D3D11_RESOURCE_MISC_BUFFER_STRUCTURED, 16};
        D3D11_SAMPLER_DESC sampler = {.Filter = D3D11_FILTER_MIN_MAG_MIP_LINEAR, .AddressU = D3D11_TEXTURE_ADDRESS_CLAMP, .AddressV = D3D11_TEXTURE_ADDRESS_CLAMP,
            .AddressW = D3D11_TEXTURE_ADDRESS_CLAMP, .ComparisonFunc = D3D11_COMPARISON_NEVER, .MaxLOD = D3D11_FLOAT32_MAX};
        D3D11_DEPTH_STENCIL_DESC near_wins = {.DepthEnable = TRUE, .DepthWriteMask = D3D11_DEPTH_WRITE_MASK_ALL, .DepthFunc = D3D11_COMPARISON_LESS};
        D3D11_BLEND_DESC adds = {0};
        D3D11_RASTERIZER_DESC both = {.FillMode = D3D11_FILL_SOLID, .CullMode = D3D11_CULL_NONE, .DepthClipEnable = TRUE};
        ID3D11Texture2D *texture = NULL, *depth = NULL;
        ID3D11Buffer *memory = NULL;
        adds.RenderTarget[0] = (D3D11_RENDER_TARGET_BLEND_DESC){TRUE, D3D11_BLEND_ONE, D3D11_BLEND_ONE, D3D11_BLEND_OP_ADD, D3D11_BLEND_ONE, D3D11_BLEND_ONE, D3D11_BLEND_OP_ADD, 15};
        painted(bytes);
        *why = "setup";
        *hr = ID3D11Device_CreateTexture2D(g->device, &desc, &data, &texture);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateShaderResourceView(g->device, (ID3D11Resource *)texture, NULL, &g->texture);
        desc.Usage = D3D11_USAGE_DEFAULT; desc.BindFlags = D3D11_BIND_DEPTH_STENCIL; desc.Format = DXGI_FORMAT_D32_FLOAT;
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateTexture2D(g->device, &desc, NULL, &depth);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateDepthStencilView(g->device, (ID3D11Resource *)depth, NULL, &g->depth);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateBuffer(g->device, &buffer, NULL, &memory);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateShaderResourceView(g->device, (ID3D11Resource *)memory, NULL, &g->read);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateUnorderedAccessView(g->device, (ID3D11Resource *)memory, NULL, &g->write);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateDepthStencilState(g->device, &near_wins, &g->near_wins);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateRasterizerState(g->device, &both, &g->both);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateBlendState(g->device, &adds, &g->adds);
        if (SUCCEEDED(*hr)) *hr = ID3D11Device_CreateSamplerState(g->device, &sampler, &g->sampler);
        if (FAILED(*hr)) return 0;
    }
    ID3D11DeviceContext_ClearDepthStencilView(g->context, g->depth, D3D11_CLEAR_DEPTH, 1, 0);
    *why = "shader";
    if (scene->cs) {
        ID3DBlob *code = shader(scene->cs, "cs_5_0");
        ID3D11ComputeShader *cs = NULL;
        if (!code) return -1;
        if (FAILED(*hr = ID3D11Device_CreateComputeShader(g->device, ID3D10Blob_GetBufferPointer(code), ID3D10Blob_GetBufferSize(code), NULL, &cs))) return 0;
        ID3D11DeviceContext_CSSetShader(g->context, cs, NULL, 0);
        ID3D11DeviceContext_CSSetUnorderedAccessViews(g->context, 0, 1, &g->write, NULL);
        ID3D11DeviceContext_Dispatch(g->context, EDGE / 8, EDGE / 8, 1);
        ID3D11DeviceContext_CSSetUnorderedAccessViews(g->context, 0, 1, &none, NULL);
        ID3D11ComputeShader_Release(cs);
    }
    views[0] = g->texture; views[1] = g->read;
    for (int i = 0; i < 2 && scene->passes[i].vs; i++) {
        const struct pass *pass = &scene->passes[i];
        struct code code;
        ID3D11VertexShader *vs = NULL; ID3D11HullShader *hs = NULL; ID3D11DomainShader *ds = NULL; ID3D11GeometryShader *gs = NULL; ID3D11PixelShader *ps = NULL;
        if (!coded(pass, &code)) return -1;
#define MADE(kind, name) if (code.name && FAILED(*hr = ID3D11Device_Create##kind##Shader(g->device, ID3D10Blob_GetBufferPointer(code.name), ID3D10Blob_GetBufferSize(code.name), NULL, &name))) return 0
        MADE(Vertex, vs); MADE(Hull, hs); MADE(Domain, ds); MADE(Geometry, gs); MADE(Pixel, ps);
        ID3D11DeviceContext_OMSetRenderTargets(g->context, 1, &g->view, pass->depth ? g->depth : NULL);
        ID3D11DeviceContext_OMSetDepthStencilState(g->context, pass->depth ? g->near_wins : NULL, 0);
        ID3D11DeviceContext_OMSetBlendState(g->context, pass->add ? g->adds : NULL, NULL, ~0u);
        ID3D11DeviceContext_RSSetViewports(g->context, 1, &port);
        ID3D11DeviceContext_RSSetState(g->context, g->both);
        ID3D11DeviceContext_IASetPrimitiveTopology(g->context, pass->how);
        ID3D11DeviceContext_VSSetShader(g->context, vs, NULL, 0); ID3D11DeviceContext_HSSetShader(g->context, hs, NULL, 0);
        ID3D11DeviceContext_DSSetShader(g->context, ds, NULL, 0); ID3D11DeviceContext_GSSetShader(g->context, gs, NULL, 0);
        ID3D11DeviceContext_PSSetShader(g->context, ps, NULL, 0);
        ID3D11DeviceContext_PSSetShaderResources(g->context, 0, 2, views);
        ID3D11DeviceContext_PSSetSamplers(g->context, 0, 1, &g->sampler);
        if (pass->add && i == 0) { static const float clear[4] = {0, 0, 0, 0}; ID3D11DeviceContext_ClearRenderTargetView(g->context, g->view, clear); }
        ID3D11DeviceContext_DrawInstanced(g->context, pass->vertices, pass->instances, 0, 0);
    }
    ID3D11DeviceContext_PSSetShaderResources(g->context, 0, 2, nothing);
    ID3D11DeviceContext_CopyResource(g->context, (ID3D11Resource *)g->copy, (ID3D11Resource *)g->target);
    *why = "map";
    if (SUCCEEDED(*hr = ID3D11DeviceContext_Map(g->context, (ID3D11Resource *)g->copy, 0, D3D11_MAP_READ, 0, &map))) {
        good = right(map.pData, map.RowPitch);
        ID3D11DeviceContext_Unmap(g->context, (ID3D11Resource *)g->copy, 0);
        *why = "wrong";
    }
    return good;
}

static void eleven(double seconds)
{
    struct eleven g = {0};
    D3D_FEATURE_LEVEL want = D3D_FEATURE_LEVEL_11_0, got;
    D3D11_TEXTURE2D_DESC desc = {EDGE, EDGE, 1, 1, DXGI_FORMAT_R8G8B8A8_UNORM, {1, 0}, D3D11_USAGE_DEFAULT, D3D11_BIND_RENDER_TARGET, 0, 0};
    PFN_D3D11_CREATE_DEVICE create;
    HMODULE dll = LoadLibraryA("d3d11.dll");
    HRESULT hr;
    ID3DBlob *vs, *ps;
    if (!dll || !(create = (void *)GetProcAddress(dll, "D3D11CreateDevice"))) { no("start", "d3d11.dll", GetLastError()); return; }
    hr = create(NULL, D3D_DRIVER_TYPE_HARDWARE, NULL, 0, &want, 1, D3D11_SDK_VERSION, &g.device, &got, &g.context);
    if (FAILED(hr)) { no("start", "device", hr); return; }
    ok("start");
    step_now = "picture";
    hr = ID3D11Device_CreateTexture2D(g.device, &desc, NULL, &g.target);
    if (SUCCEEDED(hr)) hr = ID3D11Device_CreateRenderTargetView(g.device, (ID3D11Resource *)g.target, NULL, &g.view);
    desc.Usage = D3D11_USAGE_STAGING; desc.BindFlags = 0; desc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    if (SUCCEEDED(hr)) hr = ID3D11Device_CreateTexture2D(g.device, &desc, NULL, &g.copy);
    vs = shader(vertex, "vs_5_0"); ps = pixel_shader(1);
    if (SUCCEEDED(hr) && vs && ps) hr = ID3D11Device_CreateVertexShader(g.device, ID3D10Blob_GetBufferPointer(vs), ID3D10Blob_GetBufferSize(vs), NULL, &g.vs);
    if (!vs || !ps) { cant = 1; return; }
    if (FAILED(hr)) { no("picture", "setup", hr); return; }
    if (!draw11(&g, ps, 1)) { no("picture", "wrong", S_OK); return; }
    ok("picture");
    shaders(scene11, &g);
    ID3D11DeviceContext_ClearState(g.context);
    step_now = "locks";
    if (seconds > 0) locks(piece11, &g, seconds);
}

/* Direct3D 12 */

struct twelve { ID3D12Device *device; ID3D12CommandQueue *queue; ID3D12CommandAllocator *allocator; ID3D12GraphicsCommandList *list;
    ID3D12RootSignature *root; ID3D12Resource *target, *copy; ID3D12DescriptorHeap *heap; ID3D12Fence *fence; UINT64 value; HANDLE event; ID3DBlob *vs;
    ID3D12RootSignature *full; ID3D12DescriptorHeap *seen, *depths; ID3D12Resource *texture, *upload, *depth, *memory; };

/* The handle comes back through a pointer, as Windows has it for C; mingw's macro means a C++ that returns it. */
static D3D12_CPU_DESCRIPTOR_HANDLE view_of(ID3D12DescriptorHeap *heap)
{
    typedef void (STDMETHODCALLTYPE *Start)(ID3D12DescriptorHeap *, D3D12_CPU_DESCRIPTOR_HANDLE *);
    D3D12_CPU_DESCRIPTOR_HANDLE view;
    ((Start)(void *)heap->lpVtbl->GetCPUDescriptorHandleForHeapStart)(heap, &view);
    return view;
}

static D3D12_GPU_DESCRIPTOR_HANDLE table_of(ID3D12DescriptorHeap *heap)
{
    typedef void (STDMETHODCALLTYPE *Start)(ID3D12DescriptorHeap *, D3D12_GPU_DESCRIPTOR_HANDLE *);
    D3D12_GPU_DESCRIPTOR_HANDLE table;
    ((Start)(void *)heap->lpVtbl->GetGPUDescriptorHandleForHeapStart)(heap, &table);
    return table;
}

static ID3D12PipelineState *pipeline(struct twelve *g, ID3DBlob *ps)
{
    ID3D12PipelineState *state = NULL;
    D3D12_GRAPHICS_PIPELINE_STATE_DESC desc = {.pRootSignature = g->root,
        .VS = {ID3D10Blob_GetBufferPointer(g->vs), ID3D10Blob_GetBufferSize(g->vs)}, .PS = {ID3D10Blob_GetBufferPointer(ps), ID3D10Blob_GetBufferSize(ps)},
        .SampleMask = ~0u, .PrimitiveTopologyType = D3D12_PRIMITIVE_TOPOLOGY_TYPE_TRIANGLE, .NumRenderTargets = 1, .SampleDesc = {1, 0}};
    desc.BlendState.RenderTarget[0].RenderTargetWriteMask = 15;
    desc.RasterizerState.FillMode = D3D12_FILL_MODE_SOLID;
    desc.RasterizerState.CullMode = D3D12_CULL_MODE_NONE;
    desc.RasterizerState.DepthClipEnable = TRUE;
    desc.RTVFormats[0] = DXGI_FORMAT_R8G8B8A8_UNORM;
    return FAILED(ID3D12Device_CreateGraphicsPipelineState(g->device, &desc, &IID_ID3D12PipelineState, (void **)&state)) ? NULL : state;
}

static void turns(struct twelve *g, ID3D12Resource *what, D3D12_RESOURCE_STATES before, D3D12_RESOURCE_STATES after)
{
    D3D12_RESOURCE_BARRIER barrier = {.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION};
    barrier.Transition.pResource = what; barrier.Transition.StateBefore = before; barrier.Transition.StateAfter = after;
    ID3D12GraphicsCommandList_ResourceBarrier(g->list, 1, &barrier);
}

/* The target into the buffer the program can read. */
static void copied(struct twelve *g)
{
    D3D12_TEXTURE_COPY_LOCATION from = {.pResource = g->target, .Type = D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX}, to = {.pResource = g->copy, .Type = D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT};
    to.PlacedFootprint.Footprint = (D3D12_SUBRESOURCE_FOOTPRINT){DXGI_FORMAT_R8G8B8A8_UNORM, EDGE, EDGE, 1, EDGE * 4};
    turns(g, g->target, D3D12_RESOURCE_STATE_RENDER_TARGET, D3D12_RESOURCE_STATE_COPY_SOURCE);
    ID3D12GraphicsCommandList_CopyTextureRegion(g->list, &to, 0, 0, 0, &from, NULL);
    turns(g, g->target, D3D12_RESOURCE_STATE_COPY_SOURCE, D3D12_RESOURCE_STATE_RENDER_TARGET);
}

/* Runs the closed list and looks at the picture. */
static int ran(struct twelve *g)
{
    void *data = NULL;
    int good = 0;
    ID3D12CommandQueue_ExecuteCommandLists(g->queue, 1, (ID3D12CommandList **)&g->list);
    ID3D12CommandQueue_Signal(g->queue, g->fence, ++g->value);
    ID3D12Fence_SetEventOnCompletion(g->fence, g->value, g->event);
    if (WaitForSingleObject(g->event, 10000)) return 0;
    if (SUCCEEDED(ID3D12Resource_Map(g->copy, 0, NULL, &data))) { good = right(data, EDGE * 4); ID3D12Resource_Unmap(g->copy, 0, NULL); }
    return good;
}

static int draw12(struct twelve *g, ID3D12PipelineState *state)
{
    D3D12_VIEWPORT port = {0, 0, EDGE, EDGE, 0, 1};
    D3D12_RECT whole = {0, 0, EDGE, EDGE};
    D3D12_CPU_DESCRIPTOR_HANDLE view = view_of(g->heap);
    ID3D12CommandAllocator_Reset(g->allocator);
    if (FAILED(ID3D12GraphicsCommandList_Reset(g->list, g->allocator, state))) return 0;
    ID3D12GraphicsCommandList_SetGraphicsRootSignature(g->list, g->root);
    ID3D12GraphicsCommandList_OMSetRenderTargets(g->list, 1, &view, FALSE, NULL);
    ID3D12GraphicsCommandList_RSSetViewports(g->list, 1, &port);
    ID3D12GraphicsCommandList_RSSetScissorRects(g->list, 1, &whole);
    ID3D12GraphicsCommandList_IASetPrimitiveTopology(g->list, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
    ID3D12GraphicsCommandList_DrawInstanced(g->list, 3, 1, 0, 0);
    copied(g);
    return FAILED(ID3D12GraphicsCommandList_Close(g->list)) ? 0 : ran(g);
}

static int piece12(void *context, int number)
{
    ID3DBlob *code = pixel_shader(number + 2);
    ID3D12PipelineState *state = code ? pipeline(context, code) : NULL;
    int good = state && draw12(context, state);
    if (state) ID3D12PipelineState_Release(state);
    if (code) ID3D10Blob_Release(code);
    return good;
}

/* What the scenes need beside the target; the list is open and takes the texture's bytes along. */
static HRESULT furnished(struct twelve *g)
{
    static unsigned char bytes[EDGE * EDGE * 4];
    D3D12_DESCRIPTOR_RANGE range = {D3D12_DESCRIPTOR_RANGE_TYPE_SRV, 1, 0, 0, 0};
    D3D12_ROOT_PARAMETER parameters[3] = {{.ParameterType = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE}, {.ParameterType = D3D12_ROOT_PARAMETER_TYPE_SRV}, {.ParameterType = D3D12_ROOT_PARAMETER_TYPE_UAV}};
    D3D12_STATIC_SAMPLER_DESC sampler = {.Filter = D3D12_FILTER_MIN_MAG_MIP_LINEAR, .AddressU = D3D12_TEXTURE_ADDRESS_MODE_CLAMP, .AddressV = D3D12_TEXTURE_ADDRESS_MODE_CLAMP,
        .AddressW = D3D12_TEXTURE_ADDRESS_MODE_CLAMP, .ComparisonFunc = D3D12_COMPARISON_FUNC_NEVER, .MaxLOD = D3D12_FLOAT32_MAX};
    D3D12_ROOT_SIGNATURE_DESC root = {3, parameters, 1, &sampler, 0};
    D3D12_DESCRIPTOR_HEAP_DESC seen = {D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV, 1, D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE, 0}, depths = {D3D12_DESCRIPTOR_HEAP_TYPE_DSV, 1, 0, 0};
    D3D12_HEAP_PROPERTIES own = {.Type = D3D12_HEAP_TYPE_DEFAULT}, shared = {.Type = D3D12_HEAP_TYPE_UPLOAD};
    D3D12_RESOURCE_DESC picture = {D3D12_RESOURCE_DIMENSION_TEXTURE2D, 0, EDGE, EDGE, 1, 1, DXGI_FORMAT_R8G8B8A8_UNORM, {1, 0}, D3D12_TEXTURE_LAYOUT_UNKNOWN, 0}, deep = picture;
    D3D12_RESOURCE_DESC memory = {D3D12_RESOURCE_DIMENSION_BUFFER, 0, EDGE * EDGE * 16, 1, 1, 1, DXGI_FORMAT_UNKNOWN, {1, 0}, D3D12_TEXTURE_LAYOUT_ROW_MAJOR, D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS}, upload = memory;
    D3D12_CLEAR_VALUE clear = {.Format = DXGI_FORMAT_D32_FLOAT, .DepthStencil = {1, 0}};
    D3D12_TEXTURE_COPY_LOCATION from = {.Type = D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT}, to = {.Type = D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX};
    PFN_D3D12_SERIALIZE_ROOT_SIGNATURE serialize = (void *)GetProcAddress(GetModuleHandleA("d3d12.dll"), "D3D12SerializeRootSignature");
    ID3DBlob *blob = NULL, *errors = NULL;
    void *data;
    HRESULT hr;
    parameters[0].DescriptorTable.NumDescriptorRanges = 1; parameters[0].DescriptorTable.pDescriptorRanges = &range;
    parameters[1].Descriptor.ShaderRegister = 1;
    deep.Format = DXGI_FORMAT_D32_FLOAT; deep.Flags = D3D12_RESOURCE_FLAG_ALLOW_DEPTH_STENCIL;
    upload.Width = sizeof bytes; upload.Flags = 0;
    painted(bytes);
    hr = serialize(&root, D3D_ROOT_SIGNATURE_VERSION_1, &blob, &errors);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateRootSignature(g->device, 0, ID3D10Blob_GetBufferPointer(blob), ID3D10Blob_GetBufferSize(blob), &IID_ID3D12RootSignature, (void **)&g->full);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateDescriptorHeap(g->device, &seen, &IID_ID3D12DescriptorHeap, (void **)&g->seen);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateDescriptorHeap(g->device, &depths, &IID_ID3D12DescriptorHeap, (void **)&g->depths);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommittedResource(g->device, &own, 0, &picture, D3D12_RESOURCE_STATE_COPY_DEST, NULL, &IID_ID3D12Resource, (void **)&g->texture);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommittedResource(g->device, &own, 0, &deep, D3D12_RESOURCE_STATE_DEPTH_WRITE, &clear, &IID_ID3D12Resource, (void **)&g->depth);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommittedResource(g->device, &own, 0, &memory, D3D12_RESOURCE_STATE_UNORDERED_ACCESS, NULL, &IID_ID3D12Resource, (void **)&g->memory);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommittedResource(g->device, &shared, 0, &upload, D3D12_RESOURCE_STATE_GENERIC_READ, NULL, &IID_ID3D12Resource, (void **)&g->upload);
    if (SUCCEEDED(hr)) hr = ID3D12Resource_Map(g->upload, 0, NULL, &data);
    if (FAILED(hr)) return hr;
    memcpy(data, bytes, sizeof bytes);
    ID3D12Resource_Unmap(g->upload, 0, NULL);
    ID3D12Device_CreateShaderResourceView(g->device, g->texture, NULL, view_of(g->seen));
    ID3D12Device_CreateDepthStencilView(g->device, g->depth, NULL, view_of(g->depths));
    from.pResource = g->upload; from.PlacedFootprint.Footprint = (D3D12_SUBRESOURCE_FOOTPRINT){DXGI_FORMAT_R8G8B8A8_UNORM, EDGE, EDGE, 1, EDGE * 4};
    to.pResource = g->texture;
    ID3D12GraphicsCommandList_CopyTextureRegion(g->list, &to, 0, 0, 0, &from, NULL);
    turns(g, g->texture, D3D12_RESOURCE_STATE_COPY_DEST, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE);
    return hr;
}

static int scene12(void *context, const struct scene *scene, const char **why, HRESULT *hr)
{
    struct twelve *g = context;
    static const float magenta[4] = {1, 0, 1, 1}, black[4] = {0, 0, 0, 0};
    D3D12_VIEWPORT port = {0, 0, EDGE, EDGE, 0, 1};
    D3D12_RECT whole = {0, 0, EDGE, EDGE};
    D3D12_CPU_DESCRIPTOR_HANDLE view = view_of(g->heap), depth;
    *why = "setup";
    ID3D12CommandAllocator_Reset(g->allocator);
    if (FAILED(*hr = ID3D12GraphicsCommandList_Reset(g->list, g->allocator, NULL))) return 0;
    if (!g->full && FAILED(*hr = furnished(g))) return 0;
    depth = view_of(g->depths);
    *why = "pipeline";
    ID3D12GraphicsCommandList_SetDescriptorHeaps(g->list, 1, &g->seen);
    if (scene->cs) {
        ID3DBlob *code = shader(scene->cs, "cs_5_0");
        D3D12_COMPUTE_PIPELINE_STATE_DESC desc = {.pRootSignature = g->full};
        ID3D12PipelineState *state;
        if (!code) { ID3D12GraphicsCommandList_Close(g->list); return -1; }
        desc.CS = (D3D12_SHADER_BYTECODE){ID3D10Blob_GetBufferPointer(code), ID3D10Blob_GetBufferSize(code)};
        if (FAILED(*hr = ID3D12Device_CreateComputePipelineState(g->device, &desc, &IID_ID3D12PipelineState, (void **)&state))) { ID3D12GraphicsCommandList_Close(g->list); return 0; }
        ID3D12GraphicsCommandList_SetPipelineState(g->list, state);
        ID3D12GraphicsCommandList_SetComputeRootSignature(g->list, g->full);
        ID3D12GraphicsCommandList_SetComputeRootUnorderedAccessView(g->list, 2, ID3D12Resource_GetGPUVirtualAddress(g->memory));
        ID3D12GraphicsCommandList_Dispatch(g->list, EDGE / 8, EDGE / 8, 1);
        turns(g, g->memory, D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE);
    }
    ID3D12GraphicsCommandList_ClearRenderTargetView(g->list, view, scene->passes[0].add ? black : magenta, 0, NULL);
    ID3D12GraphicsCommandList_ClearDepthStencilView(g->list, depth, D3D12_CLEAR_FLAG_DEPTH, 1, 0, 0, NULL);
    ID3D12GraphicsCommandList_SetGraphicsRootSignature(g->list, g->full);
    ID3D12GraphicsCommandList_SetGraphicsRootDescriptorTable(g->list, 0, table_of(g->seen));
    if (scene->cs) ID3D12GraphicsCommandList_SetGraphicsRootShaderResourceView(g->list, 1, ID3D12Resource_GetGPUVirtualAddress(g->memory));
    ID3D12GraphicsCommandList_RSSetViewports(g->list, 1, &port);
    ID3D12GraphicsCommandList_RSSetScissorRects(g->list, 1, &whole);
    for (int i = 0; i < 2 && scene->passes[i].vs; i++) {
        const struct pass *pass = &scene->passes[i];
        struct code code;
        ID3D12PipelineState *state;
        D3D12_GRAPHICS_PIPELINE_STATE_DESC desc = {.pRootSignature = g->full, .SampleMask = ~0u, .NumRenderTargets = 1, .SampleDesc = {1, 0}};
        if (!coded(pass, &code)) { ID3D12GraphicsCommandList_Close(g->list); return -1; }
#define GIVEN(field, name) if (code.name) desc.field = (D3D12_SHADER_BYTECODE){ID3D10Blob_GetBufferPointer(code.name), ID3D10Blob_GetBufferSize(code.name)}
        GIVEN(VS, vs); GIVEN(HS, hs); GIVEN(DS, ds); GIVEN(GS, gs); GIVEN(PS, ps);
        desc.PrimitiveTopologyType = code.hs ? D3D12_PRIMITIVE_TOPOLOGY_TYPE_PATCH : code.gs ? D3D12_PRIMITIVE_TOPOLOGY_TYPE_POINT : D3D12_PRIMITIVE_TOPOLOGY_TYPE_TRIANGLE;
        desc.BlendState.RenderTarget[0] = (D3D12_RENDER_TARGET_BLEND_DESC){pass->add, FALSE, D3D12_BLEND_ONE, pass->add ? D3D12_BLEND_ONE : D3D12_BLEND_ZERO, D3D12_BLEND_OP_ADD,
            D3D12_BLEND_ONE, pass->add ? D3D12_BLEND_ONE : D3D12_BLEND_ZERO, D3D12_BLEND_OP_ADD, D3D12_LOGIC_OP_NOOP, 15};
        desc.RasterizerState.FillMode = D3D12_FILL_MODE_SOLID; desc.RasterizerState.CullMode = D3D12_CULL_MODE_NONE; desc.RasterizerState.DepthClipEnable = TRUE;
        desc.RTVFormats[0] = DXGI_FORMAT_R8G8B8A8_UNORM;
        if (pass->depth) {
            desc.DSVFormat = DXGI_FORMAT_D32_FLOAT;
            desc.DepthStencilState.DepthEnable = TRUE; desc.DepthStencilState.DepthWriteMask = D3D12_DEPTH_WRITE_MASK_ALL; desc.DepthStencilState.DepthFunc = D3D12_COMPARISON_FUNC_LESS;
        }
        if (FAILED(*hr = ID3D12Device_CreateGraphicsPipelineState(g->device, &desc, &IID_ID3D12PipelineState, (void **)&state))) { ID3D12GraphicsCommandList_Close(g->list); return 0; }
        ID3D12GraphicsCommandList_SetPipelineState(g->list, state);
        ID3D12GraphicsCommandList_OMSetRenderTargets(g->list, 1, &view, FALSE, pass->depth ? &depth : NULL);
        ID3D12GraphicsCommandList_IASetPrimitiveTopology(g->list, pass->how);
        ID3D12GraphicsCommandList_DrawInstanced(g->list, pass->vertices, pass->instances, 0, 0);
    }
    copied(g);
    *why = "list";
    if (FAILED(*hr = ID3D12GraphicsCommandList_Close(g->list))) return 0;
    *why = "wrong";
    return ran(g);
}

static void twelve(double seconds)
{
    struct twelve g = {0};
    HMODULE dll = LoadLibraryA("d3d12.dll");
    PFN_D3D12_CREATE_DEVICE create;
    PFN_D3D12_SERIALIZE_ROOT_SIGNATURE serialize;
    D3D12_COMMAND_QUEUE_DESC queue = {0};
    D3D12_DESCRIPTOR_HEAP_DESC heap = {D3D12_DESCRIPTOR_HEAP_TYPE_RTV, 1, 0, 0};
    D3D12_ROOT_SIGNATURE_DESC root = {0};
    D3D12_HEAP_PROPERTIES place = {.Type = D3D12_HEAP_TYPE_DEFAULT};
    D3D12_RESOURCE_DESC desc = {D3D12_RESOURCE_DIMENSION_TEXTURE2D, 0, EDGE, EDGE, 1, 1, DXGI_FORMAT_R8G8B8A8_UNORM, {1, 0}, D3D12_TEXTURE_LAYOUT_UNKNOWN, D3D12_RESOURCE_FLAG_ALLOW_RENDER_TARGET};
    ID3DBlob *blob = NULL, *errors = NULL, *ps;
    ID3D12PipelineState *state;
    HRESULT hr;
    if (!dll || !(create = (void *)GetProcAddress(dll, "D3D12CreateDevice")) || !(serialize = (void *)GetProcAddress(dll, "D3D12SerializeRootSignature"))) { no("start", "d3d12.dll", GetLastError()); return; }
    hr = create(NULL, D3D_FEATURE_LEVEL_12_0, &IID_ID3D12Device, (void **)&g.device);
    if (FAILED(hr)) { no("start", "device", hr); return; }
    ok("start");
    step_now = "picture";
    hr = ID3D12Device_CreateCommandQueue(g.device, &queue, &IID_ID3D12CommandQueue, (void **)&g.queue);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommandAllocator(g.device, 0, &IID_ID3D12CommandAllocator, (void **)&g.allocator);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommandList(g.device, 0, 0, g.allocator, NULL, &IID_ID3D12GraphicsCommandList, (void **)&g.list);
    if (SUCCEEDED(hr)) hr = ID3D12GraphicsCommandList_Close(g.list);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateFence(g.device, 0, 0, &IID_ID3D12Fence, (void **)&g.fence);
    if (SUCCEEDED(hr)) hr = serialize(&root, D3D_ROOT_SIGNATURE_VERSION_1, &blob, &errors);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateRootSignature(g.device, 0, ID3D10Blob_GetBufferPointer(blob), ID3D10Blob_GetBufferSize(blob), &IID_ID3D12RootSignature, (void **)&g.root);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateDescriptorHeap(g.device, &heap, &IID_ID3D12DescriptorHeap, (void **)&g.heap);
    if (SUCCEEDED(hr)) hr = ID3D12Device_CreateCommittedResource(g.device, &place, 0, &desc, D3D12_RESOURCE_STATE_RENDER_TARGET, NULL, &IID_ID3D12Resource, (void **)&g.target);
    if (SUCCEEDED(hr)) {
        ID3D12Device_CreateRenderTargetView(g.device, g.target, NULL, view_of(g.heap));
        place.Type = D3D12_HEAP_TYPE_READBACK;
        desc = (D3D12_RESOURCE_DESC){D3D12_RESOURCE_DIMENSION_BUFFER, 0, EDGE * EDGE * 4, 1, 1, 1, DXGI_FORMAT_UNKNOWN, {1, 0}, D3D12_TEXTURE_LAYOUT_ROW_MAJOR, 0};
        hr = ID3D12Device_CreateCommittedResource(g.device, &place, 0, &desc, D3D12_RESOURCE_STATE_COPY_DEST, NULL, &IID_ID3D12Resource, (void **)&g.copy);
    }
    g.event = CreateEventA(NULL, FALSE, FALSE, NULL);
    g.vs = shader(vertex, "vs_5_0"); ps = pixel_shader(1);
    if (!g.vs || !ps) { cant = 1; return; }
    if (FAILED(hr)) { no("picture", "setup", hr); return; }
    if (!(state = pipeline(&g, ps))) { no("picture", "pipeline", E_FAIL); return; }
    if (!draw12(&g, state)) { no("picture", "wrong", S_OK); return; }
    ok("picture");
    shaders(scene12, &g);
    step_now = "locks";
    if (seconds > 0) locks(piece12, &g, seconds);
}

int main(int argc, char **argv)
{
    HMODULE dll = LoadLibraryA("d3dcompiler_47.dll");
    double seconds = argc > 2 ? atof(argv[2]) : 0;
    if (argc < 2) return 2;
    if (argc > 3) { chosen = argv[3]; if (*chosen != '-') seconds = 0; }
    SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX);
    SetUnhandledExceptionFilter(crashed);
    CloseHandle(CreateThread(NULL, 0, watching, (void *)(ULONG_PTR)(DWORD)(seconds * 1000 + 15000), 0, NULL));
    if (!dll || !(compile = (Compile)(void *)GetProcAddress(dll, "D3DCompile"))) { printf("can't d3dcompiler_47.dll\n"); return 4; }
    if (!strcmp(argv[1], "dx11")) eleven(seconds);
    else if (!strcmp(argv[1], "dx12")) twelve(seconds);
    else return 2;
    printf(cant ? "can't compile\n" : "done\n");
    fflush(stdout);
    return cant ? 4 : failures ? 1 : 0;
}
