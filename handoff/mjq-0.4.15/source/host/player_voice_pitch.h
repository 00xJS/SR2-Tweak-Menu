/* Include after logf, before register_api. Integration: register
 {"voice_pitch", l_voice_pitch}; call vp_install() once after game hooks settle.
 No disk banks, wavebank changes, shared pointer swaps or cue stops. */
typedef HRESULT (__stdcall *vp_create_t)(void*,void*,DWORD,DWORD,DWORD,void**);
typedef HRESULT (__stdcall *vp_var_t)(void*,WORD,float);
typedef struct { void *engine,*stock,*bank; unsigned char *data; DWORD size; const void *source; DWORD source_size, fingerprint; } vp_bank_t;
static vp_bank_t vp_banks[64];
static int vp_count, vp_installed, vp_lock_ready;
static DWORD vp_routed[128];
static volatile LONG vp_enabled;
static CRITICAL_SECTION vp_lock;
static unsigned vp_u16(const unsigned char *p) { return p[0]|p[1]<<8; }
static DWORD vp_u32(const unsigned char *p) { DWORD v; memcpy(&v,p,4); return v; }
static void vp_put32(unsigned char *p,DWORD v) { memcpy(p,&v,4); }
static int vp_owner(DWORD channel) {
 DWORD p=*(DWORD*)0x21703D4;
 if(!p) return 0;
 DWORD actor=*(DWORD*)(p+0x44); if(!actor||actor==0xFFFFFFFF)return 0;
 DWORD gen=*(DWORD*)(channel+0xB4);
 DWORD slot=(channel-0xEEB8F8)/0x19C;
 if(slot>=128 || !gen || *(DWORD*)channel==0xFFFFFFFF || *(DWORD*)(channel+0xA4)!=1) return 0;
 DWORD handle=(gen<<8)|slot;
 unsigned n=*(DWORD*)0x1450408; if(n>32)n=32;
 for(unsigned i=0;i<n;i++) {DWORD r=0x27D83C8+i*0x18;
   if(*(DWORD*)r==actor && *(DWORD*)(r+8)==handle)return 1;}
 for(unsigned i=0;i<16;i++) {DWORD r=0x2E7CC60+i*0x24;
   if((*(BYTE*)(r+0x1C)&1) && *(DWORD*)(r+4)==1 && *(DWORD*)r==actor && *(DWORD*)(r+0x10)==handle)return 1;}
 return 0;
}
/* Build exactly the supported simple-sound layout. The cloned bank gets its
 own bank name; the separate 64-byte wavebank reference stays byte-identical. */
