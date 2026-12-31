/* SR2's two parallel animation lookup arrays hold only 5500 entries.
 * The stock group table needs 5437; imported SR1 definitions add 130.
 * Both arrays are indexed by 16-bit offsets, so reserve the full 65536
 * possible entries before the game parses the skeleton tables. */
#ifndef SR2_ANIM_LOOKUP_HOST_H
#define SR2_ANIM_LOOKUP_HOST_H

typedef struct anim_lookup_site {
    DWORD instruction, original;
    BYTE prefix[3];
    int keys;
} anim_lookup_site;

static const anim_lookup_site anim_lookup_sites[] = {
    {0x006ED6E4, 0x0162EAA0, {0x89,0x14,0x8D}, 0},
    {0x006ED706, 0x016294B0, {0x89,0x04,0x8D}, 1},
    {0x006ED98E, 0x0162EAA0, {0x89,0x14,0x8D}, 0},
    {0x006ED9B0, 0x016294B0, {0x89,0x04,0x8D}, 1},
    {0x006EA06C, 0x0162EAA0, {0x89,0x04,0x8D}, 0},
    {0x006EA08A, 0x016294B0, {0x89,0x04,0x8D}, 1},
    {0x006EA0E3, 0x016294B0, {0x39,0x04,0x95}, 1},
    {0x006EA136, 0x0162EAA0, {0x8B,0x04,0x95}, 0},
};
static DWORD *anim_lookup_keys, *anim_lookup_results;
static int anim_lookup_ready;

static int anim_lookup_write(DWORD address, DWORD value)
{
    DWORD old, ignored;
    if (!VirtualProtect((void *)(uintptr_t)address, 7, PAGE_EXECUTE_READWRITE, &old)) return 0;
    *(DWORD *)(uintptr_t)(address + 3) = value;
    FlushInstructionCache(GetCurrentProcess(), (void *)(uintptr_t)address, 7);
    VirtualProtect((void *)(uintptr_t)address, 7, old, &ignored);
    return *(DWORD *)(uintptr_t)(address + 3) == value;
}

static int anim_lookup_install(void)
{
    unsigned i;
    const SIZE_T bytes = 65536u * sizeof(DWORD);
    if (anim_lookup_ready) return 1;
    for (i = 0; i < ARRAYSIZE(anim_lookup_sites); ++i) {
        const anim_lookup_site *site = &anim_lookup_sites[i];
        const BYTE *code = (const BYTE *)(uintptr_t)site->instruction;
        if (memcmp(code, site->prefix, 3) || *(const DWORD *)(code + 3) != site->original)
            return 0;
    }
    anim_lookup_keys = (DWORD *)VirtualAlloc(NULL, bytes, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
    anim_lookup_results = (DWORD *)VirtualAlloc(NULL, bytes, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
    if (!anim_lookup_keys || !anim_lookup_results) goto fail;
    memcpy(anim_lookup_keys, (const void *)0x016294B0, 5500u * sizeof(DWORD));
    memcpy(anim_lookup_results, (const void *)0x0162EAA0, 5500u * sizeof(DWORD));
    for (i = 0; i < ARRAYSIZE(anim_lookup_sites); ++i) {
        const anim_lookup_site *site = &anim_lookup_sites[i];
        DWORD target = (DWORD)(uintptr_t)(site->keys ? anim_lookup_keys : anim_lookup_results);
        if (!anim_lookup_write(site->instruction, target)) {
            while (i--) anim_lookup_write(anim_lookup_sites[i].instruction, anim_lookup_sites[i].original);
            goto fail;
        }
    }
    anim_lookup_ready = 1;
    return 1;
fail:
    if (anim_lookup_keys) VirtualFree(anim_lookup_keys, 0, MEM_RELEASE);
    if (anim_lookup_results) VirtualFree(anim_lookup_results, 0, MEM_RELEASE);
    anim_lookup_keys = anim_lookup_results = NULL;
    return 0;
}
#endif
