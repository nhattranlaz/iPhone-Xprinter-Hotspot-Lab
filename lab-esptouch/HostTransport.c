#include "HostTransport.h"
#include <errno.h>
#include <stddef.h>
int xpl_host_broadcast(uint32_t ip, uint32_t mask, uint32_t *broadcast) {
    if (!broadcast) return EINVAL;
    uint32_t inv = ~mask, network = ip & mask, end = network | inv;
    int local = (ip >> 24 == 10u || ip >> 20 == 0xac1u || ip >> 16 == 0xc0a8u);
    if (!local || mask == 0 || inv < 3 || (inv & (inv + 1u)) != 0 || ip == network || ip == end) return EINVAL;
    if (!((network >> 24 == 10u && end >> 24 == 10u) || (network >> 20 == 0xac1u && end >> 20 == 0xac1u) || (network >> 16 == 0xc0a8u && end >> 16 == 0xc0a8u))) return EINVAL;
    *broadcast = end;
    return 0;
}
#if defined(__APPLE__) && defined(XPL_ENABLE_NATIVE_BIND_CHECK)
#include <sys/socket.h>
#include <netinet/in.h>
#include <net/if.h>
#include <ifaddrs.h>
#include <unistd.h>
#endif
int xpl_host_bind_check(uint32_t index, uint32_t source, int multicast, int *stage) {
    if (!stage) return EINVAL;
    *stage = 0;
#if defined(__APPLE__) && defined(XPL_ENABLE_NATIVE_BIND_CHECK) && defined(IP_BOUND_IF)
    if (!index || (multicast != 0 && multicast != 1)) return EINVAL;
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list) != 0) return errno;
    int found = 0;
    for (struct ifaddrs *p=list; p; p=p->ifa_next) {
        if (!p->ifa_name || !p->ifa_addr || !p->ifa_netmask || p->ifa_addr->sa_family != AF_INET || p->ifa_netmask->sa_family != AF_INET || p->ifa_addr->sa_len < sizeof(struct sockaddr_in) || p->ifa_netmask->sa_len < sizeof(struct sockaddr_in)) continue;
        if (!(p->ifa_flags & IFF_UP) || !(p->ifa_flags & IFF_BROADCAST) || (p->ifa_flags & (IFF_LOOPBACK | IFF_POINTOPOINT))) continue;
        uint32_t actual=ntohl(((struct sockaddr_in *)p->ifa_addr)->sin_addr.s_addr), mask=ntohl(((struct sockaddr_in *)p->ifa_netmask)->sin_addr.s_addr), end;
        if (if_nametoindex(p->ifa_name)==index && actual==source && xpl_host_broadcast(actual,mask,&end)==0) found=1;
    }
    freeifaddrs(list);
    if (!found) return EADDRNOTAVAIL;
    *stage=1;
    int fd=socket(AF_INET,SOCK_DGRAM,0);
    if (fd<0) return errno;
    int error=0, one=1;
    struct sockaddr_in local={0}, actual={0};
    local.sin_len=sizeof(local); local.sin_family=AF_INET; local.sin_addr.s_addr=htonl(source);
    if (setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&index,sizeof(index))!=0) {error=errno; goto done;}
    *stage=2;
    if (bind(fd,(struct sockaddr *)&local,sizeof(local))!=0) {error=errno; goto done;}
    *stage=3;
    if (multicast) {
        if (setsockopt(fd,IPPROTO_IP,IP_MULTICAST_IF,&local.sin_addr,sizeof(local.sin_addr))!=0) {error=errno; goto done;}
    } else if (setsockopt(fd,SOL_SOCKET,SO_BROADCAST,&one,sizeof(one))!=0) {error=errno; goto done;}
    *stage=4;
    socklen_t len=sizeof(actual);
    if (getsockname(fd,(struct sockaddr *)&actual,&len)!=0) {error=errno; goto done;}
    if (actual.sin_family!=AF_INET || actual.sin_addr.s_addr!=local.sin_addr.s_addr) {error=EADDRNOTAVAIL; goto done;}
    *stage=5;
 done:
    if (close(fd)!=0 && !error) error=errno;
    return error;
#else
    (void)index; (void)source; (void)multicast;
    return ENOTSUP;
#endif
}
