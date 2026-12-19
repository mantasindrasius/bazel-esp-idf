#include "esp_log.h"

static const char *TAG = "hello";

// ERROR, not INFO: the prebuilt path's arduino-esp32 4.0.0 libs ship
// CONFIG_LOG_DEFAULT_LEVEL=1, which compiles INFO logs out entirely — ERROR is
// the one level this app prints on both build paths
// (docs/deferred-answers/2026-12-19-esp-idf-prebuilt-uart-log-level.md).
void app_main(void) { ESP_LOGE(TAG, "Hello from bazel_esp_idf"); }
