/* attn_check.c - dev-only host check of the fused attention kernel.
 * Builds a synthetic Q/K/V, runs the exact emitted A64 kernel natively, and
 * compares the context with a C softmax reference.  Never part of the product.
 */
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <sys/mman.h>
#include "attn.h"
extern void bench_call(const void*, uint64_t, uint32_t*);
static void *fm(uintptr_t a,size_t n,int p){void*q=mmap((void*)a,n,p,MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED_NOREPLACE,-1,0);if(q==MAP_FAILED){perror("mmap");exit(1);}return q;}
static void putf(uint64_t base,uint32_t w,float v){uint32_t b;memcpy(&b,&v,4);uint64_t *p=(uint64_t*)(base+(uint64_t)w*8);*p=0x7FF800000000F87FULL|((uint64_t)b<<16);}
static float getf(uint64_t base,uint32_t w){uint64_t v=*(uint64_t*)(base+(uint64_t)w*8);uint32_t b=(uint32_t)(v>>16);float f;memcpy(&f,&b,4);return f;}
int main(void){
  const uint64_t G=0x44000000ULL, SC=0x5FD80000ULL;
  fm(G,0x100000,PROT_READ|PROT_WRITE); fm(SC,0x10000,PROT_READ|PROT_WRITE);
  const int D=64,N=4;
  float q[D],k[N][D],v[N][D];
  srand(7);
  for(int i=0;i<D;i++)q[i]=(rand()/(float)RAND_MAX-0.5f)*2;
  for(int j=0;j<N;j++)for(int i=0;i<D;i++){k[j][i]=(rand()/(float)RAND_MAX-0.5f)*2;v[j][i]=(rand()/(float)RAND_MAX-0.5f)*2;}
  for(int i=0;i<D;i++)putf(G,0x1000+i,q[i]);
  for(int j=0;j<N;j++)for(int i=0;i<D;i++){putf(G,0x2000+j*D+i,k[j][i]);putf(G,0x3000+j*D+i,v[j][i]);}
  uint32_t *c=mmap(NULL,4096,PROT_READ|PROT_WRITE|PROT_EXEC,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
  memcpy(c,attn_code,sizeof attn_code);__builtin___clear_cache((char*)c,(char*)c+sizeof attn_code);
  uint32_t regs[16]={0};regs[1]=0x1000;regs[2]=0x2000;regs[3]=0x3000;regs[4]=N;regs[5]=D;regs[6]=0x4000;
  bench_call(c,G,regs);
  float sc[N],mx=-INFINITY;for(int j=0;j<N;j++){float s=0;for(int i=0;i<D;i++)s+=q[i]*k[j][i];sc[j]=s/sqrtf((float)D);if(sc[j]>mx)mx=sc[j];}
  float sum=0,e[N];for(int j=0;j<N;j++){e[j]=expf(sc[j]-mx);sum+=e[j];}
  float ref[D];for(int i=0;i<D;i++){float s=0;for(int j=0;j<N;j++)s+=(e[j]/sum)*v[j][i];ref[i]=s;}
  double worst=0;for(int i=0;i<D;i++){float got=getf(G,0x4000+i);double d=fabs(got-ref[i]);if(d>worst)worst=d;}
  printf("attn_check: max abs diff %.3g\n",worst);
  return worst>2e-5;
}
