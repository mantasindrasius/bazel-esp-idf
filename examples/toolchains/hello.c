// A freestanding program: no C library, no startup files. It only has to compile and link with
// the chip compiler that bazel_esp_idf registers.
static volatile int counter;

static int add(int a, int b) { return a + b; }

void _start(void) {
  for (;;) {
    counter = add(counter, 1);
  }
}
