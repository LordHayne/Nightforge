/* A look at one graphics way without a game: does it start, does it draw what it was told, and do macOS's locks hold
 * after a signal? Runs in Wine, opens no window, plays no sound, touches no game (docs/ENTWURF-SELBSTTEST.md).
 *
 *   way-check.exe dx11 <seconds>   Direct3D 11: DXMT, DXVK or WineD3D, whichever Wine loads for this program
 *   way-check.exe dx12 <seconds>   Direct3D 12: Apple's D3DMetal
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
            if (abs(p[0] - r) > 3 || abs(p[1] - g) > 3 || abs(p[2] - 128) > 3 || p[3] != 255) return 0;
        }
    return 1;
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

struct eleven { ID3D11Device *device; ID3D11DeviceContext *context; ID3D11RenderTargetView *view; ID3D11Texture2D *target, *copy; ID3D11VertexShader *vs; };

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
    step_now = "locks";
    if (seconds > 0) locks(piece11, &g, seconds);
}

/* Direct3D 12 */

struct twelve { ID3D12Device *device; ID3D12CommandQueue *queue; ID3D12CommandAllocator *allocator; ID3D12GraphicsCommandList *list;
    ID3D12RootSignature *root; ID3D12Resource *target, *copy; ID3D12DescriptorHeap *heap; ID3D12Fence *fence; UINT64 value; HANDLE event; ID3DBlob *vs; };

/* The handle comes back through a pointer, as Windows has it for C; mingw's macro means a C++ that returns it. */
static D3D12_CPU_DESCRIPTOR_HANDLE view_of(ID3D12DescriptorHeap *heap)
{
    typedef void (STDMETHODCALLTYPE *Start)(ID3D12DescriptorHeap *, D3D12_CPU_DESCRIPTOR_HANDLE *);
    D3D12_CPU_DESCRIPTOR_HANDLE view;
    ((Start)(void *)heap->lpVtbl->GetCPUDescriptorHandleForHeapStart)(heap, &view);
    return view;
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

static int draw12(struct twelve *g, ID3D12PipelineState *state)
{
    D3D12_VIEWPORT port = {0, 0, EDGE, EDGE, 0, 1};
    D3D12_RECT whole = {0, 0, EDGE, EDGE};
    D3D12_CPU_DESCRIPTOR_HANDLE view = view_of(g->heap);
    D3D12_RESOURCE_BARRIER barrier = {.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION};
    D3D12_TEXTURE_COPY_LOCATION from = {.pResource = g->target, .Type = D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX}, to = {.pResource = g->copy, .Type = D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT};
    void *data = NULL;
    int good = 0;
    ID3D12CommandAllocator_Reset(g->allocator);
    if (FAILED(ID3D12GraphicsCommandList_Reset(g->list, g->allocator, state))) return 0;
    ID3D12GraphicsCommandList_SetGraphicsRootSignature(g->list, g->root);
    ID3D12GraphicsCommandList_OMSetRenderTargets(g->list, 1, &view, FALSE, NULL);
    ID3D12GraphicsCommandList_RSSetViewports(g->list, 1, &port);
    ID3D12GraphicsCommandList_RSSetScissorRects(g->list, 1, &whole);
    ID3D12GraphicsCommandList_IASetPrimitiveTopology(g->list, D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
    ID3D12GraphicsCommandList_DrawInstanced(g->list, 3, 1, 0, 0);
    barrier.Transition.pResource = g->target; barrier.Transition.StateBefore = D3D12_RESOURCE_STATE_RENDER_TARGET; barrier.Transition.StateAfter = D3D12_RESOURCE_STATE_COPY_SOURCE;
    ID3D12GraphicsCommandList_ResourceBarrier(g->list, 1, &barrier);
    to.PlacedFootprint.Footprint = (D3D12_SUBRESOURCE_FOOTPRINT){DXGI_FORMAT_R8G8B8A8_UNORM, EDGE, EDGE, 1, EDGE * 4};
    ID3D12GraphicsCommandList_CopyTextureRegion(g->list, &to, 0, 0, 0, &from, NULL);
    barrier.Transition.StateBefore = D3D12_RESOURCE_STATE_COPY_SOURCE; barrier.Transition.StateAfter = D3D12_RESOURCE_STATE_RENDER_TARGET;
    ID3D12GraphicsCommandList_ResourceBarrier(g->list, 1, &barrier);
    if (FAILED(ID3D12GraphicsCommandList_Close(g->list))) return 0;
    ID3D12CommandQueue_ExecuteCommandLists(g->queue, 1, (ID3D12CommandList **)&g->list);
    ID3D12CommandQueue_Signal(g->queue, g->fence, ++g->value);
    ID3D12Fence_SetEventOnCompletion(g->fence, g->value, g->event);
    if (WaitForSingleObject(g->event, 10000)) return 0;
    if (SUCCEEDED(ID3D12Resource_Map(g->copy, 0, NULL, &data))) { good = right(data, EDGE * 4); ID3D12Resource_Unmap(g->copy, 0, NULL); }
    return good;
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
    step_now = "locks";
    if (seconds > 0) locks(piece12, &g, seconds);
}

int main(int argc, char **argv)
{
    HMODULE dll = LoadLibraryA("d3dcompiler_47.dll");
    double seconds = argc > 2 ? atof(argv[2]) : 0;
    if (argc < 2) return 2;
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
