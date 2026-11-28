#include "esp_idf_version.h"
#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

// The app must build against ESP-IDF 5 headers, not any other SDK.
_Static_assert(ESP_IDF_VERSION_MAJOR == 5, "this example expects ESP-IDF 5");

static const char* kTag = "hello";

static void hello_task(void* arg) {
  (void)arg;
  for (;;) {
    ESP_LOGI(kTag, "Hello from ESP-IDF %s", esp_get_idf_version());
    vTaskDelay(pdMS_TO_TICKS(1000));
  }
}

void app_main(void) { xTaskCreate(hello_task, "hello", 4096, NULL, 5, NULL); }
