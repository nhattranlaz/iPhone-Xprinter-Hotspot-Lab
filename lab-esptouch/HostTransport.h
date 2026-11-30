#ifndef XPL_HOST_TRANSPORT_H
#define XPL_HOST_TRANSPORT_H
#include <stdint.h>
/* Addresses are host-order IPv4 integers. Pure: no network operations. */
int xpl_host_broadcast(uint32_t ip, uint32_t mask, uint32_t *broadcast);
/* Native preflight is deliberately disabled unless separately authorized at build time.
 * No datagram send API is present. Return 0 only if socket configured and closed. */
int xpl_host_bind_check(uint32_t index, uint32_t source, int multicast, int *stage);
#endif
