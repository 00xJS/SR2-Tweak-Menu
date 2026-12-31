/* Native table-backed SR1 gait selection. No dynamic loader or definition clones. */
#ifndef SR1_GAIT_HOST_H
#define SR1_GAIT_HOST_H
#include "gait_event_aliases.h"
typedef unsigned (__cdecl *sg_resolver)(unsigned,unsigned,unsigned);
static unsigned sg_human,sg_actor,sg_owner,sg_identity,sg_mask;
static int sg_installed;
static void *sg_trampoline;
static unsigned char sg_patch[5];
static const unsigned char sg_expected[5]={0x53,0x8B,0x5C,0x24,0x0C};
static const unsigned sg_from[11]={31,85,92,114,118,115,116,123,127,124,125};
static const unsigned sg_to[11]={0,90,78,93,94,95,96,97,481,482,483};
static unsigned sg_file(const char *name)
{
 unsigned result;
 __asm {
  mov ecx,name
  mov eax,0x00CEC2A0
  call eax
  mov result,eax
 }
 return result;
}
static int sg_event_match(unsigned record,const sg_event_alias *a)
{
 unsigned count=*(unsigned *)(record+0x10),ptr=*(unsigned *)(record+0x14),i,id;
 unsigned allocated=*(unsigned *)0x024EC96C,names=*(unsigned *)0x024EC968;
 if(count!=a->n || allocated>3250 || names>71 || ptr<0x024EC970 ||
  ((ptr-0x024EC970)&7) || ptr>0x024EC970+allocated*8 ||
  count>(0x024EC970+allocated*8-ptr)/8)return 0;
 for(i=0;i<count;i++) {
  id=*(unsigned *)(ptr+i*8);
  if(id>=names || strncmp((char *)(0x0251EB00+id*32),a->names[i],32) ||
   *(unsigned *)(ptr+i*8+4)!=a->frames[i]*160)return 0;
 }
 return 1;
}
static int sg_bind_events(void)
{
 unsigned i,source,target,sr,tr,count=*(unsigned *)0x024E1864;
 if(count>5600)return 0;
 for(i=0;i<sizeof(sg_aliases)/sizeof(sg_aliases[0]);i++) {
  source=sg_file(sg_aliases[i].source);target=sg_file(sg_aliases[i].target);
  if(source>=count || target>=count)return 0;
  sr=0x024F2F00+source*32;tr=0x024F2F00+target*32;
  if(!sg_event_match(sr,&sg_aliases[i]))return 0;
  if(*(unsigned *)(tr+0x10)) {
   if(!sg_event_match(tr,&sg_aliases[i]))return 0;
  } else {
   /* These pointers are into a fixed engine-global array, not heap-owned
    * memory. Neither file owns/frees the shared immutable event rows. */
   *(unsigned *)(tr+0x14)=*(unsigned *)(sr+0x14);
   *(unsigned *)(tr+0x10)=*(unsigned *)(sr+0x10);
  }
 }
 return 1;
}
static int sg_identity_valid(void)
{
 return sg_human && *(unsigned char *)0x00E94D3E==1 && *(unsigned *)0x021703D4==sg_human &&
  *(unsigned *)(0x02149C64+(sg_actor&0xFFF)*16)==sg_human &&
  *(unsigned *)(sg_human+0x44)==sg_actor && *(unsigned *)(sg_human+0x4C)==1 &&
  *(unsigned *)(sg_human+0x5E0)==sg_owner && sg_owner &&
  *(unsigned *)sg_owner==sg_identity && sg_identity<0x80000000;
}
static int sg_definition_loaded(unsigned def)
{
 unsigned file,count=*(unsigned *)0x02527D6C;
 if(count>5500 || def>=count)return 0;
 file=*(unsigned *)(0x015B8800+def*0x54+0xC);
 return file<5600 && file<*(unsigned *)0x024E1864 &&
  *(unsigned *)(0x024F2F00+file*32+0x1C)!=0;
}
static unsigned __cdecl sg_resolve(unsigned owner,unsigned key,unsigned strict)
{
 unsigned original=((sg_resolver)sg_trampoline)(owner,key,strict),i,target;
 if(!sg_mask || owner!=sg_owner || !sg_identity_valid() ||
  *(unsigned *)(sg_human+0x18D4)!=0 || *(unsigned *)0x02527D10!=0)return original;
 for(i=0;i<11;i++) {
  unsigned bit=i<3?(1u<<i):8u;
  unsigned from=i==0?*(unsigned *)(sg_human+0x1138):sg_from[i];
  if(!(sg_mask&bit) || key!=from)continue;
  target=((sg_resolver)sg_trampoline)(owner,sg_to[i],strict);
  return sg_definition_loaded(target)?target:original;
 }
 return original;
}
static int sg_write(const void *bytes)
{
 DWORD old,ignored;
 if(!VirtualProtect((void *)0x006EF620,5,PAGE_EXECUTE_READWRITE,&old))return 0;
 memcpy((void *)0x006EF620,bytes,5);
 FlushInstructionCache(GetCurrentProcess(),(void *)0x006EF620,5);
 VirtualProtect((void *)0x006EF620,5,old,&ignored);return 1;
}
static int sg_install(void)
{
 unsigned char *tr;
 if(sg_installed)return !memcmp((void *)0x006EF620,sg_patch,5);
 if(memcmp((void *)0x006EF620,sg_expected,5))return 0;
 tr=(unsigned char *)VirtualAlloc(0,10,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE);
 if(!tr)return 0;
 memcpy(tr,sg_expected,5);tr[5]=0xE9;*(int *)(tr+6)=(int)(0x006EF625-(unsigned)(tr+10));
 FlushInstructionCache(GetCurrentProcess(),tr,10);sg_trampoline=tr;
 sg_patch[0]=0xE9;*(int *)(sg_patch+1)=(int)((unsigned)sg_resolve-0x006EF625);
 if(!sg_write(sg_patch)){VirtualFree(tr,0,MEM_RELEASE);sg_trampoline=0;return 0;}
 sg_installed=1;return 1;
}
static void sk_shutdown(void);
static void sg_shutdown(void)
{
 sk_shutdown();
 sg_mask=0;
 if(sg_installed && !memcmp((void *)0x006EF620,sg_patch,5) && sg_write(sg_expected))sg_installed=0;
}
static int l_sr1_gait(lua_State *L)
{
 unsigned mask,i,target;
 const char *why;
 if(lua_type(L,1)==LUA_TSTRING && !strcmp(lua_tostring(L,1),"status")) {
  lua_pushboolean(L,sg_mask && sg_identity_valid());return 1;
 }
 if(!lua_toboolean(L,1)){sg_mask=0;lua_pushboolean(L,1);return 1;}
 sg_mask=0;
 if(lua_type(L,1)!=LUA_TSTRING || strcmp(lua_tostring(L,1),"configure")) {
  why="Movement needs the matching table-backed menu module";goto fail;
 }
 sg_human=(unsigned)luaL_checkinteger(L,2);sg_actor=(unsigned)luaL_checkinteger(L,3);
 sg_owner=(unsigned)luaL_checkinteger(L,4);sg_identity=(unsigned)luaL_checkinteger(L,5);
 mask=(unsigned)luaL_checkinteger(L,6)&15;
 if(!mask){lua_pushboolean(L,1);return 1;}
 if(!sg_identity_valid()){why="Player identity changed";goto fail;}
 if(*(unsigned *)(sg_human+0x18D4)){why="Movement needs a player on foot";goto fail;}
 if(*(unsigned *)0x024E1864>5600 || *(unsigned *)0x02527D6C>5500){why="Animation registry capacity is invalid";goto fail;}
 if(!sg_install()){why="Native movement resolver differs from this version";goto fail;}
 if(!sg_bind_events()){why="Original SR1 footstep metadata could not be bound safely";goto fail;}
 /* Only the basic three must exist in Default. Combat states can inherit the
  * weapon group's original result when SR1 supplied no corresponding clip. */
 for(i=0;i<3;i++)if(mask&(1u<<i)) {
  target=((sg_resolver)sg_trampoline)(sg_owner,sg_to[i],0);
  if(!sg_definition_loaded(target)){why="SR1 animation tables or preloaded clips are missing; restart after installing them";goto fail;}
 }
 if(mask&8) {
  target=((sg_resolver)sg_trampoline)(sg_owner,sg_to[3],0);
  if(!sg_definition_loaded(target)){why="SR1 combat movement table is missing";goto fail;}
 }
 sg_mask=mask;lua_pushboolean(L,1);return 1;
fail:
 lua_pushboolean(L,0);lua_pushstring(L,why);return 2;
}
/* The native melee action and damage logic still uses action120 (kick).
 * Only the local owner's definition resolves to its registered SR1 variant. */
