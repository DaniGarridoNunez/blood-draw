// What a Mac window can take that Blood v0.0.26 does not pass on: files and pictures dropped on it,
// and the trackpad's pinch and two-finger double tap. The C side of src/mac_bridge.blood; change both
// together. On other systems native/mac_stub.c answers that there is nothing.
//
// Attach, detach and the AppKit callbacks belong to the main thread. The queue has a lock of its own.

#ifndef BLOOD_DRAW_MAC_BRIDGE_H
#define BLOOD_DRAW_MAC_BRIDGE_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// What blood_draw_mac_next returns. Points are logical, from the top left of the window's content.
#define BLOOD_DRAW_MAC_NONE       0u
#define BLOOD_DRAW_MAC_MAGNIFY    1u // amount is the growth since the last one, below 0 to zoom out.
#define BLOOD_DRAW_MAC_SMART_ZOOM 2u
#define BLOOD_DRAW_MAC_HOVER      3u // amount is 1 while something that can be dropped is over the window, then 0.
#define BLOOD_DRAW_MAC_FILES      4u // The payload is UTF-8 paths, each ended by a NUL.
#define BLOOD_DRAW_MAC_PNG        5u // The payload is a PNG. One above the limit has its size and no payload.

#define BLOOD_DRAW_MAC_MAX_PNG (32u * 1024u * 1024u)

// Starts to listen on the app's window. `extensions` are the file endings to take, separated by spaces.
// Returns false when there is no window.
bool blood_draw_mac_attach(const uint8_t *extensions, size_t extensions_len);
void blood_draw_mac_detach(void);

// Takes the oldest event out of the queue. Its payload stays until the next call.
uint32_t blood_draw_mac_next(float *x, float *y, float *amount, uint64_t *payload_len);
// Copies the payload when `out_len` is its exact length, and returns whether it did.
bool blood_draw_mac_payload(uint8_t *out, size_t out_len);

#endif
