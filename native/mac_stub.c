// mac_bridge.h where there is no AppKit.
#include "mac_bridge.h"

bool blood_draw_mac_attach(const uint8_t *extensions, size_t extensions_len) {
    (void)extensions;
    (void)extensions_len;
    return false;
}

void blood_draw_mac_detach(void) {}

uint32_t blood_draw_mac_next(float *x, float *y, float *amount, uint64_t *payload_len) {
    *x = 0.0f;
    *y = 0.0f;
    *amount = 0.0f;
    *payload_len = 0u;
    return BLOOD_DRAW_MAC_NONE;
}

bool blood_draw_mac_payload(uint8_t *out, size_t out_len) {
    (void)out;
    (void)out_len;
    return false;
}
