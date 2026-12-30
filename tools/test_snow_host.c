/* Tries host/snow_host.h on a real Direct3D 9 device (Windows, or Wine):
 *   i686-w64-mingw32-gcc -O2 -o test_snow_host.exe tools/test_snow_host.c -ld3d9 -luser32
 * Writes in.bin / white.bin / flakes.bin of each kind of picture for a look, exits with 0 when all is well. */
#define COBJMACROS
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../host/snow_host.h"
static int bad;
#define CHECK(x) do { if (!(x)) { bad++; printf("FAILED line %d: %s\n", __LINE__, #x); } } while (0)
static unsigned char a[4 << 20], b[4 << 20], c[4 << 20];
static unsigned bytes(IDirect3DTexture9 *t) { DWORD l; unsigned n = 0; for (l = 0; l < IDirect3DTexture9_GetLevelCount(t); l++) { D3DSURFACE_DESC d; unsigned r, k; IDirect3DTexture9_GetLevelDesc(t, l, &d); r = snow_rows(&d, &k); n += r * k; } return n; }
static void put(const char *n, const char *k, unsigned char *p, unsigned s) { char f[64]; FILE *o; sprintf(f, "%s_%s.bin", k, n); o = fopen(f, "wb"); fwrite(p, 1, s, o); fclose(o); }
int main(void)
{
    static const struct { const char *n; D3DFORMAT f; } K[] = { { "dxt1", D3DFMT_DXT1 }, { "dxt3", D3DFMT_DXT3 }, { "dxt5", D3DFMT_DXT5 }, { "argb", D3DFMT_A8R8G8B8 } };
    HWND w = CreateWindowA("static", "x", 0, 0, 0, 64, 64, 0, 0, 0, 0); IDirect3D9 *o = Direct3DCreate9(D3D_SDK_VERSION);
    D3DPRESENT_PARAMETERS p = { 0 }; IDirect3DDevice9 *d = NULL; IDirect3DTexture9 *t, *v; int i; unsigned j, n; LARGE_INTEGER f, x, y;
    p.Windowed = 1; p.SwapEffect = D3DSWAPEFFECT_DISCARD; p.hDeviceWindow = w;
    if (!o || FAILED(IDirect3D9_CreateDevice(o, 0, D3DDEVTYPE_HAL, w, D3DCREATE_SOFTWARE_VERTEXPROCESSING, &p, &d))) { puts("no device"); return 2; }
    for (i = 0; i < 4; i++) {
        CHECK(!FAILED(IDirect3DDevice9_CreateTexture(d, 256, 512, 0, 0, K[i].f, D3DPOOL_MANAGED, &t, NULL)));
        n = bytes(t); srand(7); for (j = 0; j < n; j++) a[j] = (unsigned char)(rand() >> 3);
        CHECK(snow_copy(t, a, 0)); CHECK(!snow_white(t, i == 1 ? .6f : 1.f)); CHECK(snow_white(t, 1.f) != NULL);
        CHECK(snow_copy(t, b, 1)); CHECK(memcmp(a, b, n)); put(K[i].n, "in", a, n); put(K[i].n, "white", b, n);
        CHECK(snow_back(t) == 1); CHECK(snow_copy(t, c, 1)); CHECK(!memcmp(a, c, n));
        CHECK(!snow_flakes(t, 420)); CHECK(snow_copy(t, b, 1)); put(K[i].n, "flakes", b, n);
        CHECK(snow_sweep() == 0);                                /* still the game's */
        CHECK(snow_back(NULL) == 1); CHECK(snow_copy(t, c, 1)); CHECK(!memcmp(a, c, n));
        CHECK(!snow_white(t, 1.f)); CHECK(IDirect3DTexture9_Release(t) == 1); CHECK(snow_sweep() == 1); CHECK(!snow_pics);   /* the game let go */
    }
    CHECK(!FAILED(IDirect3DDevice9_CreateTexture(d, 64, 64, 1, 0, D3DFMT_DXT1, D3DPOOL_DEFAULT, &v, NULL)));
    CHECK(snow_white(v, 1.f) != NULL); CHECK(!snow_pics); CHECK(IDirect3DTexture9_Release(v) == 0);
    IDirect3DDevice9_CreateTexture(d, 1024, 1024, 0, 0, D3DFMT_DXT5, D3DPOOL_MANAGED, &t, NULL);
    QueryPerformanceFrequency(&f); QueryPerformanceCounter(&x); CHECK(!snow_white(t, 1.f)); QueryPerformanceCounter(&y);
    printf("1024 x 1024: %.1f ms\n", (y.QuadPart - x.QuadPart) * 1000.0 / f.QuadPart); snow_back(NULL);
    CHECK(IDirect3DTexture9_Release(t) == 0);
    puts(bad ? "FAILED" : "ALL PASSED"); return bad != 0;
}
