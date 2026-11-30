#ifndef XPL_PREFLIGHT_H
#define XPL_PREFLIGHT_H
#include <stdint.h>
#include <stddef.h>
#include "HostTransport.h"
/* Host-order IPv4, normalized flags. Kind: 0 unknown, 1 local candidate, 2 excluded. */
typedef struct { uint32_t index, ip, mask; int32_t kind; uint32_t up, broadcast; } XPLRow;
/* Native implementation requires a separately approved compile flag; no packet API. */
int xpl_snapshot(XPLRow *rows, size_t capacity, size_t *count);
int xpl_preflight_bind(XPLRow expected, int multicast, int *stage);
#endif
