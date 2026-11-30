#include "Preflight.h"
#include <errno.h>
#if defined(__APPLE__) && defined(XPL_ENABLE_HOST_PREFLIGHT)
#include <TargetConditionals.h>
#if TARGET_OS_IOS && !TARGET_OS_SIMULATOR
#include <sys/socket.h>
#include <sys/ioctl.h>
#include <sys/sockio.h>
#include <net/if.h>
#include <netinet/in.h>
#include <ifaddrs.h>
#include <string.h>
#include <unistd.h>
#define XPL_NATIVE 1
#endif
#endif
#if defined(XPL_NATIVE)
static int classify(int fd, const char *name, unsigned flags) {
    if (flags & (IFF_LOOPBACK | IFF_POINTOPOINT)) return 2;
#if defined(SIOCGIFFUNCTIONALTYPE) && defined(ifr_functional_type) && defined(IFRTYPE_FUNCTIONAL_WIFI_INFRA) && defined(IFRTYPE_FUNCTIONAL_WIRED)
    if (strlen(name)>=IFNAMSIZ) return 0;
    struct ifreq q={0}; memcpy(q.ifr_name,name,strlen(name)+1);
    if (ioctl(fd,SIOCGIFFUNCTIONALTYPE,&q)!=0) return 0;
    if (q.ifr_functional_type==IFRTYPE_FUNCTIONAL_WIFI_INFRA || q.ifr_functional_type==IFRTYPE_FUNCTIONAL_WIRED) return 1;
#ifdef IFRTYPE_FUNCTIONAL_CELLULAR
    if (q.ifr_functional_type==IFRTYPE_FUNCTIONAL_CELLULAR) return 2;
#endif
#ifdef IFRTYPE_FUNCTIONAL_WIFI_AWDL
    if (q.ifr_functional_type==IFRTYPE_FUNCTIONAL_WIFI_AWDL) return 2;
#endif
#else
    (void)fd; (void)name;
#endif
    return 0;
}
static int equal(XPLRow a,XPLRow b) {return a.index==b.index && a.ip==b.ip && a.mask==b.mask && a.kind==b.kind && a.up==b.up && a.broadcast==b.broadcast;}
#endif
int xpl_snapshot(XPLRow *rows,size_t capacity,size_t *count) {
    if (!count) return EINVAL;
    *count=0;
#if defined(XPL_NATIVE)
    if (!rows || !capacity || capacity>256) return EINVAL;
    struct ifaddrs *list=NULL;
    if (getifaddrs(&list)!=0) return errno;
    int fd=socket(AF_INET,SOCK_DGRAM,0);
    if (fd<0) {int e=errno;freeifaddrs(list);return e;}
    int error=0;size_t n=0;
    for (struct ifaddrs *p=list;p;p=p->ifa_next) {
        if (!p->ifa_name || !p->ifa_addr || !p->ifa_netmask || p->ifa_addr->sa_family!=AF_INET || p->ifa_netmask->sa_family!=AF_INET || p->ifa_addr->sa_len<sizeof(struct sockaddr_in) || p->ifa_netmask->sa_len<sizeof(struct sockaddr_in)) continue;
        XPLRow r={0};r.index=if_nametoindex(p->ifa_name);
        if (!r.index) continue;
        r.ip=ntohl(((struct sockaddr_in *)p->ifa_addr)->sin_addr.s_addr);
        r.mask=ntohl(((struct sockaddr_in *)p->ifa_netmask)->sin_addr.s_addr);
        r.kind=classify(fd,p->ifa_name,p->ifa_flags);r.up=(p->ifa_flags&IFF_UP)!=0;r.broadcast=(p->ifa_flags&IFF_BROADCAST)!=0;
        if (n==capacity) {error=ENOSPC;break;}
        rows[n++]=r;
    }
    freeifaddrs(list);
    if (close(fd)!=0 && !error) error=errno;
    if (!error) *count=n;
    return error;
#else
    (void)rows;(void)capacity;return ENOTSUP;
#endif
}
int xpl_preflight_bind(XPLRow expected,int multicast,int *stage) {
    if (!stage) return EINVAL;
    *stage=0;
#if defined(XPL_NATIVE) && defined(IP_BOUND_IF)
    uint32_t end=0;
    if (expected.kind!=1 || !expected.index || !expected.up || !expected.broadcast || (multicast!=0 && multicast!=1) || xpl_host_broadcast(expected.ip,expected.mask,&end)!=0) return EINVAL;
    XPLRow rows[256];size_t n=0;int e=xpl_snapshot(rows,256,&n),found=0;
    if (e) return e;
    for (size_t i=0;i<n;i++) if (equal(rows[i],expected)) found=1;
    if (!found) return EADDRNOTAVAIL;
    *stage=1;
    int fd=socket(AF_INET,SOCK_DGRAM,0);
    if (fd<0) return errno;
    int one=1;struct sockaddr_in local={0},actual={0};socklen_t len=sizeof(actual);
    local.sin_len=sizeof(local);local.sin_family=AF_INET;local.sin_addr.s_addr=htonl(expected.ip);
    if (setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&expected.index,sizeof(expected.index))!=0) {e=errno;goto done;}
    *stage=2;
    if (bind(fd,(struct sockaddr *)&local,sizeof(local))!=0) {e=errno;goto done;}
    *stage=3;
    if (multicast) {if (setsockopt(fd,IPPROTO_IP,IP_MULTICAST_IF,&local.sin_addr,sizeof(local.sin_addr))!=0) {e=errno;goto done;}}
    else if (setsockopt(fd,SOL_SOCKET,SO_BROADCAST,&one,sizeof(one))!=0) {e=errno;goto done;}
    *stage=4;
    if (getsockname(fd,(struct sockaddr *)&actual,&len)!=0) {e=errno;goto done;}
    if (len<sizeof(actual) || actual.sin_family!=AF_INET || actual.sin_addr.s_addr!=local.sin_addr.s_addr) {e=EADDRNOTAVAIL;goto done;}
    *stage=5;
 done:
    if (close(fd)!=0 && !e) e=errno;
    return e;
#else
    (void)expected;(void)multicast;return ENOTSUP;
#endif
}
