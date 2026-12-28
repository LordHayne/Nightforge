// time12.exe [base loops] [frames]: are Direct3D 12's GPU timestamps right? No window, no game. See README.md.
#define WIDL_EXPLICIT_AGGREGATE_RETURNS
#define INITGUID
#include <windows.h>
#include <mmsystem.h>
#include <d3d12.h>
#include "common.h"
static ID3D12Device *dev; static ID3D12CommandQueue *queue; static ID3D12GraphicsCommandList *list, *second; static ID3D12Fence *fence; static UINT64 value; static HANDLE event_;
static ID3D12CommandAllocator *alloc[4]; static ID3D12RootSignature *root; static ID3D12PipelineState *drawA, *drawB, *compute;
static ID3D12Resource *A, *B, *U, *back; static ID3D12DescriptorHeap *rtvs, *srvs; static ID3D12QueryHeap *queries; static UINT64 freq; static UINT rtvStep;
enum { SLOTS = 8 };
static void barrier(ID3D12GraphicsCommandList *l, ID3D12Resource *r, D3D12_RESOURCE_STATES from, D3D12_RESOURCE_STATES to) {
    D3D12_RESOURCE_BARRIER b = {}; b.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION; b.Transition.pResource = r; b.Transition.Subresource = D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;
    b.Transition.StateBefore = from; b.Transition.StateAfter = to; l->ResourceBarrier(1, &b);
}
static void constants(ID3D12GraphicsCommandList *l, unsigned loops, unsigned seed) {
    UINT k[4] = {loops, seed, 0, 0}; l->SetGraphicsRoot32BitConstants(0, 4, k, 0); l->SetComputeRoot32BitConstants(0, 4, k, 0);
}
static void bind(ID3D12GraphicsCommandList *l) {
    l->SetDescriptorHeaps(1, &srvs); l->SetGraphicsRootSignature(root); l->SetComputeRootSignature(root);
    D3D12_GPU_DESCRIPTOR_HANDLE t = srvs->GetGPUDescriptorHandleForHeapStart(); l->SetGraphicsRootDescriptorTable(1, t); l->SetComputeRootDescriptorTable(1, t);
    D3D12_VIEWPORT port = {0, 0, (float)W, (float)H, 0, 1}; l->RSSetViewports(1, &port); l->IASetPrimitiveTopology(D3D_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
}
static void stamp(ID3D12GraphicsCommandList *l, UINT slot, int i) { l->EndQuery(queries, D3D12_QUERY_TYPE_TIMESTAMP, slot * SLOTS + i); }
static void target(ID3D12GraphicsCommandList *l, int which) { D3D12_CPU_DESCRIPTOR_HANDLE h = rtvs->GetCPUDescriptorHandleForHeapStart(); h.ptr += which * rtvStep; l->OMSetRenderTargets(1, &h, FALSE, NULL); }
static void sectionA(ID3D12GraphicsCommandList *l, unsigned n, unsigned seed) {
    D3D12_RECT all = {0, 0, W, H}; target(l, 0); l->RSSetScissorRects(1, &all); l->SetPipelineState(drawA); constants(l, n, seed); l->DrawInstanced(3, 1, 0, 0);
}
static void sectionC(ID3D12GraphicsCommandList *l, unsigned n, unsigned seed) {
    barrier(l, A, D3D12_RESOURCE_STATE_RENDER_TARGET, D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE);
    l->SetPipelineState(compute); constants(l, n, seed); l->SetComputeRootUnorderedAccessView(2, U->GetGPUVirtualAddress()); l->Dispatch(120, 68, 1);
    barrier(l, U, D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE); barrier(l, A, D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE, D3D12_RESOURCE_STATE_RENDER_TARGET);
}
static void half(ID3D12GraphicsCommandList *l, unsigned n, unsigned seed, int right) {
    D3D12_RECT r = {right ? W / 2 : 0, 0, right ? W : W / 2, H}; l->RSSetScissorRects(1, &r); constants(l, n, seed); l->DrawInstanced(3, 1, 0, 0);
}
static void startB(ID3D12GraphicsCommandList *l) { target(l, 1); l->SetPipelineState(drawB); l->SetGraphicsRootShaderResourceView(3, U->GetGPUVirtualAddress()); }
static void endB(ID3D12GraphicsCommandList *l) { barrier(l, U, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE, D3D12_RESOURCE_STATE_UNORDERED_ACCESS); }
static void resolve(ID3D12GraphicsCommandList *l, UINT slot) { l->ResolveQueryData(queries, D3D12_QUERY_TYPE_TIMESTAMP, slot * SLOTS, SLOTS, back, slot * SLOTS * 8); }
static void read(UINT slot, UINT64 *out) { D3D12_RANGE r = {slot * SLOTS * 8, (slot + 1) * SLOTS * 8}; UINT8 *p; DO(back->Map(0, &r, (void **)&p)); memcpy(out, p + slot * SLOTS * 8, SLOTS * 8); D3D12_RANGE none = {0, 0}; back->Unmap(0, &none); }
static void wait(UINT64 v) { if (fence->GetCompletedValue() < v) { fence->SetEventOnCompletion(v, event_); if (WaitForSingleObject(event_, 20000)) die("fence", E_FAIL); } }
static void submit(ID3D12GraphicsCommandList *l) { DO(l->Close()); ID3D12CommandList *c = l; queue->ExecuteCommandLists(1, &c); }
static double ms(UINT64 a, UINT64 b) { return ((double)b - (double)a) * 1000.0 / freq; }
static const D3D12_HEAP_PROPERTIES defaults = {D3D12_HEAP_TYPE_DEFAULT}, readback = {D3D12_HEAP_TYPE_READBACK};
static ID3D12Resource *made(const D3D12_HEAP_PROPERTIES &heap, D3D12_RESOURCE_DESC d, D3D12_RESOURCE_STATES state) { ID3D12Resource *r = NULL; DO(dev->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &d, state, NULL, IID_ID3D12Resource, (void **)&r)); return r; }
static D3D12_RESOURCE_DESC buffer(UINT64 size, D3D12_RESOURCE_FLAGS flags) { D3D12_RESOURCE_DESC d = {}; d.Dimension = D3D12_RESOURCE_DIMENSION_BUFFER; d.Width = size; d.Height = d.DepthOrArraySize = d.MipLevels = 1; d.SampleDesc.Count = 1; d.Layout = D3D12_TEXTURE_LAYOUT_ROW_MAJOR; d.Flags = flags; return d; }
/// One frame with only the sections named, without timestamps: the time to its fence. mask 0 is an empty list.
static double alone(Load n, int mask, unsigned seed) {
    alloc[0]->Reset(); DO(list->Reset(alloc[0], NULL)); bind(list);
    if (mask & 1) sectionA(list, n.a, seed);
    if (mask & 2) sectionC(list, n.c, seed); else barrier(list, U, D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE);
    startB(list); if (mask & 4) half(list, n.b1, seed, 0); if (mask & 8) half(list, n.b2, seed, 1); endB(list);
    double a = now(); submit(list); queue->Signal(fence, ++value); wait(value); return now() - a;
}
/// The whole frame with a timestamp around every section. `middle`: one between the two draws of the last pass, too.
static double whole(Load n, unsigned seed, UINT64 *t, bool middle) {
    alloc[0]->Reset(); DO(list->Reset(alloc[0], NULL)); bind(list);
    stamp(list, 0, 0); sectionA(list, n.a, seed); stamp(list, 0, 1); sectionC(list, n.c, seed); stamp(list, 0, 2);
    startB(list); half(list, n.b1, seed, 0); if (middle) stamp(list, 0, 3); half(list, n.b2, seed, 1); stamp(list, 0, 4); endB(list);
    if (!middle) stamp(list, 0, 3);
    for (int i = 5; i < SLOTS; i++) stamp(list, 0, i);
    resolve(list, 0);
    double a = now(); submit(list); queue->Signal(fence, ++value); wait(value); double b = now(); read(0, t); return b - a;
}
int main(int argc, char **argv) {
    begin(); unsigned base = argc > 1 ? atoi(argv[1]) : 64; int frames = argc > 2 ? atoi(argv[2]) : 40;
    HMODULE d = LoadLibraryA("d3d12.dll"); if (!d) die("d3d12.dll", GetLastError());
    PFN_D3D12_CREATE_DEVICE create = (PFN_D3D12_CREATE_DEVICE)(void *)GetProcAddress(d, "D3D12CreateDevice"); PFN_D3D12_SERIALIZE_ROOT_SIGNATURE ser = (PFN_D3D12_SERIALIZE_ROOT_SIGNATURE)(void *)GetProcAddress(d, "D3D12SerializeRootSignature");
    DO(create(NULL, D3D_FEATURE_LEVEL_12_0, IID_ID3D12Device, (void **)&dev));
    D3D12_COMMAND_QUEUE_DESC qd = {}; DO(dev->CreateCommandQueue(&qd, IID_ID3D12CommandQueue, (void **)&queue));
    for (auto &a : alloc) DO(dev->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT, IID_ID3D12CommandAllocator, (void **)&a));
    DO(dev->CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, alloc[0], NULL, IID_ID3D12GraphicsCommandList, (void **)&list)); list->Close();
    DO(dev->CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, alloc[1], NULL, IID_ID3D12GraphicsCommandList, (void **)&second)); second->Close();
    DO(dev->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_ID3D12Fence, (void **)&fence)); event_ = CreateEventA(NULL, FALSE, FALSE, NULL);
    D3D12_DESCRIPTOR_RANGE range = {D3D12_DESCRIPTOR_RANGE_TYPE_SRV, 1, 0, 0, 0}; D3D12_ROOT_PARAMETER par[4] = {};
    par[0].ParameterType = D3D12_ROOT_PARAMETER_TYPE_32BIT_CONSTANTS; par[0].Constants.Num32BitValues = 4;
    par[1].ParameterType = D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE; par[1].DescriptorTable.NumDescriptorRanges = 1; par[1].DescriptorTable.pDescriptorRanges = &range;
    par[2].ParameterType = D3D12_ROOT_PARAMETER_TYPE_UAV; par[3].ParameterType = D3D12_ROOT_PARAMETER_TYPE_SRV; par[3].Descriptor.ShaderRegister = 1;
    D3D12_ROOT_SIGNATURE_DESC rs = {4, par, 0, NULL, D3D12_ROOT_SIGNATURE_FLAG_NONE}; ID3DBlob *blob = NULL, *err = NULL;
    DO(ser(&rs, D3D_ROOT_SIGNATURE_VERSION_1, &blob, &err)); DO(dev->CreateRootSignature(0, blob->GetBufferPointer(), blob->GetBufferSize(), IID_ID3D12RootSignature, (void **)&root));
    ID3DBlob *vs = code("vs", "vs_5_0"), *pa = code("psA", "ps_5_0"), *pb = code("psB", "ps_5_0"), *cs = code("cs", "cs_5_0");
    D3D12_GRAPHICS_PIPELINE_STATE_DESC g = {}; g.pRootSignature = root; g.VS = {vs->GetBufferPointer(), vs->GetBufferSize()}; g.PS = {pa->GetBufferPointer(), pa->GetBufferSize()};
    g.PrimitiveTopologyType = D3D12_PRIMITIVE_TOPOLOGY_TYPE_TRIANGLE; g.SampleMask = ~0u; g.NumRenderTargets = 1; g.RTVFormats[0] = DXGI_FORMAT_R8G8B8A8_UNORM; g.SampleDesc.Count = 1;
    g.BlendState.RenderTarget[0].RenderTargetWriteMask = 15; g.RasterizerState.FillMode = D3D12_FILL_MODE_SOLID; g.RasterizerState.CullMode = D3D12_CULL_MODE_NONE; g.RasterizerState.DepthClipEnable = TRUE;
    DO(dev->CreateGraphicsPipelineState(&g, IID_ID3D12PipelineState, (void **)&drawA)); g.PS = {pb->GetBufferPointer(), pb->GetBufferSize()}; DO(dev->CreateGraphicsPipelineState(&g, IID_ID3D12PipelineState, (void **)&drawB));
    D3D12_COMPUTE_PIPELINE_STATE_DESC cd = {}; cd.pRootSignature = root; cd.CS = {cs->GetBufferPointer(), cs->GetBufferSize()}; DO(dev->CreateComputePipelineState(&cd, IID_ID3D12PipelineState, (void **)&compute));
    D3D12_RESOURCE_DESC td = {}; td.Dimension = D3D12_RESOURCE_DIMENSION_TEXTURE2D; td.Width = W; td.Height = H; td.DepthOrArraySize = td.MipLevels = 1; td.Format = DXGI_FORMAT_R8G8B8A8_UNORM; td.SampleDesc.Count = 1; td.Flags = D3D12_RESOURCE_FLAG_ALLOW_RENDER_TARGET;
    A = made(defaults, td, D3D12_RESOURCE_STATE_RENDER_TARGET); B = made(defaults, td, D3D12_RESOURCE_STATE_RENDER_TARGET);
    U = made(defaults, buffer(960 * 540 * 16, D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS), D3D12_RESOURCE_STATE_UNORDERED_ACCESS); back = made(readback, buffer(4 * SLOTS * 8, D3D12_RESOURCE_FLAG_NONE), D3D12_RESOURCE_STATE_COPY_DEST);
    D3D12_DESCRIPTOR_HEAP_DESC hd = {D3D12_DESCRIPTOR_HEAP_TYPE_RTV, 2, D3D12_DESCRIPTOR_HEAP_FLAG_NONE, 0}; DO(dev->CreateDescriptorHeap(&hd, IID_ID3D12DescriptorHeap, (void **)&rtvs)); rtvStep = dev->GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_RTV);
    D3D12_CPU_DESCRIPTOR_HANDLE h = rtvs->GetCPUDescriptorHandleForHeapStart(); dev->CreateRenderTargetView(A, NULL, h); h.ptr += rtvStep; dev->CreateRenderTargetView(B, NULL, h);
    hd = {D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV, 1, D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE, 0}; DO(dev->CreateDescriptorHeap(&hd, IID_ID3D12DescriptorHeap, (void **)&srvs)); dev->CreateShaderResourceView(A, NULL, srvs->GetCPUDescriptorHandleForHeapStart());
    D3D12_QUERY_HEAP_DESC qh = {D3D12_QUERY_HEAP_TYPE_TIMESTAMP, 4 * SLOTS, 0}; DO(dev->CreateQueryHeap(&qh, IID_ID3D12QueryHeap, (void **)&queries));
    DO(queue->GetTimestampFrequency(&freq)); printf("GetTimestampFrequency %llu\n", (unsigned long long)freq);
    // The calibration: two pairs a second apart, against the CPU's clock.
    LARGE_INTEGER qpf; QueryPerformanceFrequency(&qpf); UINT64 g0, c0, g1, c1; HRESULT cal = queue->GetClockCalibration(&g0, &c0); Sleep(1000); queue->GetClockCalibration(&g1, &c1);
    if (FAILED(cal)) printf("GetClockCalibration failed 0x%08lx\n", (unsigned long)cal);
    else printf("GetClockCalibration, a second apart: GPU %llu ticks at the %llu a second it names, CPU %llu ticks at QueryPerformanceFrequency's %llu\n",
        (unsigned long long)(g1 - g0), (unsigned long long)freq, (unsigned long long)(c1 - c0), (unsigned long long)qpf.QuadPart);
    UINT64 t[SLOTS]; Load warm = {base, base, base, base}; for (int i = 0; i < 20; i++) whole(warm, i, t, true);
    bool there = false;
    { // Does a resolve write anything, and does the same code get an occlusion query's result?
        UINT8 *p; D3D12_RANGE all = {0, 4 * SLOTS * 8}; DO(back->Map(0, NULL, (void **)&p)); memset(p, 0xAB, 4 * SLOTS * 8); back->Unmap(0, &all); whole(warm, 1, t, true);
        printf("TIMESTAMP after a resolve, raw: %llx %llx %llx %llx %llx (abab…: never written)\n", (unsigned long long)t[0], (unsigned long long)t[1], (unsigned long long)t[2], (unsigned long long)t[3], (unsigned long long)t[4]);
        there = t[0] != 0xABABABABABABABABull && t[4] != t[0];
        D3D12_QUERY_HEAP_DESC oh = {D3D12_QUERY_HEAP_TYPE_OCCLUSION, 1, 0}; ID3D12QueryHeap *o = NULL; DO(dev->CreateQueryHeap(&oh, IID_ID3D12QueryHeap, (void **)&o));
        alloc[0]->Reset(); DO(list->Reset(alloc[0], NULL)); bind(list); list->BeginQuery(o, D3D12_QUERY_TYPE_OCCLUSION, 0); sectionA(list, 1, 1); list->EndQuery(o, D3D12_QUERY_TYPE_OCCLUSION, 0); list->ResolveQueryData(o, D3D12_QUERY_TYPE_OCCLUSION, 0, 1, back, 0);
        submit(list); queue->Signal(fence, ++value); wait(value); read(0, t); printf("Control, an occlusion query over the full screen: %llu samples of %d\n", (unsigned long long)t[0], W * H);
    }
    printf("\nOne frame at a time, medians of %d, ms. fence: submit to fence, less an empty list. alone: each section on its own, by the fence.\n", frames);
    printf("load | fence  stamps  ratio | A: alone stamp | C: alone stamp | B1: alone stamp | B2: alone stamp | order\n");
    for (unsigned k : {1u, 3u, 8u, 20u}) {
        Load n = {base * k, base * k * 4, base * k, base * k * 5}; std::vector<double> f, s, sec[4], own[4], empty; int wrong = 0; unsigned seed = 0;
        for (int i = 0; i < frames; i++) { empty.push_back(alone(n, 0, ++seed)); for (int m = 0; m < 4; m++) own[m].push_back(alone(n, 1 << m, ++seed)); }
        for (int i = -2; i < frames; i++) {
            if (i < 0) { whole(n, ++seed, t, true); continue; }
            f.push_back(whole(n, ++seed, t, true)); s.push_back(ms(t[0], t[4])); for (int m = 0; m < 4; m++) { sec[m].push_back(ms(t[m], t[m + 1])); if (t[m + 1] < t[m]) wrong++; }
        }
        double e = median(empty), fe = median(f) - e; printf("%4u | %6.2f %6s  %5s | %5.2f %5s | %5.2f %5s | %5.2f %5s | %5.2f %5s | %s (empty list %.2f)\n", k, fe, shown(median(s), there), shown(median(s) / fe, there),
            median(own[0]) - e, shown(median(sec[0]), there), median(own[1]) - e, shown(median(sec[1]), there), median(own[2]) - e, shown(median(sec[2]), there), median(own[3]) - e, shown(median(sec[3]), there), !there ? "-" : wrong ? "BACKWARDS" : "rising", e);
    }
    Load n = {base * 8, base * 8 * 4, base * 8, base * 8 * 5}; Load n2 = {base * 3, base * 3 * 4, base * 3, base * 3 * 5};
    for (int k = 0; k < 2; k++) { // As under a frame limit: the GPU idles between frames and clocks down.
        Load l = k ? n : n2; std::vector<double> f, s; for (int i = 0; i < frames; i++) { double a = now(); f.push_back(whole(l, i, t, false)); s.push_back(ms(t[0], t[4])); while (now() - a < 33.3) Sleep(1); }
        printf("With idle time, one frame every 33.3 ms, load %d: fence %.2f, stamps %s\n", k ? 8 : 3, median(f), shown(median(s), there));
    }
    { // Two lists in two submits, the first stamp in the first and the last in the second, as engines do; three frames in flight.
        std::vector<double> s, gap, step; UINT64 done[3] = {}, prev[2] = {}; double last = 0;
        for (int i = 0; i < frames + 6; i++) {
            UINT slot = i % 3; wait(done[slot]); double arrived = now(); if (i >= 6) { read(slot, t); s.push_back(ms(t[0], t[4])); if (last) { gap.push_back(ms(prev[1], t[0])); step.push_back(arrived - last); } prev[0] = t[0]; prev[1] = t[4]; } last = arrived;
            alloc[slot]->Reset(); DO(list->Reset(alloc[slot], NULL)); bind(list); stamp(list, slot, 0); sectionA(list, n.a, i); stamp(list, slot, 1); sectionC(list, n.c, i); stamp(list, slot, 2); submit(list);
            DO(second->Reset(alloc[slot], NULL)); bind(second); startB(second); half(second, n.b1, i, 0); stamp(second, slot, 3); half(second, n.b2, i, 1); endB(second); for (int q = 4; q < SLOTS; q++) stamp(second, slot, q); resolve(second, slot); submit(second);
            queue->Signal(fence, ++value); done[slot] = value;
        }
        wait(value); printf("Two submits, three frames in flight, load 8: a frame every %.2f ms, stamps %s, from one frame's last to the next one's first %s\n", median(step), shown(median(s), there), shown(median(gap), there));
    }
    { // Two draws in one pass whose cost is swapped: does the stamp between them follow?
        for (int k = 0; k < 2; k++) { Load l = k ? Load{base, base, base * 60, base * 6} : Load{base, base, base * 6, base * 60}; std::vector<double> x, y; for (int i = 0; i < frames; i++) { whole(l, i, t, true); x.push_back(ms(t[2], t[3])); y.push_back(ms(t[3], t[4])); }
            printf("Inside one render pass, %s: before the middle stamp %s, after it %s\n", k ? "heavy draw first" : "light draw first", shown(median(x), there), shown(median(y), there)); }
    }
    { // The load jumps within one frame: how many frames later do the stamps say so?
        std::vector<double> late; for (int r = 0; r < 5; r++) { for (int i = 0; i < 6; i++) whole(n2, i, t, true); int k = 0; for (; k < 20; k++) { double f = whole(n, k, t, true); if (ms(t[0], t[4]) > f * 0.8) break; } late.push_back(k); }
        if (there) printf("A load that jumps from 3 to 8 shows in the stamps %.0f frame(s) later\n", median(late)); else printf("A load that jumps from 3 to 8 never shows in the stamps\n");
    }
    // The loop: scenes of about 4 to 30 ms at full size, a budget of 16.7 ms, without a frame limit and held to 60.
    printf("\nA dynamic resolution that goes by the stamps, budget 16.7 ms, second half of each run:\n");
    for (int held = 0; held < 2; held++) for (unsigned weight : {9u, 18u, 27u, 33u, 66u}) {
        double scale = 1, next = now(); std::vector<double> took, gpu, scales; int count = held ? 200 : 100;
        for (int i = 0; i < count; i++) {
            alloc[0]->Reset(); DO(list->Reset(alloc[0], NULL)); bind(list); D3D12_RECT part = {0, 0, (LONG)(W * scale), (LONG)(H * scale)};
            for (int q = 0; q < SLOTS; q++) { if (q == 4) { target(list, 0); list->RSSetScissorRects(1, &part); list->SetPipelineState(drawA); constants(list, base * weight, i); list->DrawInstanced(3, 1, 0, 0); } stamp(list, 0, q); }
            resolve(list, 0); double a = now(); submit(list); queue->Signal(fence, ++value); wait(value); double b = now(); read(0, t); double g = there ? ms(t[0], t[4]) : 0;
            if (i >= count / 2) { took.push_back(b - a); gpu.push_back(g); scales.push_back(scale); }
            scale = nextScale(scale, g, 1000.0 / 60); if (held) next = pause(next);
        }
        printf("  %s, scene of %4.1f ms: %5.1f ms to the fence, stamps say %5.1f, %3.0f %% of the width (lowest %3.0f)\n", held ? "held to 60" : "no limit  ", weight * 0.457 * base / 16, median(took), median(gpu), median(scales) * 100, *std::min_element(scales.begin(), scales.end()) * 100);
    }
    D3D12_FEATURE_DATA_D3D12_OPTIONS6 six = {}; HRESULT vrs = dev->CheckFeatureSupport(D3D12_FEATURE_D3D12_OPTIONS6, &six, sizeof six); printf("\nVariable rate shading: 0x%08lx, tier %d\n", (unsigned long)vrs, six.VariableShadingRateTier);
    ID3D12CommandQueue *cq = NULL; qd.Type = D3D12_COMMAND_LIST_TYPE_COMPUTE; UINT64 cf = 0; if (SUCCEEDED(dev->CreateCommandQueue(&qd, IID_ID3D12CommandQueue, (void **)&cq))) { HRESULT hr = cq->GetTimestampFrequency(&cf); printf("Compute queue: GetTimestampFrequency 0x%08lx %llu\n", (unsigned long)hr, (unsigned long long)cf); }
    printf("done\n"); fflush(stdout); ExitProcess(0);
}
