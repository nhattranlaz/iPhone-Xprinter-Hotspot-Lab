package com.wwt2.printreceiver;

import java.io.IOException;

/** Streaming, conservative ESC/POS subset; never interprets data inside a raster as commands. */
public final class EscPosDecoder {
 @FunctionalInterface public interface Reply { void send(int value) throws IOException; }
 public int inits,cuts,rasters,feeds,dleQueries,paperQueries,replies;
 public long rasterExpected,rasterReceived;
 public boolean unsupported;
 private final int[] cmd=new int[8];
 private int size,need;
 private long remaining;

 public void accept(int value,Reply reply)throws IOException {
  int b=value&255;
  if(unsupported)return;
  if(remaining>0){rasterReceived++;if(--remaining==0)rasters++;return;}
  if(size==0){
   if(b==0x1b||b==0x1d||b==0x10){cmd[0]=b;size=1;need=2;}
   else if(b<0x20&&b!=9&&b!=10&&b!=13)unsupported=true;
   return;
  }
  cmd[size++]=b;
  if(size==2){
   int p=cmd[0],op=cmd[1];
   if(p==0x1b&&op==0x40){inits++;clear();}
   else if(p==0x1b&&op==0x64)need=3;
   else if(p==0x1d&&op==0x56)need=3;
   else if(p==0x1d&&op==0x76)need=8;
   else if((p==0x10&&op==4)||(p==0x1d&&op==0x72))need=3;
   else reject();
   return;
  }
  if(cmd[0]==0x1d&&cmd[1]==0x76){
   if(size==3&&cmd[2]!=0x30){reject();return;}
   if(size==4&&!(b<=3||(b>=48&&b<=51))){reject();return;}
   if(size==8){
    long x=cmd[4]+(cmd[5]<<8),y=cmd[6]+(cmd[7]<<8);
    if(x==0||y==0){reject();return;}
    remaining=x*y;rasterExpected+=remaining;clear();
   }
   return;
  }
  if(cmd[0]==0x1d&&cmd[1]==0x56&&size==3){
   if(b==65||b==66){need=4;return;}
   if(b==0||b==1||b==48||b==49){cuts++;clear();return;}
   reject();return;
  }
  if(size!=need)return;
  if(cmd[0]==0x1b&&cmd[1]==0x64){feeds++;clear();return;}
  if(cmd[0]==0x1d&&cmd[1]==0x56){cuts++;clear();return;}
  // Reference generic ESC/POS normal state: not actual sensor/cutter/physical delivery.
  if(cmd[0]==0x10&&cmd[1]==4&&b>=1&&b<=4){dleQueries++;clear();reply.send(0x12);replies++;return;}
  if(cmd[0]==0x1d&&cmd[1]==0x72&&(b==1||b==49)){paperQueries++;clear();reply.send(0x00);replies++;return;}
  reject();
 }
 private void clear(){size=0;need=0;}
 private void reject(){unsupported=true;clear();}
 public boolean complete(){return !unsupported&&size==0&&remaining==0;}
 public long pendingRaster(){return remaining;}
 public boolean pendingCommand(){return size!=0;}
 public String report(){return "escpos="+(unsupported?"UNSUPPORTED_TAIL":complete()?"SUPPORTED_BOUNDARIES_COMPLETE":"PARTIAL")+"; init="+inits+"; raster_complete="+rasters+"; feed="+feeds+"; cut="+cuts+
  "\nraster_declared_bytes="+rasterExpected+"; raster_received_bytes="+rasterReceived+"; raster_pending_bytes="+remaining+"; partial_command="+pendingCommand()+
  "\nstatus_profile=GENERIC_NORMAL_SIMULATED; dle_eot_queries="+dleQueries+"; gs_r_paper_queries="+paperQueries+"; reply_writes="+replies+"; dle_eot_reply=12_hex; gs_r_paper_reply=00_hex; unsolicited_reply=false";}
}
