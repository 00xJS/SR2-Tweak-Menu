#include <windows.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <assert.h>
#include "lua.h"
#include "lauxlib.h"
#include "player_voice_pitch.h"
static int creates;
static HRESULT __stdcall fake_create(void *engine,void *data,DWORD size,DWORD flags,DWORD alloc,void **out){
 assert(engine&&data&&size>0&&flags==0&&alloc==0);creates++;*out=(void*)(0x10000000+creates*16);return S_OK;
}
static void map_at(DWORD at,DWORD size){
 for(DWORD page=at;page<at+size;page+=0x1000){
  MEMORY_BASIC_INFORMATION b={0};VirtualQuery((void*)page,&b,sizeof b);
  if(b.State==MEM_COMMIT){
   fprintf(stderr,"test address %08X already contains process data\n",page);
   assert(0);
  }
  void *p=VirtualAlloc((void*)page,0x1000,b.State==MEM_FREE?MEM_RESERVE|MEM_COMMIT:MEM_COMMIT,PAGE_READWRITE);
  if(p!=(void*)page)fprintf(stderr,"map %08X failed: error %lu\n",page,GetLastError());
  assert(p==(void*)page);
 }
}
int main(void){
 map_at(0xEE0000,0x20000);map_at(0x1450000,0x10000);map_at(0x2170000,0x10000);
 map_at(0x2520000,0x10000);map_at(0x27D0000,0x10000);map_at(0x2E70000,0x10000);
 DWORD player[0x50]={0};DWORD vt[10]={0};vt[9]=(DWORD)fake_create;DWORD engine=(DWORD)vt;
 *(DWORD*)0x21703D4=(DWORD)player;*(DWORD*)((BYTE*)player+0x44)=123;
 *(DWORD*)0x2526B48=(DWORD)&engine;
 DWORD ch=0xEEB8F8;*(DWORD*)(ch+0xB4)=7;*(DWORD*)(ch+0xA4)=1;
 *(DWORD*)0x1450408=1;*(DWORD*)0x27D83C8=123;*(DWORD*)0x27D83D0=7<<8;
 InitializeCriticalSection(&vp_lock);vp_lock_ready=1;vp_enabled=1;

 const char *names[]={"WM","BM","HM","WF","BF","HF"};
 for(int k=0;k<6;k++){
  char path[300];sprintf_s(path,sizeof path,"C:/Users/User/Documents/SR-ModWork/sr2/game/audio/SR2_VOC_%s.xsb",names[k]);
  FILE *f=NULL;fopen_s(&f,path,"rb");assert(f);fseek(f,0,SEEK_END);long z=ftell(f);rewind(f);
  unsigned char *src=malloc(z);assert(fread(src,1,z,f)==(size_t)z);fclose(f);
  DWORD nz=0;unsigned char *d=vp_clone(src,z,&nz);assert(d);
  DWORD so=vp_u32(src+0x46),co=vp_u32(src+0x22),nco=vp_u32(d+0x22);unsigned ns=vp_u16(src+0x1C),nc=vp_u16(src+0x13);
  assert(nz==(DWORD)z+ns*7 && !memcmp(src+0x8A,d+0x8A,so-0x8A));
  assert(!strncmp((char*)d+0x4A,"TWK_SR2_VOC_",11));
  for(unsigned i=0;i<ns;i++){
   unsigned char restored[12];memcpy(restored,d+so+i*19,12);restored[0]=0;restored[7]=12;
   assert(!memcmp(restored,src+so+i*12,12));
   assert(vp_u16(d+so+i*19+12)==7 && d[so+i*19+14]==1 && vp_u32(d+so+i*19+15)==0xD3);
  }
  for(unsigned i=0;i<nc;i++)assert((vp_u32(src+co+i*5+1)-so)/12==(vp_u32(d+nco+i*5+1)-so)/19);
  if(k==0){
   DWORD row[8]={0};row[1]=z;row[2]=(DWORD)src;row[3]=0x44444444;
   void *routed=vp_choose(ch,(DWORD)row);assert(routed!=(void*)row[3]&&creates==1&&vp_routed[0]==7);
   assert(vp_choose(ch,(DWORD)row)==routed&&creates==1);
   *(DWORD*)0x27D83C8=456;assert(vp_choose(ch,(DWORD)row)==(void*)row[3]&&creates==1);
   *(DWORD*)0x27D83C8=123;*(DWORD*)(ch+0xB4)=8;assert(vp_choose(ch,(DWORD)row)==(void*)row[3]&&creates==1);
   *(DWORD*)(ch+0xB4)=7;vp_enabled=0;assert(vp_choose(ch,(DWORD)row)==(void*)row[3]&&creates==1);vp_enabled=1;
   src[so+3]^=1;assert(vp_choose(ch,(DWORD)row)!=routed&&creates==2);src[so+3]^=1;
   printf("PASS private routing: player only, full generation, cache reuse, metadata generation, disable fallback\n");
  }
  d[0]=0;DWORD no;assert(vp_clone(d,nz,&no)==NULL);
  HeapFree(GetProcessHeap(),0,d);free(src);
  printf("PASS %s: %u sounds/%u cues, stock wave refs and sound attributes unchanged\n",names[k],ns,nc);
 }
 return 0;
}
