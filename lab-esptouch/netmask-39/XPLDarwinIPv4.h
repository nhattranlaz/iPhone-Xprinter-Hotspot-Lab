#ifndef XPL_DARWIN_IPV4_H
#define XPL_DARWIN_IPV4_H
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

/* Darwin sockaddr_in byte layout, not the Linux sockaddr ABI. The Apple
 * wrapper below verifies the layout against the platform headers. */
static inline bool xpl_decode_darwin_ipv4(const uint8_t *bytes, size_t count,
                                          bool mask, uint32_t *out) {
    if (!bytes || !out || count < 2 || count > 16) return false;
    if (bytes[0] != count || bytes[1] != 2) return false;
    if (mask ? count < 5 : count != 16) return false;
    uint32_t value = 0;
    for (size_t i = 4; i < 8; ++i) {
        value <<= 8;
        if (i < count) value |= bytes[i];
    }
    if (mask) {
        uint32_t inverse = ~value;
        /* /0 is deliberately not an eligible local route. */
        if (!value || (inverse & (inverse + UINT32_C(1))) != 0) return false;
    }
    *out = value;
    return true;
}

#if defined(__APPLE__)
#include <sys/socket.h>
#include <netinet/in.h>
_Static_assert(sizeof(struct sockaddr_in) == 16, "Darwin IPv4 size changed");
_Static_assert(offsetof(struct sockaddr_in, sin_len) == 0, "Darwin length offset changed");
_Static_assert(offsetof(struct sockaddr_in, sin_family) == 1, "Darwin family offset changed");
_Static_assert(offsetof(struct sockaddr_in, sin_addr) == 4, "Darwin address offset changed");
_Static_assert(sizeof(struct in_addr) == 4 && AF_INET == 2, "Darwin IPv4 layout changed");
/* Only for OS-owned getifaddrs sockaddr pointers. sa_len is the available
 * byte count supplied by Darwin. Never cast a compact mask to sockaddr_in. */
static inline bool xpl_read_darwin_ipv4(const struct sockaddr *sa,
                                        bool mask, uint32_t *out) {
    if (!sa) return false;
    const uint8_t *bytes = (const uint8_t *)(const void *)sa;
    return xpl_decode_darwin_ipv4(bytes, bytes[0], mask, out);
}
#endif
#endif
