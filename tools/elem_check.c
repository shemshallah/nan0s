/* elem_check.c - dev-only host check of the native RMSNorm/SwiGLU/add kernels. */
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <sys/mman.h>
#include "rms.h"
#include "swiglu.h"
#include "add.h"
extern void bench_call(const void*, uint64_t, uint32_t*);
static void *fm(uintptr_t a,size_t n,int p){void*q=mmap((void*)a,n,p,MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED_NOREPLACE,-1,0);if(q==MAP_FAILED){perror("mmap");exit(1);}return q;}
static void putf(uint64_t base,uint32_t w,float v){uint32_t b;memcpy(&b,&v,4);uint64_t *p=(uint64_t*)(base+(uint64_t)w*8);*p=0x7FF800000000F87FULL|((uint64_t)b<<16);}
static float getf(uint64_t base,uint32_t w){uint64_t v=*(uint64_t*)(base+(uint64_t)w*8);uint32_t b=(uint32_t)(v>>16);float f;memcpy(&f,&b,4);return f;}
static uint32_t *mkcode(const uint32_t *src,size_t n){uint32_t *c=mmap(NULL,8192,PROT_READ|PROT_WRITE|PROT_EXEC,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);memcpy(c,src,n);__builtin___clear_cache((char*)c,(char*)c+n);return c;}
int main(void){
  const uint64_t G=0x44000000ULL; fm(G,0x100000,PROT_READ|PROT_WRITE);
  const int N=576; float x[N],w[N]; srand(11);
  for(int i=0;i<N;i++){x[i]=(rand()/(float)RAND_MAX-0.5f)*4;w[i]=0.5f+(rand()/(float)RAND_MAX);}
  for(int i=0;i<N;i++){putf(G,0x1000+i,x[i]);putf(G,0x2000+i,w[i]);}
  uint32_t *c=mkcode(rms_code,sizeof rms_code);
  uint32_t regs[16]={0};regs[1]=0x1000;regs[2]=0x2000;regs[3]=N;regs[4]=0x3727C5ACu;regs[5]=0x3000;
  bench_call(c,G,regs);
  float lane[4]={0,0,0,0};for(int i=0;i<N;i++)lane[i&3]+=x[i]*x[i];
  float ss=(lane[0]+lane[1])+(lane[2]+lane[3]);
  float rms=sqrtf(ss/(float)N+1e-5f);
  double wr=0;for(int i=0;i<N;i++){float ref=(x[i]/rms)*w[i];double d=fabs(getf(G,0x3000+i)-ref);if(d>wr)wr=d;}
  printf("rms_check: max abs diff %.3g\n",wr);

  const int M=1536; float g[M],u[M]; srand(3);
  for(int i=0;i<M;i++){g[i]=(rand()/(float)RAND_MAX-0.5f)*10;u[i]=(rand()/(float)RAND_MAX-0.5f)*2;}
  for(int i=0;i<M;i++){putf(G,0x1000+i,g[i]);putf(G,0x2000+i,u[i]);}
  c=mkcode(swiglu_code,sizeof swiglu_code);
  regs[1]=0x1000;regs[2]=0x2000;regs[3]=M;bench_call(c,G,regs);
  double ws=0;for(int i=0;i<M;i++){float ref=g[i]/(1.0f+expf(-g[i]))*u[i];double d=fabs(getf(G,0x1000+i)-ref);if(d>ws)ws=d;}
  printf("swiglu_check: max abs diff %.3g\n",ws);

  float *src=(float*)malloc(M*4);for(int i=0;i<M;i++)src[i]=(rand()/(float)RAND_MAX-0.5f);
  for(int i=0;i<M;i++){putf(G,0x1000+i,g[i]);putf(G,0x2000+i,src[i]);}
  c=mkcode(add_code,sizeof add_code);
  regs[1]=0x1000;regs[2]=0x2000;regs[3]=M;bench_call(c,G,regs);
  double wa=0;for(int i=0;i<M;i++){float ref=g[i]+src[i];double d=fabs(getf(G,0x1000+i)-ref);if(d>wa)wa=d;}
  printf("add_check: max abs diff %.3g\n",wa);
  return wr>2e-6||ws>3e-5||wa>1e-6;
}
