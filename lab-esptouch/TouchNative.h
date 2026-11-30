#ifndef XPL_TOUCH_NATIVE_H
#define XPL_TOUCH_NATIVE_H
#include <stdint.h>
#include <stddef.h>
/* All IPv4 numbers are host-order. Native I/O is disabled unless explicitly enabled. */
int xpl_touch_open(uint32_t index,uint32_t source,uint32_t mask,uint16_t port,int *fd);
int xpl_touch_send(int fd,uint32_t destination,size_t length,uint8_t fill);
int xpl_touch_receive(int fd,uint8_t *buf,size_t cap,size_t *len,uint32_t *source,uint16_t *port);
int xpl_touch_reply(int fd,uint32_t source,uint16_t port);
int xpl_touch_close(int fd);
#endif
