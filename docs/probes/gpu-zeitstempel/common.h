// Shared by both probes: shaders, clock, medians.
#pragma once
#include <windows.h>
#include <d3dcommon.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <algorithm>
#include <vector>
#include <string>
static const int W = 1920, H = 1080;
// Section A: a full-screen draw into target A. C: a compute pass that reads A. B1 and B2: two draws in ONE render pass into
// target B, left and right half, that read what C wrote. Each depends on the one before, so nothing can overlap.
static const char shaders[] =
"cbuffer K : register(b0) { uint loops; uint seed; uint pad0; uint pad1; };\n"
"Texture2D<float4> a : register(t0); StructuredBuffer<float4> s : register(t1); RWStructuredBuffer<float4> u : register(u0);\n"
"float4 burn(float4 v) { for (uint i = 0; i < loops; i++) v = sin(v * 1.7 + float4(0.1, 0.2, 0.3, 0.4) * (i & 7)); return v; }\n"
"float4 vs(uint i : SV_VertexID) : SV_Position { return float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0.5, 1); }\n"
"float4 psA(float4 p : SV_Position) : SV_Target { return burn(float4(p.xy * 0.001, seed * 0.01, 1)) * 0.5 + 0.5; }\n"
"float4 psB(float4 p : SV_Position) : SV_Target { uint2 q = uint2(p.xy); return burn(s[(q.y / 2) * 960 + q.x / 2] + p.xyxy * 0.001) * 0.5 + 0.5; }\n"
"[numthreads(8, 8, 1)] void cs(uint3 t : SV_DispatchThreadID) { if (t.x < 960 && t.y < 540) u[t.y * 960 + t.x] = burn(a.Load(int3(t.xy * 2, 0)) + seed * 0.01); }\n";
static void die(const char *what, HRESULT hr) { printf("FAILED %s 0x%08lx\n", what, (unsigned long)hr); fflush(stdout); ExitProcess(1); }
#define DO(x) do { HRESULT hr_ = (x); if (FAILED(hr_)) die(#x, hr_); } while (0)
static LONG WINAPI crashed(EXCEPTION_POINTERS *e) {
    printf("CRASH 0x%08lx at %p\n", (unsigned long)e->ExceptionRecord->ExceptionCode, e->ExceptionRecord->ExceptionAddress); fflush(stdout); ExitProcess(3);
}
typedef HRESULT (WINAPI *Compile)(LPCVOID, SIZE_T, LPCSTR, const void *, void *, LPCSTR, LPCSTR, UINT, UINT, ID3DBlob **, ID3DBlob **);
static ID3DBlob *code(const char *entry, const char *profile) {
    static Compile compile;
    if (!compile) { HMODULE m = LoadLibraryA("d3dcompiler_47.dll"); if (m) compile = (Compile)(void *)GetProcAddress(m, "D3DCompile"); if (!compile) die("d3dcompiler_47", E_FAIL); }
    ID3DBlob *blob = NULL, *errors = NULL;
    HRESULT hr = compile(shaders, sizeof shaders - 1, "probe", NULL, NULL, entry, profile, 0, 0, &blob, &errors);
    if (FAILED(hr)) { if (errors) printf("%s\n", (char *)errors->GetBufferPointer()); die(entry, hr); }
    return blob;
}
static double now(void) { static LARGE_INTEGER f; LARGE_INTEGER t; if (!f.QuadPart) QueryPerformanceFrequency(&f); QueryPerformanceCounter(&t); return t.QuadPart * 1000.0 / f.QuadPart; }
static double median(std::vector<double> v) { if (v.empty()) return -1; std::sort(v.begin(), v.end()); return v[v.size() / 2]; }
/// "none" where the driver never wrote a stamp: a number made of the buffer's old contents would look like one.
[[maybe_unused]] static const char *shown(double v, bool written) { static char text[16][24]; static int at; char *t = text[at++ % 16]; if (written) snprintf(t, 24, "%.2f", v); else snprintf(t, 24, "none"); return t; }
struct Load { unsigned a, c, b1, b2; };
/// Until the next beat of a 60 frame limit.
static double pause(double next) { next += 1000.0 / 60; if (next < now()) return now(); while (next - now() > 2) Sleep(1); while (now() < next) YieldProcessor(); return next; }
/// A plain dynamic resolution, as games have it: the GPU time of the last frame, a budget, and the share of the width and height
/// to draw next, 0.5 to 1. No GPU time (0) reads as a GPU with nothing to do.
static double nextScale(double scale, double gpu, double budget) { double want = gpu > 0 ? scale * sqrt(budget * 0.95 / gpu) : 1; want = scale + (want - scale) * 0.5; return want < 0.5 ? 0.5 : want > 1 ? 1 : want; }
static void begin(void) {
    setvbuf(stdout, NULL, _IONBF, 0); SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX); SetUnhandledExceptionFilter(crashed);
    timeBeginPeriod(1);
}
