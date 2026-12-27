// Speed and correctness of F16C, FMA and AVX2 as this process gets them. Built twice: Mach-O x86_64 and PE for Wine.
#include <immintrin.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#ifdef _WIN32
#include <windows.h>
static double now(void){LARGE_INTEGER c,f;QueryPerformanceCounter(&c);QueryPerformanceFrequency(&f);return (double)c.QuadPart/f.QuadPart;}
#else
#include <time.h>
static double now(void){return clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1e9;}
#endif
#define N 4096
static uint16_t h[N], h2[N]; static float f[N], g[N];
static float soft(uint16_t x){uint32_t s=(x&0x8000u)<<16,e=(x>>10)&31,m=x&1023,r;
 if(e==31)r=s|0x7f800000u|(m<<13)|(m?0x400000u:0);else if(e)r=s|((e+112)<<23)|(m<<13);
 else if(!m)r=s;else{e=113;while(!(m&1024)){m<<=1;e--;}r=s|(e<<23)|((m&1023)<<13);}float o;memcpy(&o,&r,4);return o;}
static void cpuid(int l,int s,unsigned*r){__asm__ volatile("cpuid":"=a"(r[0]),"=b"(r[1]),"=c"(r[2]),"=d"(r[3]):"a"(l),"c"(s));}
#define BENCH(name,count,body) do{double best=1e9;for(int r=0;r<7;r++){double t=now();for(int k=0;k<4000;k++){body __asm__ volatile("":::"memory");}t=now()-t;if(t<best)best=t;}printf("%-36s %7.3f ns\n",name,best/4000/(count)*1e9);fflush(stdout);}while(0)
int main(void){unsigned r[4];__asm__ volatile(""::"r"(h),"r"(h2),"r"(f),"r"(g):"memory");cpuid(1,0,r);unsigned c1=r[2];cpuid(7,0,r);
 printf("CPUID: AVX %d F16C %d FMA %d AVX2 %d\n",c1>>28&1,c1>>29&1,c1>>12&1,r[1]>>5&1);
 if(!(c1>>29&1)){puts("kein F16C gemeldet, Ende");return 0;}
 int bad=0,badback=0;
 for(uint32_t i=0;i<65536;i+=8){uint16_t a[8];float o[8];for(int k=0;k<8;k++)a[k]=i+k;
  _mm256_storeu_ps(o,_mm256_cvtph_ps(_mm_loadu_si128((void*)a)));
  uint16_t b[8];_mm_storeu_si128((void*)b,_mm256_cvtps_ph(_mm256_loadu_ps(o),0));
  for(int k=0;k<8;k++){float s=soft(a[k]);if(memcmp(&s,&o[k],4))bad++;if(b[k]!=a[k]&&!isnan(s))badback++;}}
 printf("alle 65536 Halbwerte: %d falsch gelesen, %d falsch zurueck\n",bad,badback);
 for(int i=0;i<N;i++){h[i]=(uint16_t)(i*13&0x7bff);f[i]=i*0.37f;}
 BENCH("vcvtph2ps ymm, aus dem Speicher",N/8,for(int i=0;i<N;i+=8)_mm256_storeu_ps(g+i,_mm256_cvtph_ps(_mm_loadu_si128((void*)(h+i)))););
 BENCH("vcvtph2ps xmm, aus dem Speicher",N/4,for(int i=0;i<N;i+=4)_mm_storeu_ps(g+i,_mm_cvtph_ps(_mm_loadl_epi64((void*)(h+i)))););
 BENCH("vcvtps2ph ymm, in den Speicher",N/8,for(int i=0;i<N;i+=8)_mm_storeu_si128((void*)(h2+i),_mm256_cvtps_ph(_mm256_loadu_ps(f+i),0)););
 BENCH("vcvtps2ph xmm, in den Speicher",N/4,for(int i=0;i<N;i+=4)_mm_storel_epi64((void*)(h2+i),_mm_cvtps_ph(_mm_loadu_ps(f+i),0)););
 BENCH("vfmadd ymm",N/8,for(int i=0;i<N;i+=8)_mm256_storeu_ps(g+i,_mm256_fmadd_ps(_mm256_loadu_ps(f+i),_mm256_set1_ps(1.5f),_mm256_loadu_ps(f+i))););
 BENCH("vmul+vadd ymm",N/8,for(int i=0;i<N;i+=8)_mm256_storeu_ps(g+i,_mm256_add_ps(_mm256_mul_ps(_mm256_loadu_ps(f+i),_mm256_set1_ps(1.5f)),_mm256_loadu_ps(f+i))););
 BENCH("Vergleich: load+store ymm",N/8,for(int i=0;i<N;i+=8)_mm256_storeu_ps(g+i,_mm256_loadu_ps(f+i)););
 BENCH("Vergleich: Umrechnung in C, je Wert",N,for(int i=0;i<N;i++)g[i]=soft(h[i]););
 return 0;}
