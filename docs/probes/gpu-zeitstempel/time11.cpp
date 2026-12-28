// time11.exe [base loops] [frames]: are Direct3D 11's GPU timestamps right? No window, no game. See README.md.
#define INITGUID
#include <windows.h>
#include <mmsystem.h>
#include <d3d11.h>
#include "common.h"
static ID3D11Device *dev; static ID3D11DeviceContext *ctx; static ID3D11VertexShader *vs; static ID3D11PixelShader *pa, *pb; static ID3D11ComputeShader *cs; static ID3D11RasterizerState *raster;
static ID3D11Buffer *K, *S; static ID3D11Texture2D *A, *B; static ID3D11RenderTargetView *ra, *rb; static ID3D11ShaderResourceView *sa, *ss; static ID3D11UnorderedAccessView *us; static ID3D11Query *event_;
enum { MARKS = 5 };
struct Queries { ID3D11Query *disjoint, *t[MARKS]; };
static ID3D11Query *query(D3D11_QUERY kind) { D3D11_QUERY_DESC d = {kind, 0}; ID3D11Query *q = NULL; HRESULT hr = dev->CreateQuery(&d, &q); if (FAILED(hr)) { printf("CreateQuery(%d) failed 0x%08lx\n", kind, (unsigned long)hr); return NULL; } return q; }
static void constants(unsigned loops, unsigned seed) { UINT k[4] = {loops, seed, 0, 0}; ctx->UpdateSubresource(K, 0, NULL, k, 0, 0); ctx->PSSetConstantBuffers(0, 1, &K); ctx->CSSetConstantBuffers(0, 1, &K); }
static void clearViews(void) { ID3D11ShaderResourceView *none[2] = {}; ID3D11UnorderedAccessView *nou = NULL; ctx->PSSetShaderResources(0, 2, none); ctx->CSSetShaderResources(0, 2, none); ctx->CSSetUnorderedAccessViews(0, 1, &nou, NULL); ctx->OMSetRenderTargets(0, NULL, NULL); }
static void setup(void) { D3D11_VIEWPORT port = {0, 0, (float)W, (float)H, 0, 1}; ctx->RSSetViewports(1, &port); ctx->RSSetState(raster); ctx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST); ctx->VSSetShader(vs, NULL, 0); }
static void sectionA(unsigned n, unsigned seed) { clearViews(); D3D11_RECT all = {0, 0, W, H}; ctx->RSSetScissorRects(1, &all); ctx->OMSetRenderTargets(1, &ra, NULL); ctx->PSSetShader(pa, NULL, 0); constants(n, seed); ctx->Draw(3, 0); }
static void sectionC(unsigned n, unsigned seed) { clearViews(); ctx->CSSetShader(cs, NULL, 0); ctx->CSSetShaderResources(0, 1, &sa); ctx->CSSetUnorderedAccessViews(0, 1, &us, NULL); constants(n, seed); ctx->Dispatch(120, 68, 1); }
static void startB(void) { clearViews(); ctx->OMSetRenderTargets(1, &rb, NULL); ctx->PSSetShader(pb, NULL, 0); ctx->PSSetShaderResources(1, 1, &ss); }
static void half(unsigned n, unsigned seed, int right) { D3D11_RECT r = {right ? W / 2 : 0, 0, right ? W : W / 2, H}; ctx->RSSetScissorRects(1, &r); constants(n, seed); ctx->Draw(3, 0); }
static void finish(void) { ctx->End(event_); ctx->Flush(); BOOL done = FALSE; double a = now(); while (ctx->GetData(event_, &done, sizeof done, 0) != S_OK || !done) { if (now() - a > 20000) die("event query", E_FAIL); YieldProcessor(); } }
static double alone(Load n, int mask, unsigned seed) {
    double a = now(); if (mask & 1) sectionA(n.a, seed); if (mask & 2) sectionC(n.c, seed); startB(); if (mask & 4) half(n.b1, seed, 0); if (mask & 8) half(n.b2, seed, 1); finish(); return now() - a;
}
struct Read { HRESULT disjointResult, stampResult; D3D11_QUERY_DATA_TIMESTAMP_DISJOINT d; UINT64 t[MARKS]; };
static Read read(Queries &q) {
    Read r; memset(&r, 0xAB, sizeof r); double a = now(); r.disjointResult = r.stampResult = E_NOTIMPL;
    if (q.disjoint) while ((r.disjointResult = ctx->GetData(q.disjoint, &r.d, sizeof r.d, 0)) == S_FALSE && now() - a < 500) YieldProcessor();
    for (int i = 0; i < MARKS; i++) if (q.t[i]) while ((r.stampResult = ctx->GetData(q.t[i], &r.t[i], 8, 0)) == S_FALSE && now() - a < 1000) YieldProcessor();
    return r;
}
static void mark(Queries &q, int i) { if (q.t[i]) ctx->End(q.t[i]); }
static double whole(Load n, unsigned seed, Queries &q, Read *r, bool wait = true) {
    double a = now(); if (q.disjoint) ctx->Begin(q.disjoint);
    mark(q, 0); sectionA(n.a, seed); mark(q, 1); sectionC(n.c, seed); mark(q, 2); startB(); half(n.b1, seed, 0); mark(q, 3); half(n.b2, seed, 1); mark(q, 4);
    if (q.disjoint) ctx->End(q.disjoint); if (!wait) { ctx->Flush(); return 0; }
    finish(); double b = now(); *r = read(q); return b - a;
}
static double ms(const Read &r, int a, int b) { return r.d.Frequency ? ((double)r.t[b] - (double)r.t[a]) * 1000.0 / r.d.Frequency : 0; }
int main(int argc, char **argv) {
    begin(); unsigned base = argc > 1 ? atoi(argv[1]) : 64; int frames = argc > 2 ? atoi(argv[2]) : 40;
    HMODULE d = LoadLibraryA("d3d11.dll"); if (!d) die("d3d11.dll", GetLastError()); char path[MAX_PATH]; GetModuleFileNameA(d, path, MAX_PATH); printf("d3d11.dll from %s\n", strstr(path, "system32") ? "system32: D3DMetal" : "beside the program: DXMT");
    PFN_D3D11_CREATE_DEVICE create = (PFN_D3D11_CREATE_DEVICE)(void *)GetProcAddress(d, "D3D11CreateDevice"); D3D_FEATURE_LEVEL want = D3D_FEATURE_LEVEL_11_0, got;
    DO(create(NULL, D3D_DRIVER_TYPE_HARDWARE, NULL, 0, &want, 1, D3D11_SDK_VERSION, &dev, &got, &ctx));
    ID3DBlob *c = code("vs", "vs_5_0"); DO(dev->CreateVertexShader(c->GetBufferPointer(), c->GetBufferSize(), NULL, &vs)); c = code("psA", "ps_5_0"); DO(dev->CreatePixelShader(c->GetBufferPointer(), c->GetBufferSize(), NULL, &pa));
    c = code("psB", "ps_5_0"); DO(dev->CreatePixelShader(c->GetBufferPointer(), c->GetBufferSize(), NULL, &pb)); c = code("cs", "cs_5_0"); DO(dev->CreateComputeShader(c->GetBufferPointer(), c->GetBufferSize(), NULL, &cs));
    D3D11_RASTERIZER_DESC rd = {}; rd.FillMode = D3D11_FILL_SOLID; rd.CullMode = D3D11_CULL_NONE; rd.ScissorEnable = TRUE; rd.DepthClipEnable = TRUE; DO(dev->CreateRasterizerState(&rd, &raster));
    D3D11_BUFFER_DESC kd = {16, D3D11_USAGE_DEFAULT, D3D11_BIND_CONSTANT_BUFFER, 0, 0, 0}; DO(dev->CreateBuffer(&kd, NULL, &K));
    D3D11_BUFFER_DESC sd = {960 * 540 * 16, D3D11_USAGE_DEFAULT, D3D11_BIND_SHADER_RESOURCE | D3D11_BIND_UNORDERED_ACCESS, 0, D3D11_RESOURCE_MISC_BUFFER_STRUCTURED, 16}; DO(dev->CreateBuffer(&sd, NULL, &S));
    DO(dev->CreateShaderResourceView(S, NULL, &ss)); DO(dev->CreateUnorderedAccessView(S, NULL, &us));
    D3D11_TEXTURE2D_DESC td = {(UINT)W, (UINT)H, 1, 1, DXGI_FORMAT_R8G8B8A8_UNORM, {1, 0}, D3D11_USAGE_DEFAULT, D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE, 0, 0}; DO(dev->CreateTexture2D(&td, NULL, &A)); DO(dev->CreateTexture2D(&td, NULL, &B));
    DO(dev->CreateRenderTargetView(A, NULL, &ra)); DO(dev->CreateRenderTargetView(B, NULL, &rb)); DO(dev->CreateShaderResourceView(A, NULL, &sa)); setup();
    event_ = query(D3D11_QUERY_EVENT); if (!event_) die("event query", E_FAIL); Queries q[3]; for (auto &x : q) { x.disjoint = query(D3D11_QUERY_TIMESTAMP_DISJOINT); for (auto &t : x.t) t = query(D3D11_QUERY_TIMESTAMP); }
    Read r; Load warm = {base, base, base, base}; for (int i = 0; i < 20; i++) whole(warm, i, q[0], &r);
    printf("DISJOINT: GetData 0x%08lx, Frequency %llu, Disjoint %d. TIMESTAMP: GetData 0x%08lx, raw %llx %llx %llx %llx %llx (abab…: never written)\n", (unsigned long)r.disjointResult, (unsigned long long)r.d.Frequency, r.d.Disjoint, (unsigned long)r.stampResult,
        (unsigned long long)r.t[0], (unsigned long long)r.t[1], (unsigned long long)r.t[2], (unsigned long long)r.t[3], (unsigned long long)r.t[4]);
    { ID3D11Query *o = query(D3D11_QUERY_OCCLUSION); if (o) { sectionA(1, 1); ctx->Begin(o); ctx->Draw(3, 0); ctx->End(o); UINT64 seen = 0; double a = now(); HRESULT hr; while ((hr = ctx->GetData(o, &seen, 8, 0)) == S_FALSE && now() - a < 1000) YieldProcessor(); printf("Control, an occlusion query over the full screen: GetData 0x%08lx, %llu samples of %d\n", (unsigned long)hr, (unsigned long long)seen, W * H); } }
    printf("\nOne frame at a time, medians of %d, ms. fence: first call to event query, less an empty frame. alone: each section on its own, by the event query.\n", frames);
    printf("load | fence  stamps  ratio | A: alone stamp | C: alone stamp | B1: alone stamp | B2: alone stamp | order\n");
    for (unsigned k : {1u, 3u, 8u, 20u}) {
        Load n = {base * k, base * k * 4, base * k, base * k * 5}; std::vector<double> f, s, sec[4], own[4], empty; int wrong = 0, disjoint = 0; unsigned seed = 0;
        for (int i = 0; i < frames; i++) { empty.push_back(alone(n, 0, ++seed)); for (int m = 0; m < 4; m++) own[m].push_back(alone(n, 1 << m, ++seed)); }
        for (int i = -2; i < frames; i++) {
            if (i < 0) { whole(n, ++seed, q[0], &r); continue; }
            f.push_back(whole(n, ++seed, q[0], &r)); s.push_back(ms(r, 0, 4)); if (r.d.Disjoint) disjoint++; for (int m = 0; m < 4; m++) { sec[m].push_back(ms(r, m, m + 1)); if (r.t[m + 1] < r.t[m]) wrong++; }
        }
        double e = median(empty), fe = median(f) - e; printf("%4u | %6.2f %6.2f  %5.2f | %5.2f %5.2f | %5.2f %5.2f | %5.2f %5.2f | %5.2f %5.2f | %s, disjoint %d of %d (empty frame %.2f)\n", k, fe, median(s), median(s) / fe,
            median(own[0]) - e, median(sec[0]), median(own[1]) - e, median(sec[1]), median(own[2]) - e, median(sec[2]), median(own[3]) - e, median(sec[3]), wrong ? "BACKWARDS" : "rising", disjoint, frames, e);
    }
    Load n = {base * 8, base * 8 * 4, base * 8, base * 8 * 5}, n2 = {base * 3, base * 3 * 4, base * 3, base * 3 * 5};
    for (int k = 0; k < 2; k++) {
        Load l = k ? n : n2; std::vector<double> f, s; for (int i = 0; i < frames; i++) { double a = now(); f.push_back(whole(l, i, q[0], &r)); s.push_back(ms(r, 0, 4)); while (now() - a < 33.3) Sleep(1); }
        printf("With idle time, one frame every 33.3 ms, load %d: fence %.2f, stamps %.2f\n", k ? 8 : 3, median(f), median(s));
    }
    { std::vector<double> s, step, gap; double last = 0; UINT64 before = 0;
      for (int i = 0; i < frames + 6; i++) { int slot = i % 3; if (i >= 3) { r = read(q[slot]); double t = now(); if (i >= 6) { s.push_back(ms(r, 0, 4)); step.push_back(t - last); if (r.d.Frequency) gap.push_back(((double)r.t[0] - (double)before) * 1000 / r.d.Frequency); } last = t; before = r.t[4]; } whole(n, i, q[slot], &r, false); }
      finish(); printf("Three frames in flight, load 8: a frame every %.2f ms, stamps %.2f, from one frame's last to the next one's first %.2f\n", median(step), median(s), median(gap)); }
    for (int k = 0; k < 2; k++) { Load l = k ? Load{base, base, base * 60, base * 6} : Load{base, base, base * 6, base * 60}; std::vector<double> x, y; for (int i = 0; i < frames; i++) { whole(l, i, q[0], &r); x.push_back(ms(r, 2, 3)); y.push_back(ms(r, 3, 4)); }
        printf("Inside one render pass, %s: before the middle stamp %.2f, after it %.2f\n", k ? "heavy draw first" : "light draw first", median(x), median(y)); }
    // The loop: scenes of about 4 to 30 ms at full size, a budget of 16.7 ms, without a frame limit and held to 60.
    printf("\nA dynamic resolution that goes by the stamps, budget 16.7 ms, second half of each run:\n");
    for (int held = 0; held < 2; held++) for (unsigned weight : {9u, 18u, 27u, 33u, 66u}) {
        double scale = 1, next = now(); std::vector<double> took, gpu, scales; int count = held ? 200 : 100;
        for (int i = 0; i < count; i++) {
            D3D11_RECT part = {0, 0, (LONG)(W * scale), (LONG)(H * scale)}; double a = now(); if (q[0].disjoint) ctx->Begin(q[0].disjoint);
            mark(q[0], 0); clearViews(); ctx->RSSetScissorRects(1, &part); ctx->OMSetRenderTargets(1, &ra, NULL); ctx->PSSetShader(pa, NULL, 0); constants(base * weight, i); ctx->Draw(3, 0);
            for (int k = 1; k < MARKS; k++) mark(q[0], k);
            if (q[0].disjoint) ctx->End(q[0].disjoint);
            finish(); double b = now(); r = read(q[0]); double g = ms(r, 0, 4); if (i >= count / 2) { took.push_back(b - a); gpu.push_back(g); scales.push_back(scale); }
            scale = nextScale(scale, g, 1000.0 / 60); if (held) next = pause(next);
        }
        printf("  %s, scene of %4.1f ms: %5.1f ms to the event, stamps say %5.1f, %3.0f %% of the width (lowest %3.0f)\n", held ? "held to 60" : "no limit  ", weight * 0.457 * base / 16, median(took), median(gpu), median(scales) * 100, *std::min_element(scales.begin(), scales.end()) * 100);
    }
    { // As Unreal 5 sets its clock at the start (DXMT issue 230): a timestamp, an event after it, then one look once the event is there.
        int ready = 0; std::vector<double> late;
        for (int i = 0; i < 10; i++) { ctx->End(q[0].t[0]); finish(); UINT64 v; double a = now(); HRESULT hr = ctx->GetData(q[0].t[0], &v, 8, 0); if (hr == S_OK) ready++; while (hr == S_FALSE && now() - a < 1000) hr = ctx->GetData(q[0].t[0], &v, 8, 0); late.push_back(now() - a); Sleep(5); }
        printf("A timestamp read once, right after an event query behind it was done: there in %d of 10, there after %.2f ms (median)\n", ready, median(late));
    }
    printf("done\n"); fflush(stdout); ExitProcess(0);
}
