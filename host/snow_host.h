/* Christmas snow, the picture half: turns loaded pictures (Direct3D 9
 * textures) white, or into snowflakes, and puts every byte back. The colours
 * and the flakes follow the SR1 menu's snow.lua. Which texture is which, and
 * the falling itself, is the Lua side's business.
 *
 * A changed texture is held (one reference), so its address can't come to
 * mean another picture. When the game lets go of it, snow_sweep lets go too.
 * Only textures Direct3D keeps a copy of (managed or system memory) can be
 * locked; for others the functions return a reason and change nothing.
 * Everything runs on the game's main thread.
 */
#ifndef SR2_SNOW_HOST_H
#define SR2_SNOW_HOST_H
#ifndef COBJMACROS
#define COBJMACROS
#endif
#include <d3d9.h>
/* (not math.h: its logf clashes with host.c's own) */
double __cdecl pow(double, double);
double __cdecl floor(double);
double __cdecl sqrt(double);

typedef struct snow_pic {
    IDirect3DTexture9 *tex;
    unsigned char *was;          /* every level's rows, one after another */
    struct snow_pic *next;
} snow_pic;
static snow_pic *snow_pics;
static unsigned short snow_map[65536];
static float snow_map_w = -1;

/* 16 bit colour -> its colour under snow, weight 0..1. */
static void snow_make_map(float w)
{
    int c;
    if (snow_map_w == w) return;
    for (c = 0; c < 65536; c++) {
        double r = (c >> 11 & 31) / 31.0, g = (c >> 5 & 63) / 63.0, b = (c & 31) / 31.0;
        double s = .86 + .14 * pow(.30 * r + .59 * g + .11 * b, .7);
        int R = (int)floor((r + (s * .95 * .94 + r * .06 - r) * w) * 31 + .5);
        int G = (int)floor((g + (s * .98 * .94 + g * .06 - g) * w) * 63 + .5);
        int B = (int)floor((b + (s * .94 + b * .06 - b) * w) * 31 + .5);
        if (R > 31) R = 31;
        if (G > 63) G = 63;
        if (B > 31) B = 31;
        snow_map[c] = (unsigned short)(R << 11 | G << 5 | B);
    }
    snow_map_w = w;
}
/* The 8 colour bytes of a block. Which colour is larger says how the block is
 * read, so a pair that changes sides has its points swapped with it. */
static void snow_block(unsigned char *p)
{
    unsigned a = p[0] | p[1] << 8, b = p[2] | p[3] << 8, x, y, t;
    unsigned bits = p[4] | p[5] << 8 | p[6] << 16 | (unsigned)p[7] << 24;
    int four = a > b;
    if (!a && !b) return;                               /* black behind see-through parts stays */
    x = snow_map[a]; y = snow_map[b];
    if (four ? x < y : x > y) {
        t = x; x = y; y = t;
        bits ^= four ? 0x55555555u : 0x55555555u & ~(bits >> 1 & 0x55555555u);
    }
    if (four && x == y) { if (y & 31) y--; else x++; }  /* must stay the larger */
    p[0] = (unsigned char)x; p[1] = (unsigned char)(x >> 8); p[2] = (unsigned char)y; p[3] = (unsigned char)(y >> 8);
    p[4] = (unsigned char)bits; p[5] = (unsigned char)(bits >> 8); p[6] = (unsigned char)(bits >> 16); p[7] = (unsigned char)(bits >> 24);
}

