#include "XPLInterface.h"
#if defined(__APPLE__)
#include <sys/socket.h>
#include <sys/ioctl.h>
#include <sys/sockio.h>
#include <net/if.h>
#include <string.h>
#include <unistd.h>
#endif
int xpl_interface_kind(const char *name) {
#if defined(__APPLE__) && defined(SIOCGIFFUNCTIONALTYPE) && defined(ifr_functional_type) && defined(IFRTYPE_FUNCTIONAL_WIFI_INFRA) && defined(IFRTYPE_FUNCTIONAL_WIRED)
    if (!name || strlen(name) >= IFNAMSIZ) return 0;
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) return 0;
    struct ifreq req = {0};
    memcpy(req.ifr_name, name, strlen(name) + 1);
    int rc = ioctl(fd, SIOCGIFFUNCTIONALTYPE, &req);
    close(fd);
    if (rc != 0) return 0;
    if (req.ifr_functional_type == IFRTYPE_FUNCTIONAL_WIRED || req.ifr_functional_type == IFRTYPE_FUNCTIONAL_WIFI_INFRA) return 1;
    if (req.ifr_functional_type == IFRTYPE_FUNCTIONAL_UNKNOWN) return 0;
    return 2;
#else
    (void)name;
    return 0;
#endif
}
