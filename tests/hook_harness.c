/* Runs the hook and the game's own music code up to the sound engine, with a made-up list of two songs.
 * usage: hook_harness FFXII_TZA.exe stub.bin stub_base hook orders battle battle_time battle_volume field field_time field_volume */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#define I(a) (*(int32_t *)(uintptr_t)(a))
#define Q(a) (*(uint64_t *)(uintptr_t)(a))
#define API __attribute__((ms_abi))
static unsigned char *slurp(const char *p, long *n) {
  FILE *f = fopen(p, "rb"); if (!f) { perror(p); exit(2); }
  fseek(f, 0, SEEK_END); *n = ftell(f); rewind(f);
  unsigned char *b = malloc(*n); if (fread(b, 1, *n, f) != (size_t)*n) exit(2);
  fclose(f); return b;
}
static void map(uintptr_t at, size_t n) {
  if (mmap((void *)at, n, 7, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0) != (void *)at) { perror("mmap"); exit(2); }
}
static void redirect(uintptr_t at, void *to) {
  unsigned char c[12] = {0x48, 0xb8}; memcpy(c + 2, &to, 8); c[10] = 0xff; c[11] = 0xe0; memcpy((void *)at, c, 12);
}
static char events[1024]; static int slot, bad;
static uint64_t songs[2][16];
#define NOTE(...) sprintf(events + strlen(events), __VA_ARGS__)
static int number(void *handle) { return *(int *)((char *)handle - 0x38 + 0x50); }
static API int exists(void *s) { (void)s; return 1; }
static API int playing(void *s) { (void)s; return 1; }
static API int fade(void *s, float v, float t, int curve) { (void)curve; NOTE("fade %d %.2f %.2f;", number(s), v, t); return 0; }
static API int stop(void *s, float t, int curve) { (void)curve; NOTE("stop %d %.2f;", number(s), t); return 0; }
static API void play(void *song, int x, int y, int t) { (void)x; (void)y; NOTE("play %d %d;", *(int *)((char *)song + 0x50), t); }
static API int load(int id) { NOTE("load %d;", id); return 33; }
static API void unload(int id) { NOTE("unload %d;", id); }
static API float place(void *handle) { return number(handle) == 106 ? 42.5f : 9; }
static API void rest(int s) { slot = s; }
static void expect(const char *what, const char *want) {
  int ok = !strcmp(events, want); printf("%s %s\n", ok ? "ok  " : "FAIL", what); bad |= !ok;
  if (!ok) printf("     wanted %s\n     got    %s\n", want, events);
  events[0] = 0;
}
int main(int c, char **v) {
  if (c != 12) return 2;
  long n, size; unsigned char *exe = slurp(v[1], &n), *stub = slurp(v[2], &size);
  uintptr_t base = 0x120000, a[9]; for (int i = 0; i < 9; i++) a[i] = strtoul(v[3 + i], 0, 16);
  uint32_t pe = *(uint32_t *)(exe + 0x3c);
  map(base, (*(uint32_t *)(exe + pe + 24 + 56) + 0xfff) & ~0xfffu); map(a[0], 0x10000);
  unsigned char *s = exe + pe + 24 + *(uint16_t *)(exe + pe + 20);
  for (int i = *(uint16_t *)(exe + pe + 6); i--; s += 40)
    memcpy((void *)(base + *(uint32_t *)(s + 12)), exe + *(uint32_t *)(s + 20), *(uint32_t *)(s + 16));
  memcpy((void *)a[0], stub, size);
  bad = memcmp((void *)0x259820, "\x48\x89\x5c\x24\x08\x48\x89\x74\x24\x10", 10) != 0;
  if (bad) puts("FAIL the hooked bytes are not the expected ones");
  redirect(0x7a7010, exists); redirect(0x7a81f0, fade); redirect(0x7a84a0, stop); redirect(0x2228a0, play);
  redirect(0x7a91d0, place); redirect(0x1dbb80, load); redirect(0x1dbb30, unload); redirect(0x25982a, rest);
  int32_t rel = a[1] - 0x259825; *(uint8_t *)0x259820 = 0xe9; memcpy((void *)0x259821, &rel, 4);

  static uint64_t nodes[2][3], manager[4], system[1];
  *(int *)((char *)songs[0] + 0x50) = 20; *(int *)((char *)songs[1] + 0x50) = 106;
  uint64_t *head = manager + 1;
  head[0] = (uint64_t)nodes[0]; nodes[0][0] = (uint64_t)nodes[1]; nodes[1][0] = (uint64_t)head;
  nodes[0][2] = (uint64_t)songs[0]; nodes[1][2] = (uint64_t)songs[1];
  system[0] = (uint64_t)manager; Q(0x1fd36a0) = (uint64_t)system;
  void (API *frame)(int) = (void *)0x259820;
  uint8_t *slots = (void *)0x22cb9f0; slots[0] = 5; slots[1] = 20;
  I(0x215ef44) = 20; I(0x215ef4c) = 0; I(a[3]) = 106; I(a[6]) = 20;

  frame(7); expect("without an order it does nothing", "");
  I(a[2]) = 1; frame(8); expect("load asks the game for the battle song", "load 106;");
  if (slots[0x18] != 4 || slots[0x19] != 106 || slots[0] != 5) { puts("FAIL the song has no slot of its own"); bad = 1; }
  frame(8); expect("an order is carried out once", "");
  slots[0x18] = 5; I(a[4]) = 60; I(a[5]) = 127; I(a[7]) = 90; I(a[8]) = 0;
  I(a[2]) = 14; frame(8); expect("play fades the battle song in and the field song out",
                                 "play 106 0;fade 106 0.00 0.00;fade 106 1.00 1.00;fade 20 0.00 1.50;");
  static unsigned char sound[0x900]; Q(0x1fd4138) = (uint64_t)sound;
  float *places = (float *)(sound + 0x3d8); unsigned char *saved = sound + 0x7d8; saved[50] = 1;
  redirect(0x222a20, playing); I(a[2]) = 32; frame(8); expect("save makes no sound", "");
  if (!saved[106] || places[106] != 42.5f) { puts("FAIL the battle song's place is not saved"); bad = 1; }
  if (saved[20] || !saved[50]) { puts("FAIL the field song's or another song's place changed"); bad = 1; }
  I(0x215ef44) = -1; I(a[2]) = 32; frame(8);
  if (!saved[106] || !saved[50]) { puts("FAIL without a song every place is forgotten"); bad = 1; }
  events[0] = 0;
  I(0x215ef44) = 36; I(a[2]) = 8; frame(8); expect("a field song that no longer plays is left alone", "");
  I(0x215ef44) = 20; I(a[2]) = 16; frame(3); expect("free stops the battle song and lets it go", "stop 106 0.00;unload 106;");
  if (slots[0x18] || slots[0] != 5) { puts("FAIL the wrong slot was freed"); bad = 1; }
  if (I(0x215ef44) != 20 || slot != 3) { puts("FAIL the game's own values changed"); bad = 1; }
  return bad;
}
