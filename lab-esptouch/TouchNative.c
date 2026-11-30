#include "TouchNative.h"
#include "Preflight.h"
#include <errno.h>
#if defined(__APPLE__) && defined(XPL_ENABLE_HOST_PREFLIGHT) && defined(XPL_ENABLE_ESPTOUCH_SEND)
#include <TargetConditionals.h>
#if TARGET_OS_IOS && !TARGET_OS_SIMULATOR
#include <sys/socket.h>
#include <netinet/in.h>
#include <unistd.h>
#include <fcntl.h>
#include <string.h>
#define TOUCH_NATIVE 1
#endif
#endif
int xpl_touch_open(uint32_t index,uint32_t source,uint32_t mask,uint16_t port,int *fd) {
 if (!fd) return EINVAL;
 *fd=-1;
#if defined(TOUCH_NATIVE) && defined(IP_BOUND_IF)
 if (port!=18266 && port!=28266 && port!=38266 && port!=48266) return EINVAL;
 uint32_t end=0;if (!index || xpl_host_broadcast(source,mask,&end)!=0) return EINVAL;
 XPLRow rows[256];size_t count=0;int e=xpl_snapshot(rows,256,&count),matched=0;
 if (e) return e;
 for (size_t i=0;i<count;i++) if (rows[i].index==index && rows[i].ip==source && rows[i].mask==mask && rows[i].kind==1 && rows[i].up && rows[i].broadcast) matched=1;
 if (!matched) return EADDRNOTAVAIL;
 int s=socket(AF_INET,SOCK_DGRAM,0);if (s<0) return errno;
 int one=1,flags=fcntl(s,F_GETFL,0);
 struct sockaddr_in a={0},actual={0};a.sin_len=sizeof(a);a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(source);a.sin_port=htons(port);
 socklen_t len=sizeof(actual);
 if (flags<0 || fcntl(s,F_SETFL,flags|O_NONBLOCK)<0 || setsockopt(s,IPPROTO_IP,IP_BOUND_IF,&index,sizeof(index))<0 || setsockopt(s,SOL_SOCKET,SO_BROADCAST,&one,sizeof(one))<0 || bind(s,(struct sockaddr *)&a,sizeof(a))<0 || getsockname(s,(struct sockaddr *)&actual,&len)<0) {e=errno;if(close(s)!=0){*fd=-2;return EIO;}return e;}
 if (len<sizeof(actual) || actual.sin_family!=AF_INET || actual.sin_addr.s_addr!=a.sin_addr.s_addr || actual.sin_port!=a.sin_port) {if(close(s)!=0){*fd=-2;return EIO;}return EADDRNOTAVAIL;}
 *fd=s;return 0;
#else
 (void)index;(void)source;(void)mask;(void)port;return ENOTSUP;
#endif
}
#if defined(TOUCH_NATIVE)
static int transmit(int fd,uint32_t ip,uint16_t port,const uint8_t *data,size_t n) {
 struct sockaddr_in a={0};a.sin_len=sizeof(a);a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(ip);a.sin_port=htons(port);
 ssize_t sent=sendto(fd,data,n,0,(struct sockaddr *)&a,sizeof(a));return sent<0 ? errno : (size_t)sent==n ? 0 : EIO;
}
#endif
int xpl_touch_send(int fd,uint32_t destination,size_t length,uint8_t fill) {
#if defined(TOUCH_NATIVE)
 if (fd<0 || length==0 || length>1200 || (fill!=0 && fill!=49)) return EINVAL;
 uint8_t bytes[1200];memset(bytes,fill,length);return transmit(fd,destination,7001,bytes,length);
#else
 (void)fd;(void)destination;(void)length;(void)fill;return ENOTSUP;
#endif
}
int xpl_touch_receive(int fd,uint8_t *buf,size_t cap,size_t *len,uint32_t *source,uint16_t *port) {
 if (!len || !source || !port) return EINVAL;
 *len=0;*source=0;*port=0;
#if defined(TOUCH_NATIVE)
 if (fd<0 || !buf || cap<128 || cap>1200) return EINVAL;
 struct sockaddr_in a={0};socklen_t alen=sizeof(a);
 ssize_t n=recvfrom(fd,buf,cap,0,(struct sockaddr *)&a,&alen);
 if (n<0) return errno;
 if ((size_t)n>=cap) return EMSGSIZE;
 if (alen<sizeof(a) || a.sin_family!=AF_INET) return EPROTO;
 *len=(size_t)n;*source=ntohl(a.sin_addr.s_addr);*port=ntohs(a.sin_port);return 0;
#else
 (void)fd;(void)buf;(void)cap;return ENOTSUP;
#endif
}
int xpl_touch_reply(int fd,uint32_t source,uint16_t port) {
#if defined(TOUCH_NATIVE)
 if (fd<0 || port==0) return EINVAL;
 const uint8_t ack=1;return transmit(fd,source,port,&ack,1);
#else
 (void)fd;(void)source;(void)port;return ENOTSUP;
#endif
}
int xpl_touch_close(int fd) {
#if defined(TOUCH_NATIVE)
 return close(fd)==0 ? 0 : errno;
#else
 (void)fd;return ENOTSUP;
#endif
}
