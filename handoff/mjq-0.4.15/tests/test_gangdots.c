#include <windows.h>
#include <stdio.h>
#include <string.h>
#include <assert.h>
static unsigned char test_storymode=0xFF;
#define GD_STORY_MODE (&test_storymode)
#define GANGDOTS_NO_LUA
#include "gangdots_host.h"

int main(void)
{
    unsigned a, b, i;
    unsigned char vertices[0x70], before[0x70], human[0x1200];
    unsigned char *code = VirtualAlloc(NULL, 0x1000, MEM_COMMIT|MEM_RESERVE, PAGE_EXECUTE_READWRITE);
    assert(code);
    for(i=0;i<4;i++) gd_patches[i].address=(unsigned)(code+i*0x100);
    assert(gd_palette(1,&a,&b) && a == 0xFFFF2222 && a == b);
    assert(gd_palette(2,&a,&b) && a == 0xFFFFFF00 && a == b);
    assert(gd_palette(3,&a,&b) && a == 0xFF20DF20 && a == b);
    assert(gd_palette(5,&a,&b) && a == 0xFFFF2222 && b == 0xFF2277FF);
    assert(gd_palette(6,&a,&b) && a == 0xFFFF8800 && a == b);
    assert(gd_palette(0,&a,&b) && a==0xFF9900CC && a==b);
    assert(!gd_palette(4,&a,&b) && !gd_palette(7,&a,&b));
    memset(human,0,sizeof human); human[0x111C] = 2;
    assert(!gd_team_selected((unsigned)human));
    gd_enabled=1;
    assert(gd_team_selected((unsigned)human));
    test_storymode=1;
    assert(!gd_team_selected((unsigned)human));
    test_storymode=0xFF;
    memset(vertices,0xA5,sizeof vertices); memcpy(before,vertices,sizeof vertices);
    gd_colour_vertices(vertices); assert(!memcmp(before,vertices,sizeof vertices));
    gd_context.active=1; gd_context.left=0xFFFF2222; gd_context.right=0xFF2277FF;
    gd_colour_vertices(vertices);
    for (i=0;i<sizeof vertices;i++) {
        int colour = (i>=0x10&&i<0x14)||(i>=0x2C&&i<0x30)||
                     (i>=0x48&&i<0x4C)||(i>=0x64&&i<0x68);
        if (!colour) assert(vertices[i]==0xA5);
    }
    assert(*(unsigned *)(vertices+0x10)==0xA5FF2222);
    assert(*(unsigned *)(vertices+0x2C)==0xA52277FF);
    assert(*(unsigned *)(vertices+0x48)==0xA5FF2222);
    assert(*(unsigned *)(vertices+0x64)==0xA52277FF);
    for(i=0;i<4;i++) memcpy((void *)gd_patches[i].address,gd_patches[i].original,gd_patches[i].length);
    *(unsigned char *)gd_patches[3].address=0x90;
    assert(!gd_install());
    for(i=0;i<3;i++) assert(!memcmp((void *)gd_patches[i].address,gd_patches[i].original,gd_patches[i].length));
    memcpy((void *)gd_patches[3].address,gd_patches[3].original,gd_patches[3].length);
    assert(gd_install());
    assert(gd_install());
    for(i=0;i<4;i++) {
        gd_patch *p=&gd_patches[i];
        assert(!memcmp((void *)p->address,p->replacement,p->length));
        assert((unsigned)(p->address+5+*(int *)(p->replacement+1))==(unsigned)p->target);
    }
    /* A later foreign hook must survive ownership restoration. */
    *(unsigned char *)gd_patches[2].address=0xCC;
    gd_shutdown();
    assert(!gd_enabled && !gd_installed);
    assert(*(unsigned char *)gd_patches[2].address==0xCC);
    for(i=0;i<4;i++) if(i!=2) assert(!memcmp((void *)gd_patches[i].address,gd_patches[i].original,gd_patches[i].length));
    puts("PASS: team palettes, inactive pass-through, multiplayer gate, scoped vertex gradient, exact guard atomicity, relative branches, repeated install, ownership restore");
    return 0;
}
