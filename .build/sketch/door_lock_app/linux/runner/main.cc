#line 1 "/Users/psl/hanif_3.0/Door-lock-ai-main/door_lock_app/linux/runner/main.cc"
#include "my_application.h"

int main(int argc, char** argv) {
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
