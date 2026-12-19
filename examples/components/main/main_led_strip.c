#include "blink_led.h"
#include "led_strip.h"

void app_main(void) {
  blink_led_init();
  led_strip_config_t strip_config = {.strip_gpio_num = 8, .max_leds = 1};
  led_strip_rmt_config_t rmt_config = {.resolution_hz = 10 * 1000 * 1000};
  led_strip_handle_t strip;
  led_strip_new_rmt_device(&strip_config, &rmt_config, &strip);
}