static unsigned char *vp_clone(const unsigned char *src,DWORD size,DWORD *outsize) {
 if(size<0xCA || memcmp(src,"SDBK\x2c\0\x2b\0",8))return NULL;
 unsigned nc=vp_u16(src+0x13),ns=vp_u16(src+0x1C);
 DWORD so=vp_u32(src+0x46),co=vp_u32(src+0x22);
 if(!nc||!ns||vp_u16(src+0x15)||src[0x1B]!=1||so<0xCA||co!=so+ns*12||co+nc*5!=size)return NULL;
 const char *name=(const char*)src+0x4A;
 const char *allowed[]={"SR2_VOC_WM","SR2_VOC_BM","SR2_VOC_HM","SR2_VOC_WF","SR2_VOC_BF","SR2_VOC_HF"};
 int match=0;for(int i=0;i<6;i++)if(!strcmp(name,allowed[i]))match=1;
 if(!match)return NULL;
 DWORD total=size+ns*7; unsigned char *d=(unsigned char*)HeapAlloc(GetProcessHeap(),0,total);
 if(!d)return NULL;
 memcpy(d,src,so); memset(d+0x4A,0,64);
 _snprintf_s((char*)d+0x4A,64,_TRUNCATE,"TWK_%s",name);
 for(unsigned i=0;i<ns;i++) {const unsigned char *s=src+so+i*12;unsigned char *t=d+so+i*19;
   if(s[0]!=0||vp_u16(s+7)!=12||s[11]!=0)goto bad;
   memcpy(t,s,12);t[0]=2;t[7]=19;t[8]=0;
   t[12]=7;t[13]=0;t[14]=1;vp_put32(t+15,0xD3);
 }
 for(unsigned i=0;i<nc;i++){const unsigned char *s=src+co+i*5;DWORD v=vp_u32(s+1);
   if(s[0]!=4||v<so||v>=co||(v-so)%12)goto bad;
   unsigned char *t=d+so+ns*19+i*5;t[0]=4;vp_put32(t+1,so+(v-so)/12*19);
 }
 vp_put32(d+0x22,so+ns*19);*outsize=total;return d;
 bad:HeapFree(GetProcessHeap(),0,d);return NULL;
}
static DWORD vp_fingerprint(const unsigned char *p,DWORD n){DWORD h=2166136261u;for(DWORD i=0;i<n;i++)h=(h^p[i])*16777619u;return h;}
static void *vp_choose_locked(DWORD channel,DWORD row) {
 void *stock=*(void**)(row+0xC);
 if(!vp_enabled||!vp_owner(channel))return stock;
 void *engine=*(void**)0x2526B48; void *chosen=stock;
 const unsigned char *source=*(unsigned char**)(row+8); DWORD size=*(DWORD*)(row+4);
 if(!source||size<0xCA||size>4000000)goto done;
 DWORD fingerprint=vp_fingerprint(source,size);
 for(int i=0;i<vp_count;i++)if(vp_banks[i].engine==engine&&vp_banks[i].stock==stock&&vp_banks[i].source==source&&vp_banks[i].source_size==size&&vp_banks[i].fingerprint==fingerprint&&vp_banks[i].data) {chosen=vp_banks[i].bank;goto done;}
 if(!engine||!stock||vp_count>=64)goto done;
 DWORD newsize=0;
 unsigned char *data=vp_clone(*(unsigned char**)(row+8),size,&newsize);
 if(!data)goto done;
 void *bank=NULL;vp_create_t create=(vp_create_t)(*(DWORD**)engine)[9];
 HRESULT hr=create(engine,data,newsize,0,0,&bank);
 if(FAILED(hr)||!bank){HeapFree(GetProcessHeap(),0,data);goto done;}
 vp_banks[vp_count].engine=engine;vp_banks[vp_count].stock=stock;
 vp_banks[vp_count].source=source;vp_banks[vp_count].source_size=size;vp_banks[vp_count].fingerprint=fingerprint;
 vp_banks[vp_count].bank=bank;vp_banks[vp_count].data=data;vp_banks[vp_count].size=newsize;vp_count++;
 chosen=bank;
 done:if(chosen!=stock)vp_routed[(channel-0xEEB8F8)/0x19C]=*(DWORD*)(channel+0xB4);return chosen;
}
static void * __stdcall vp_choose(DWORD channel,DWORD row){
 void *stock=*(void**)(row+0xC),*chosen=stock;
 __try {
  EnterCriticalSection(&vp_lock);
  __try {chosen=vp_choose_locked(channel,row);}
  __finally {LeaveCriticalSection(&vp_lock);}
 } __except(EXCEPTION_EXECUTE_HANDLER) {chosen=stock;}
 return chosen;
}
static DWORD vp_return1=0x481FD4,vp_return2=0x482114;
static __declspec(naked) void vp_thunk1(void){__asm {
 pushfd
 pushad
 push esi
 push edi
 call vp_choose
 mov [esp+28],eax
 popad
 popfd
 mov edx,[eax]
 jmp dword ptr [vp_return1]
}}
static __declspec(naked) void vp_thunk2(void){__asm {
 pushfd
 pushad
 push esi
 push edi
 call vp_choose
 mov [esp+28],eax
 popad
 popfd
 mov ecx,[eax]
 jmp dword ptr [vp_return2]
}}
static int vp_patch(DWORD at,void *to,const BYTE expected[5]){
 if(memcmp((void*)at,expected,5))return 0;
 DWORD old;if(!VirtualProtect((void*)at,5,PAGE_EXECUTE_READWRITE,&old))return 0;
 *(BYTE*)at=0xE9;*(DWORD*)(at+1)=(DWORD)to-at-5;
 FlushInstructionCache(GetCurrentProcess(),(void*)at,5);VirtualProtect((void*)at,5,old,&old);return 1;
}
static int vp_install(void){
 if(vp_installed)return 1;
 const BYTE a[]={0x8B,0x46,0x0C,0x8B,0x10},b[]={0x8B,0x46,0x0C,0x8B,0x08};
 if(memcmp((void*)0x481FCF,a,5)||memcmp((void*)0x48210F,b,5))return 0;
 if(!vp_lock_ready){InitializeCriticalSection(&vp_lock);vp_lock_ready=1;}
 if(!vp_patch(0x481FCF,vp_thunk1,a))return 0;
 if(!vp_patch(0x48210F,vp_thunk2,b)){
  BYTE own[5]={0xE9};*(DWORD*)(own+1)=(DWORD)vp_thunk1-0x481FCF-5;
  if(!memcmp((void*)0x481FCF,own,5)){
   DWORD old;if(VirtualProtect((void*)0x481FCF,5,PAGE_EXECUTE_READWRITE,&old)){
    memcpy((void*)0x481FCF,a,5);FlushInstructionCache(GetCurrentProcess(),(void*)0x481FCF,5);
    VirtualProtect((void*)0x481FCF,5,old,&old);
   }
  }
  return 0;
 }
 vp_installed=1;return 1;
}
/* Returns availability. The Lua owner tracker supplies all generation-checked
 active handles; only cues created from our private bank can consume the RPC.
 Retain clone bytes/banks until process exit: XACT owns live cue references,
 so disabling never destroys a bank, interrupts dialogue, or touches NPC cues. */
static int l_voice_pitch(lua_State *s){
 float semitones=(float)luaL_optnumber(s,1,0);
 if(semitones!=semitones || semitones < -12 || semitones > 12)return luaL_error(s,"voice pitch range is -12 to +12 semitones");
 if(!vp_installed&&!vp_install()){lua_pushboolean(s,0);return 1;}
 InterlockedExchange(&vp_enabled,semitones!=0);
 int have_handle=lua_gettop(s)>1;
 lua_pushboolean(s,1);
 if(have_handle){
  DWORD handle=(DWORD)luaL_checkinteger(s,2),slot=handle&255,gen=handle>>8;
  int private_cue=slot<128&&gen&&vp_routed[slot]==gen&&*(DWORD*)(0xEEB8F8+slot*0x19C+0xB4)==gen&&*(DWORD*)(0xEEB8F8+slot*0x19C+8)!=0;
  lua_pushboolean(s,private_cue);return 2;
 }
 return 1;
}