static unsigned sk_human,sk_actor,sk_owner,sk_identity,sk_enabled;
static int sk_installed;
static void *sk_trampoline;
static unsigned char sk_patch[5];
static int sk_valid(void)
{
 return sk_human && *(unsigned char *)0x00E94D3E==1 && *(unsigned *)0x021703D4==sk_human &&
  *(unsigned *)(0x02149C64+(sk_actor&0xFFF)*16)==sk_human &&
  *(unsigned *)(sk_human+0x44)==sk_actor && *(unsigned *)(sk_human+0x4C)==1 &&
  *(unsigned *)(sk_human+0x5E0)==sk_owner && sk_owner &&
  *(unsigned *)sk_owner==sk_identity && sk_identity<0x80000000;
}
static unsigned __cdecl sk_resolve(unsigned owner,unsigned key,unsigned strict)
{
 unsigned original=((sg_resolver)sk_trampoline)(owner,key,strict),target;
 if(!sk_enabled || key!=120 || owner!=sk_owner || !sk_valid() ||
  *(unsigned *)(sk_human+0x18D4)!=0 || *(unsigned *)0x02527D10!=0)return original;
 target=((sg_resolver)sk_trampoline)(owner,0,strict);
 return sg_definition_loaded(target)?target:original;
}
static int sk_write(const void *bytes)
{
 DWORD old,ignored;
 if(!VirtualProtect((void *)0x006EF6A0,5,PAGE_EXECUTE_READWRITE,&old))return 0;
 memcpy((void *)0x006EF6A0,bytes,5);
 FlushInstructionCache(GetCurrentProcess(),(void *)0x006EF6A0,5);
 VirtualProtect((void *)0x006EF6A0,5,old,&ignored);return 1;
}
static int sk_install(void)
{
 unsigned char *tr;
 if(sk_installed)return !memcmp((void *)0x006EF6A0,sk_patch,5);
 if(memcmp((void *)0x006EF6A0,sg_expected,5))return 0;
 tr=(unsigned char *)VirtualAlloc(0,10,MEM_COMMIT|MEM_RESERVE,PAGE_EXECUTE_READWRITE);
 if(!tr)return 0;
 memcpy(tr,sg_expected,5);tr[5]=0xE9;*(int *)(tr+6)=(int)(0x006EF6A5-(unsigned)(tr+10));
 FlushInstructionCache(GetCurrentProcess(),tr,10);sk_trampoline=tr;
 sk_patch[0]=0xE9;*(int *)(sk_patch+1)=(int)((unsigned)sk_resolve-0x006EF6A5);
 if(!sk_write(sk_patch)){VirtualFree(tr,0,MEM_RELEASE);sk_trampoline=0;return 0;}
 sk_installed=1;return 1;
}
static void sk_shutdown(void)
{
 sk_enabled=0;
 if(sk_installed && !memcmp((void *)0x006EF6A0,sk_patch,5) && sk_write(sg_expected))sk_installed=0;
}
static int l_sr1_kick(lua_State *L)
{
 unsigned target;
 const char *why;
 sk_enabled=0;
 if(!lua_toboolean(L,1)){lua_pushboolean(L,1);return 1;}
 sk_human=(unsigned)luaL_checkinteger(L,2);
 if(!sk_human || *(unsigned *)0x021703D4!=sk_human){why="Player changed";goto fail;}
 sk_actor=*(unsigned *)(sk_human+0x44);sk_owner=*(unsigned *)(sk_human+0x5E0);
 if(!sk_owner || sk_owner==0xFFFFFFFF){why="Player animation owner is unavailable";goto fail;}
 sk_identity=*(unsigned *)sk_owner;
 if(!sk_valid()){why="Player identity changed";goto fail;}
 if(!sk_install()){why="Native action resolver differs from this version";goto fail;}
 target=((sg_resolver)sk_trampoline)(sk_owner,0,0);
 if(!sg_definition_loaded(target)){why="Original SR1 kick data is missing; restart after installing it";goto fail;}
 sk_enabled=1;lua_pushboolean(L,1);return 1;
fail:
 lua_pushboolean(L,0);lua_pushstring(L,why);return 2;
}
#endif
