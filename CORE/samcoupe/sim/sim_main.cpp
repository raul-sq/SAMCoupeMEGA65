// Simula el SAM Coupe y vuelca fotogramas a PPM. Uso: sim <n_frames> <frame_a_volcar,...>
#include "Vtb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <set>
#include <string>
int main(int argc, char** argv) {
  Verilated::commandArgs(argc, argv);
  int nframes = argc > 1 ? atoi(argv[1]) : 10;
  std::set<int> dump; for (int i = 2; i < argc; i++) dump.insert(atoi(argv[i]));
  Vtb* t = new Vtb;
  const int W = 800, H = 320;
  std::vector<unsigned char> fb(W * H * 3, 0);
  int x = 0, y = 0, frame = 0; bool phs = 0, pvs = 0;
  long hsync_len = 0, line_px = 0, lines = 0, vis_w = 0, vis_h = 0, vis_cur = 0; bool line_vis = false;
  long long audio_acc = 0, audio_min = 1 << 30, audio_max = -(1 << 30);
  t->reset = 1; t->key_data = 0xFF; t->nmi = 0;
  // tecla opcional: env KEYFRAME=n KEYROW=mask KEYBIT=b  (pulsa durante 10 fotogramas)
  int kf = getenv("KEYFRAME") ? atoi(getenv("KEYFRAME")) : -1;
  int krow = getenv("KEYROW") ? atoi(getenv("KEYROW")) : 0;
  int kbit = getenv("KEYBIT") ? atoi(getenv("KEYBIT")) : 0;
  for (long long cyc = 0; frame < nframes; cyc++) {
    if (cyc == 200) t->reset = 0;
    bool press = kf >= 0 && frame >= kf && frame < kf + 10;
    // la matriz: fila seleccionada cuando el bit correspondiente de kbd_row esta a 0
    t->key_data = (press && !((t->kbd_row >> krow) & 1)) ? (0xFF & ~(1 << kbit)) : 0xFF;
    t->clk = 1; t->eval(); t->clk = 0; t->eval();
    if (t->ce_pix) {
      if (!t->hbl && !t->vbl) { if (x < W && y < H) { int o = (y * W + x) * 3; fb[o] = t->r; fb[o+1] = t->g; fb[o+2] = t->b; } x++; vis_cur++; line_vis = true; }
      line_px++;
      if (t->hs) hsync_len++;
      if (t->hs && !phs) { if (line_vis) { y++; vis_h++; if (vis_cur > vis_w) vis_w = vis_cur; } x = 0; vis_cur = 0; line_vis = false; lines++;
        if (frame == 1 && lines == 100) printf("pixeles por linea (12 MHz): %ld\n", line_px); line_px = 0; }
      if (t->vs && !pvs) {
        if (dump.count(frame)) { std::string fn = "frame" + std::to_string(frame) + ".ppm"; FILE* f = fopen(fn.c_str(), "wb"); fprintf(f, "P6\n%d %d\n255\n", W, H); fwrite(fb.data(), 1, fb.size(), f); fclose(f); }
        if (frame == 1) printf("lineas por fotograma: %ld, visibles: %ld x %ld\n", lines, vis_w, vis_h);
        frame++; y = 0; lines = 0; vis_h = 0; vis_w = 0;
      }
      phs = t->hs; pvs = t->vs;
      int a = (short)t->al; if (a < audio_min) audio_min = a; if (a > audio_max) audio_max = a;
    }
  }
  printf("audio L min/max: %lld / %lld\n", audio_min, audio_max);
  delete t; return 0;
}
