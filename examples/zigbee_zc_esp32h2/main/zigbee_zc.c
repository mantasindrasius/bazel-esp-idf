/* A Zigbee coordinator (ZC) on esp32h2: forms a network. Built on the source path with the managed
 * espressif/esp-zigbee-lib and espressif/esp-zboss-lib.
 *
 * The coordinator ports the classic esp_zb_* light-bulb API, which esp-zigbee-lib 2.x serves
 * through its compat layer: CONFIG_ZB_SDK_1xx=y in sdkconfig.defaults switches it on (and the
 * component then registers include/compat and links the .zczr variant prebuilt libs). The compat
 * headers #warn about every included file; this app opts in on purpose, so it silences the
 * deprecation warnings for the includes instead of dropping IDF's -Werror. */
#pragma GCC diagnostic ignored "-Wcpp"
#include "esp_log.h"
#include "esp_zigbee_core.h"

static const char *TAG = "zigbee_zc";

void esp_zb_app_signal_handler(esp_zb_app_signal_t *signal) {
  ESP_LOGI(TAG, "Zigbee signal 0x%x", (unsigned)*signal->p_app_signal);
}

void app_main(void) {
  esp_zb_cfg_t config = {
      .esp_zb_role = ESP_ZB_DEVICE_TYPE_COORDINATOR,
      .install_code_policy = false,
      .nwk_cfg.zczr_cfg = {.max_children = 10},
  };
  esp_zb_init(&config);
  ESP_ERROR_CHECK(esp_zb_start(false));
  esp_zb_stack_main_loop();
}