/* Bytes in a row and rows of a level; 0 for a kind of picture we don't know. */
static unsigned snow_rows(const D3DSURFACE_DESC *d, unsigned *rows)
{
    unsigned bw = (d->Width + 3) / 4, bh = (d->Height + 3) / 4;
    switch ((unsigned)d->Format) {
    case D3DFMT_DXT1: *rows = bh; return bw * 8;
    case D3DFMT_DXT2: case D3DFMT_DXT3: case D3DFMT_DXT4: case D3DFMT_DXT5: *rows = bh; return bw * 16;
    case D3DFMT_A8R8G8B8: case D3DFMT_X8R8G8B8: *rows = d->Height; return d->Width * 4;
    }
    *rows = 0; return 0;
}
static snow_pic *snow_find(IDirect3DTexture9 *t)
{
    snow_pic *p = snow_pics;
    while (p && p->tex != t) p = p->next;
    return p;
}
/* Copies all levels out of (save) or back into the texture. */
static int snow_copy(IDirect3DTexture9 *t, unsigned char *at, int save)
{
    DWORD l, n = IDirect3DTexture9_GetLevelCount(t);
    for (l = 0; l < n; l++) {
        D3DSURFACE_DESC d; D3DLOCKED_RECT r; unsigned row, rows, y;
        if (FAILED(IDirect3DTexture9_GetLevelDesc(t, l, &d)) || !(row = snow_rows(&d, &rows))) return 0;
        if (FAILED(IDirect3DTexture9_LockRect(t, l, &r, NULL, save ? D3DLOCK_READONLY : 0))) return 0;
        for (y = 0; y < rows; y++, at += row) {
            unsigned char *q = (unsigned char *)r.pBits + (int)y * r.Pitch;
            if (save) memcpy(at, q, row); else memcpy(q, at, row);
        }
        IDirect3DTexture9_UnlockRect(t, l);
    }
    return 1;
}
/* Keeps the picture as it is now. NULL: fine; else why it can't be done. */
static const char *snow_keep(IDirect3DTexture9 *t)
{
    DWORD l, n; unsigned size = 0; snow_pic *p;
    if (snow_find(t)) return "already changed";
    if (IDirect3DTexture9_GetType(t) != D3DRTYPE_TEXTURE) return "not a flat picture";
    n = IDirect3DTexture9_GetLevelCount(t);
    for (l = 0; l < n; l++) {
        D3DSURFACE_DESC d; unsigned row, rows;
        if (FAILED(IDirect3DTexture9_GetLevelDesc(t, l, &d))) return "no description";
        if (d.Pool == D3DPOOL_DEFAULT) return "only in video memory";
        if (!(row = snow_rows(&d, &rows))) return "another kind of picture";
        size += row * rows;
    }
    p = (snow_pic *)calloc(1, sizeof *p);
    if (!p || !(p->was = (unsigned char *)malloc(size ? size : 1))) { free(p); return "no memory"; }
    if (!snow_copy(t, p->was, 1)) { free(p->was); free(p); return "can't be locked"; }
    IDirect3DTexture9_AddRef(t);
    p->tex = t; p->next = snow_pics; snow_pics = p;
    return NULL;
}
static const char *snow_white(IDirect3DTexture9 *t, float w)
{
    DWORD l, n; const char *why = snow_keep(t);
    if (why) return why;
    snow_make_map(w);
    n = IDirect3DTexture9_GetLevelCount(t);
    for (l = 0; l < n; l++) {
        D3DSURFACE_DESC d; D3DLOCKED_RECT r; unsigned row, rows, x, y, step;
        IDirect3DTexture9_GetLevelDesc(t, l, &d); row = snow_rows(&d, &rows);
        if (FAILED(IDirect3DTexture9_LockRect(t, l, &r, NULL, 0))) return "can't be locked";
        step = d.Format == D3DFMT_DXT1 ? 8 : 16;
        for (y = 0; y < rows; y++) {
            unsigned char *q = (unsigned char *)r.pBits + (int)y * r.Pitch;
            if (d.Format == D3DFMT_A8R8G8B8 || d.Format == D3DFMT_X8R8G8B8)
                for (x = 0; x < row; x += 4) {
                    unsigned c = snow_map[(q[x + 2] >> 3) << 11 | (q[x + 1] >> 2) << 5 | q[x] >> 3];
                    q[x + 2] = (unsigned char)((c >> 11) * 255 / 31); q[x + 1] = (unsigned char)((c >> 5 & 63) * 255 / 63); q[x] = (unsigned char)((c & 31) * 255 / 31);
                }
            else for (x = 0; x < row; x += step) snow_block(q + x + step - 8);
        }
        IDirect3DTexture9_UnlockRect(t, l);
    }
    return NULL;
}

