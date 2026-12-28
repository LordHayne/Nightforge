// Own rebuild of the pattern: complex multiply-add of half-float spectra (partitioned convolution), one sound block of
// 1024 samples at 48 kHz (21.3 ms), 4 s of reverb, 6 channels. AVX+F16C against plain SSE without F16C.
#include <immintrin.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#define BINS 1024
#define PARTS 188
#define CH 6
static double now(void){return clock_gettime_nsec_np(CLOCK_UPTIME_RAW)/1e6;}
__attribute__((target("avx2,f16c,fma"))) static void avx(const uint16_t*x,const uint16_t*h,float*o){
 for(int i=0;i<BINS*2;i+=16){__m256 a=_mm256_cvtph_ps(_mm_loadu_si128((void*)(x+i))),b=_mm256_cvtph_ps(_mm_loadu_si128((void*)(x+i+8)));
  __m256 c=_mm256_cvtph_ps(_mm_loadu_si128((void*)(h+i))),d=_mm256_cvtph_ps(_mm_loadu_si128((void*)(h+i+8)));
  _mm256_storeu_ps(o+i,_mm256_fmadd_ps(a,c,_mm256_fnmadd_ps(b,d,_mm256_loadu_ps(o+i))));
  _mm256_storeu_ps(o+i+8,_mm256_fmadd_ps(a,d,_mm256_fmadd_ps(b,c,_mm256_loadu_ps(o+i+8))));}}
static inline __m128 hf(__m128i v){__m128i e=_mm_unpacklo_epi16(v,_mm_setzero_si128());__m128i m=_mm_and_si128(e,_mm_set1_epi32(0x7fff)),s=_mm_slli_epi32(_mm_and_si128(e,_mm_set1_epi32(0x8000)),16);
 return _mm_or_ps(_mm_mul_ps(_mm_castsi128_ps(_mm_slli_epi32(m,13)),_mm_castsi128_ps(_mm_set1_epi32(0x77800000))),_mm_castsi128_ps(s));}
static void sse(const uint16_t*x,const uint16_t*h,float*o){for(int i=0;i<BINS*2;i+=8){
  __m128 a=hf(_mm_loadl_epi64((void*)(x+i))),b=hf(_mm_loadl_epi64((void*)(x+i+4))),c=hf(_mm_loadl_epi64((void*)(h+i))),d=hf(_mm_loadl_epi64((void*)(h+i+4)));
  _mm_storeu_ps(o+i,_mm_add_ps(_mm_loadu_ps(o+i),_mm_sub_ps(_mm_mul_ps(a,c),_mm_mul_ps(b,d))));
  _mm_storeu_ps(o+i+4,_mm_add_ps(_mm_loadu_ps(o+i+4),_mm_add_ps(_mm_mul_ps(a,d),_mm_mul_ps(b,c))));}}
__attribute__((target("avx,f16c"))) static void back(const float*o,uint16_t*x){for(int i=0;i<BINS*2;i+=8)_mm_storeu_si128((void*)(x+i),_mm256_cvtps_ph(_mm256_loadu_ps(o+i),0));}
int main(void){size_t n=(size_t)BINS*2*PARTS*CH;uint16_t*x=malloc(n*2),*h=malloc(n*2);float*o=calloc(BINS*2*CH,4);uint16_t*w=malloc(BINS*4*CH);
 for(size_t i=0;i<n;i++){x[i]=0x3000+(i*7&0x7ff);h[i]=0x2c00+(i*11&0x7ff);}
 for(int k=0;k<3;k++){double best=1e9;for(int r=0;r<60;r++){double t=now();
   for(int c=0;c<CH;c++){if(k==2){back(o+c*BINS*2,w+c*BINS*2);continue;}for(int p=0;p<PARTS;p++){size_t q=((size_t)c*PARTS+p)*BINS*2;(k?sse:avx)(x+q,h+q,o+c*BINS*2);}}
   __asm__ volatile(""::"r"(o),"r"(w):"memory");t=now()-t;if(t<best)best=t;}
  printf("%-34s %.3f ms je Tonblock (21,3 ms) = %.1f %%\n",k==0?"Hall mit AVX+F16C":k==1?"Hall ohne F16C (SSE)":"Zurueckschreiben (vcvtps2ph)",best,best/21.333*100);}
 return 0;}
