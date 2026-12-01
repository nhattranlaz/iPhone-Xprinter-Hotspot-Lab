#include "XPLDarwinIPv4.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static unsigned n;
static void check(const char *name, bool ok) {
    if (!ok) { fprintf(stderr, "FAIL %s\n", name); exit(1); }
    ++n; printf("PASS %s\n", name);
}
static bool decode_exact(size_t len, uint32_t v, bool mask, uint32_t want) {
    uint8_t *p = calloc(len, 1);
    if (!p) exit(2);
    p[0] = (uint8_t)len; p[1] = 2;
    for (size_t i=4;i<len && i<8;i++) p[i]=(uint8_t)(v >> (8*(7-i)));
    uint32_t out=0;
    bool ok=xpl_decode_darwin_ipv4(p,len,mask,&out) && out==want;
    free(p); return ok;
}
int main(void) {
    check("observed length 5 synthetic /8", decode_exact(5,0xff000000,true,0xff000000));
    check("length 6 synthetic /16", decode_exact(6,0xffff0000,true,0xffff0000));
    check("length 7 synthetic /24", decode_exact(7,0xffffff00,true,0xffffff00));
    check("observed length 8 synthetic /28", decode_exact(8,0xfffffff0,true,0xfffffff0));
    check("length 8 synthetic /32", decode_exact(8,0xffffffff,true,0xffffffff));
    check("full length 16 mask", decode_exact(16,0xffffff00,true,0xffffff00));
    check("full length 16 ordinary address", decode_exact(16,0xc0000201,false,0xc0000201));
    uint8_t a[16]={16,2,0,0,192,0,2,1}; uint32_t out=0x12345678;
    check("null source", !xpl_decode_darwin_ipv4(NULL,16,true,&out));
    check("null output", !xpl_decode_darwin_ipv4(a,16,true,NULL));
    check("zero available bytes", !xpl_decode_darwin_ipv4(a,0,true,&out));
    uint8_t short1[1]={1};
    check("one byte allocation", !xpl_decode_darwin_ipv4(short1,1,true,&out));
    check("reported size mismatch", !xpl_decode_darwin_ipv4(a,8,true,&out));
    uint8_t big[17]={17,2,0,0,255};
    check("oversize rejected", !xpl_decode_darwin_ipv4(big,17,true,&out));
    uint8_t fam[8]={8,30,0,0,255,255,255,0};
    check("IPv6 family rejected", !xpl_decode_darwin_ipv4(fam,8,true,&out));
    fam[1]=0; check("unknown family rejected", !xpl_decode_darwin_ipv4(fam,8,true,&out));
    uint8_t noaddr[4]={4,2,0,0};
    check("empty mask rejected", !xpl_decode_darwin_ipv4(noaddr,4,true,&out));
    uint8_t zero[5]={5,2,0,0,0};
    check("zero mask rejected", !xpl_decode_darwin_ipv4(zero,5,true,&out));
    uint8_t bad[8]={8,2,0,0,255,0,255,0};
    check("noncontiguous mask rejected", !xpl_decode_darwin_ipv4(bad,8,true,&out));
    uint8_t small[8]={8,2,0,0,192,0,2,1};
    check("compact ordinary address rejected", !xpl_decode_darwin_ipv4(small,8,false,&out));
    check("failure leaves output untouched", out==0x12345678);
    for (unsigned prefix=1;prefix<=32;prefix++) {
        uint32_t v=UINT32_MAX << (32-prefix);
        size_t len=4+(prefix+7)/8;
        if (!decode_exact(len,v,true,v) || !decode_exact(16,v,true,v)) exit(3);
    }
    check("all 32 nonzero prefixes compact and full", true);
    for (size_t len=5;len<=16;len++) if (!decode_exact(len,0xff000000,true,0xff000000)) exit(4);
    check("all supported mask lengths",true);
    printf("TOTAL %u/%u\n",n,n); return 0;
}