/* Soft round dots of a few sizes that wrap at the edges: how solid each point is, 0..255. */
static unsigned snow_seed;
static double snow_rnd(void) { snow_seed = (snow_seed * 1103515245u + 12345u) & 0x7FFFFFFF; return (snow_seed >> 8) / (double)0x7FFFFF; }
static unsigned char *snow_dots(int w, int h, int count)
{
    unsigned char *a = (unsigned char *)calloc((size_t)w * h, 1); int i;
    if (!a) return NULL;
    snow_seed = 20061017;
    for (i = 0; i < count; i++) {
        double cx = snow_rnd() * w, cy = snow_rnd() * h, q = snow_rnd(), r = .35 + .75 * q * q, s = .4 + .6 * snow_rnd();
        int x, y;
        if (w >= 512) r *= w / 256.0;
        for (y = (int)floor(cy - r - 1); y <= (int)floor(cy + r + 1); y++)
            for (x = (int)floor(cx - r - 1); x <= (int)floor(cx + r + 1); x++) {
                double d = sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)), v = r + .5 - d;
                unsigned char *o = a + ((y % h + h) % h) * w + (x % w + w) % w;
                v = s * (v < 0 ? 0 : v > 1 ? 1 : v) * 255 + .5;
                if (v > *o) *o = (unsigned char)v;
            }
    }
    return a;
}
/* One 4x4 block of white with the 16 points' solidity. */
static void snow_dot_block(unsigned char *q, const unsigned char *v, D3DFORMAT f)
{
    unsigned __int64 bits = 0; unsigned c = 0; int i;
    memset(q, 0, f == D3DFMT_DXT1 ? 8 : 16);
    if (f == D3DFMT_DXT1) {                              /* no soft edge: white, else see-through */
        for (i = 0; i < 16; i++) c |= (v[i] > 100 ? 1u : 3u) << i * 2;
        q[2] = 0xDF; q[3] = 0xF7; memcpy(q + 4, &c, 4);
        return;
    }
    if (f == D3DFMT_DXT2 || f == D3DFMT_DXT3) { for (i = 0; i < 16; i++) bits |= (unsigned __int64)((v[i] * 15 + 127) / 255) << i * 4; memcpy(q, &bits, 8); }
    else {
        q[0] = 0xFF;                                     /* 255, 0, and six steps between */
        for (i = 0; i < 16; i++) { int k = ((255 - v[i]) * 7 + 127) / 255; bits |= (unsigned __int64)(k == 0 ? 0 : k == 7 ? 1 : k + 1) << i * 3; }
        memcpy(q + 2, &bits, 6);
    }
    q[8] = q[10] = 0xDF; q[9] = q[11] = 0xF7;
}
static const char *snow_flakes(IDirect3DTexture9 *t, int count)
{
    D3DSURFACE_DESC d; DWORD l, n; unsigned char *a; int w, h; const char *why;
    if (FAILED(IDirect3DTexture9_GetLevelDesc(t, 0, &d))) return "no description";
    why = snow_keep(t);
    if (why) return why;
    w = d.Width; h = d.Height; n = IDirect3DTexture9_GetLevelCount(t);
    if (!(a = snow_dots(w, h, count))) return "no memory";
    for (l = 0; l < n; l++) {
        D3DLOCKED_RECT r; int x, y, i;
        if (FAILED(IDirect3DTexture9_LockRect(t, l, &r, NULL, 0))) { free(a); return "can't be locked"; }
        if (d.Format == D3DFMT_A8R8G8B8 || d.Format == D3DFMT_X8R8G8B8) {
            for (y = 0; y < h; y++) for (x = 0; x < w; x++) {
                unsigned char *q = (unsigned char *)r.pBits + y * r.Pitch + x * 4;
                q[0] = 255; q[1] = 247; q[2] = 240; q[3] = a[y * w + x];
            }
        } else {
            int step = d.Format == D3DFMT_DXT1 ? 8 : 16;
            for (y = 0; y < (h + 3) / 4; y++) for (x = 0; x < (w + 3) / 4; x++) {
                unsigned char v[16];
                for (i = 0; i < 16; i++) { int X = x * 4 + i % 4, Y = y * 4 + i / 4; v[i] = X < w && Y < h ? a[Y * w + X] : 0; }
                snow_dot_block((unsigned char *)r.pBits + y * r.Pitch + x * step, v, d.Format);
            }
        }
        IDirect3DTexture9_UnlockRect(t, l);
        {   /* half the size for the next level, in place */
            int W = w > 1 ? w / 2 : 1, H = h > 1 ? h / 2 : 1, fx = w > 1, fy = h > 1;
            for (y = 0; y < H; y++) for (x = 0; x < W; x++) {
                int X = x << fx, Y = y << fy;
                a[y * W + x] = (unsigned char)((a[Y * w + X] + a[Y * w + X + fx] + a[(Y + fy) * w + X] + a[(Y + fy) * w + X + fx] + 2) / 4);
            }
            w = W; h = H;
        }
    }
    free(a);
    return NULL;
}
/* Puts one picture (or with NULL all) back. Returns how many. */
static int snow_back(IDirect3DTexture9 *t)
{
    snow_pic **at = &snow_pics, *p; int n = 0;
    while ((p = *at) != NULL) {
        if (t && p->tex != t) { at = &p->next; continue; }
        snow_copy(p->tex, p->was, 0);
        IDirect3DTexture9_Release(p->tex);
        *at = p->next; free(p->was); free(p); n++;
    }
    return n;
}
/* Lets go of pictures that nobody but us holds any more. Returns how many. */
static int snow_sweep(void)
{
    snow_pic **at = &snow_pics, *p; int n = 0;
    while ((p = *at) != NULL) {
        IDirect3DTexture9_AddRef(p->tex);
        if (IDirect3DTexture9_Release(p->tex) > 1) { at = &p->next; continue; }
        IDirect3DTexture9_Release(p->tex);
        *at = p->next; free(p->was); free(p); n++;
    }
    return n;
}
#endif
