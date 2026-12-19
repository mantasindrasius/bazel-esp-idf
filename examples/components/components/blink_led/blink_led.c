#include "blink_led.h"

#include "esp_log.h"

static const char *TAG = "blink_led";

void blink_led_init(void) { ESP_LOGI(TAG, "blink_led component ready"); }
