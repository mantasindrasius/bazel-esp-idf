/* A Zigbee end device (ZED) on esp32c6: starts the Zigbee stack and joins a network. The
 * arduino-esp32 4.0.0 esp32c6 libs are built with CONFIG_ZB_ENABLED=y and CONFIG_ZB_ZED=y. */
#include "esp_log.h"
#include "esp_zigbee_core.h"

static const char *TAG = "zigbee_ed";

void esp_zb_app_signal_handler(esp_zb_app_signal_t *signal) {
  ESP_LOGI(TAG, "Zigbee signal 0x%x", (unsigned)*signal->p_app_signal);
}

void app_main(void) {
  esp_zb_cfg_t config = {
      .esp_zb_role = ESP_ZB_DEVICE_TYPE_ED,
      .install_code_policy = false,
      .nwk_cfg.zed_cfg = {.ed_timeout = ESP_ZB_ED_AGING_TIMEOUT_64MIN, .keep_alive = 3000},
  };
  esp_zb_init(&config);
  ESP_ERROR_CHECK(esp_zb_start(false));
  esp_zb_stack_main_loop();
}
