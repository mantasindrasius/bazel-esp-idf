/* A Zigbee end device (ZED) on esp32c6: starts the Zigbee stack and joins a network. The
 * arduino-esp32 4.0.0 esp32c6 libs are built with CONFIG_ZB_ENABLED=y and CONFIG_ZB_ZED=y.
 *
 * The package ships esp-zigbee-lib 2.x, whose application API is esp_zigbee.h. The classic
 * esp_zb_* names of the IDF light-bulb examples exist only in the package's compat layer, which
 * its headers gate on an undefined CONFIG_ZB_SDK_1xx and its include flags never expose (no
 * -I of the compat/ directory) — so this port uses the modern API the package actually serves.
 */
#include "esp_log.h"
#include "esp_zigbee.h"

static const char *TAG = "zigbee_ed";

static bool zigbee_signal_handler(const ezb_app_signal_t *signal) {
  ESP_LOGI(TAG, "Zigbee signal 0x%x", (unsigned)ezb_app_signal_get_type(signal));
  return true;
}

void app_main(void) {
  ESP_ERROR_CHECK(ezb_app_signal_add_handler(zigbee_signal_handler));

  esp_zigbee_config_t config = {
      .device_config =
          {
              .device_type = EZB_NWK_DEVICE_TYPE_END_DEVICE,
              .install_code_policy = false,
              .zed_config = {.ed_timeout = EZB_NWK_ED_TIMEOUT_64MIN, .keep_alive = 3000},
          },
      .platform_config =
          {
              .radio_config = {.radio_mode = ESP_ZIGBEE_RADIO_MODE_NATIVE},
          },
  };
  ESP_ERROR_CHECK(esp_zigbee_init(&config));
  ESP_ERROR_CHECK(esp_zigbee_start(false));
  esp_zigbee_launch_mainloop();
}
