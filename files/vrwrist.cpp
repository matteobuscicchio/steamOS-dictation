// Dictation button (voice wave) attached to the left controller (OpenVR overlay).
// Pointed at and clicked with the right controller, it runs dictate-vr.sh (starts/stops the dictation).
#include "openvr.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <unistd.h>
#include <time.h>
#include <sys/stat.h>
#include <signal.h>
#include <dirent.h>
using namespace vr;
static std::string H = getenv("HOME");
static void logmsg(const char *m) {
  FILE *f = fopen((H + "/.cache/dictation/vrwrist.log").c_str(), "a");
  if (!f) return;
  time_t t = time(nullptr); char b[16]; strftime(b, sizeof b, "%T", localtime(&t));
  fprintf(f, "%s %s\n", b, m); fclose(f);
}
static bool recording() {  // the pidfile exists and the process is alive
  FILE *f = fopen((H + "/.cache/dictation/rec.pid").c_str(), "r"); if (!f) return false;
  int pid = 0; int ok = fscanf(f, "%d", &pid); fclose(f);
  return ok == 1 && pid > 0 && kill(pid, 0) == 0;
}
// True only if SteamVR's server is already running. VR_Init is never called otherwise, so this program
// cannot interfere with SteamVR while it is starting up (or start it by accident).
static bool steamvr_running() {
  DIR *d = opendir("/proc"); if (!d) return false;
  bool found = false;
  while (struct dirent *e = readdir(d)) {
    if (e->d_name[0] < '0' || e->d_name[0] > '9') continue;
    FILE *f = fopen((std::string("/proc/") + e->d_name + "/comm").c_str(), "r"); if (!f) continue;
    char c[32] = {0}; if (fgets(c, sizeof c, f)) { c[strcspn(c, "\n")] = 0; found = strcmp(c, "vrserver") == 0; }
    fclose(f); if (found) break;
  }
  closedir(d); return found;
}
struct Btn { const char *key, *name; float dx, width; std::string cmd, img; VROverlayHandle_t h; int pending; bool deferred; };

int main(int argc, char **argv) {
  // Position relative to the controller (meters): height, forward/back, microphone width, side distance.
  float ty = argc > 1 ? atof(argv[1]) : 0.07f, tz = argc > 2 ? atof(argv[2]) : 0.03f,
        width = argc > 3 ? atof(argv[3]) : 0.07f, gap = argc > 4 ? atof(argv[4]) : 0.08f;
  std::string D = H + "/dictation/";
  Btn btns[1] = {
    {"dictation.vr.wave", "Dictation", 0.f, width, D + "dictate-vr.sh &", D + "vrbutton/wave_idle.png", 0, 0, false},
  };
  std::string rec = D + "vrbutton/wave_rec.png";
  static HmdVector2_t scale = {256.f, 256.f};
  for (;;) {
    if (!steamvr_running()) { sleep(10); continue; }   // wait quietly: no connection attempts without SteamVR
    sleep(5);                                          // let vrserver finish starting before connecting
    EVRInitError e = VRInitError_None;
    IVRSystem *sys = VR_Init(&e, VRApplication_Overlay);
    if (e != VRInitError_None) { sleep(10); continue; }
    logmsg("connected to SteamVR");
    IVROverlay *ov = VROverlay();
    bool ok = true;
    for (auto &b : btns) {
      if (ov->CreateOverlay(b.key, b.name, &b.h) != VROverlayError_None) { ok = false; break; }
      ov->SetOverlayWidthInMeters(b.h, b.width);
      ov->SetOverlayInputMethod(b.h, VROverlayInputMethod_Mouse);
      ov->SetOverlayFlag(b.h, VROverlayFlags_MakeOverlaysInteractiveIfVisible, true);
      ov->SetOverlayMouseScale(b.h, &scale);
      ov->SetOverlayFromFile(b.h, b.img.c_str());
      ov->ShowOverlay(b.h);
    }
    if (!ok) { VR_Shutdown(); sleep(5); continue; }
    bool lastRec = false, attached = false, quit = false, shown = true;
    while (!quit) {
      if (!attached) {
        TrackedDeviceIndex_t idx = sys->GetTrackedDeviceIndexForControllerRole(TrackedControllerRole_LeftHand);
        if (idx != k_unTrackedDeviceIndexInvalid) {
          for (auto &b : btns) {
            HmdMatrix34_t m = {{{1, 0, 0, b.dx}, {0, 0.7f, 0.7f, ty}, {0, -0.7f, 0.7f, tz}}};
            ov->SetOverlayTransformTrackedDeviceRelative(b.h, idx, &m);
          }
          attached = true; logmsg("attached to the left controller");
        }
      }
      bool r = recording();
      // Visible only while the dashboard is open (or while recording), so it stays out of the way in games.
      bool want = r || ov->IsDashboardVisible();
      if (want != shown) { for (auto &b : btns) { if (want) ov->ShowOverlay(b.h); else ov->HideOverlay(b.h); } shown = want; }
      if (r != lastRec) { ov->SetOverlayFromFile(btns[0].h, (r ? rec : btns[0].img).c_str()); lastRec = r; }
      VREvent_t ev;
      for (auto &b : btns)
        while (ov->PollNextOverlayEvent(b.h, &ev, sizeof ev))
        {
          if (ev.eventType == VREvent_MouseButtonDown) logmsg(b.name);
          if (ev.eventType == VREvent_MouseButtonDown) {
            ov->TriggerLaserMouseHapticVibration(b.h, 0.05f, 100.f, 1.f);
            if (b.deferred) b.pending++;      // the keys fire when the laser leaves the button
            else system(b.cmd.c_str());
          } else if (ev.eventType == VREvent_FocusLeave && b.pending > 0) {
            for (; b.pending > 0; b.pending--) { system(b.cmd.c_str()); usleep(150000); }
          }
        }
      while (sys->PollNextEvent(&ev, sizeof ev))
        if (ev.eventType == VREvent_Quit) { quit = true; break; }
        else if (ev.eventType == VREvent_TrackedDeviceRoleChanged) attached = false;
      usleep(30000);
    }
    for (auto &b : btns) ov->DestroyOverlay(b.h);
    VR_Shutdown(); logmsg("SteamVR closed");
    sleep(5);
  }
}
