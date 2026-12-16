package com.wwt2.printreceiver;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.concurrent.*;

public final class PrinterContract {
 interface Checked { void run() throws Exception; }
 static int passed;
 static void check(boolean ok,String why){if(!ok)throw new AssertionError(why);}
 static void test(String label,Checked c)throws Exception{c.run();System.out.println("PASS "+label);passed++;}
 static byte[] b(int... a){byte[] out=new byte[a.length];for(int i=0;i<a.length;i++)out[i]=(byte)a[i];return out;}
 static byte[] join(byte[]... parts)throws IOException{ByteArrayOutputStream o=new ByteArrayOutputStream();for(byte[] p:parts)o.write(p);return o.toByteArray();}
 static byte[] settings()throws IOException{return join(b(27,64),"XPRINTER IOS CLEAN LAB\nTCP 9100 PASS\n\n\n".getBytes(StandardCharsets.UTF_8),b(29,86,66,0));}
 static byte[] raster(byte[] image,int x,int y)throws IOException{return join(b(27,64,29,118,48,0,x&255,x>>8,y&255,y>>8),image,b(27,100,3,29,86,66,0));}
 static EscPosDecoder parse(byte[] a,ByteArrayOutputStream out)throws Exception{
  EscPosDecoder d=new EscPosDecoder();for(byte v:a)d.accept(v&255,out::write);return d;
 }
 static class Rig implements AutoCloseable {
  final PrinterServer s;final BlockingQueue<PrinterServer.Result> results=new LinkedBlockingQueue<>();final CompletableFuture<Integer> port=new CompletableFuture<>();final CompletableFuture<String> end=new CompletableFuture<>();
  final Thread thread;
  Rig(int cap,int idle)throws Exception{this(cap,idle,"127.0.0.1");}
  Rig(int cap,int idle,String peer)throws Exception{
   s=new PrinterServer("127.0.0.1",peer,0,cap,idle);
   thread=new Thread(()->{try{end.complete(s.listen(port::complete,results::add));}catch(Throwable t){end.completeExceptionally(t);port.completeExceptionally(t);}});thread.start();
   port.get(3,TimeUnit.SECONDS);
  }
  Socket connect()throws Exception{Socket a=new Socket("127.0.0.1",port.get());a.setSoTimeout(1500);return a;}
  PrinterServer.Result result()throws Exception{PrinterServer.Result r=results.poll(3,TimeUnit.SECONDS);check(r!=null,"session logged");return r;}
  PrinterServer.Result send(byte[] a)throws Exception{try(Socket c=connect()){c.getOutputStream().write(a);c.shutdownOutput();check(c.getInputStream().read()==-1,"no unsolicited app response");}return result();}
  public void close()throws Exception{s.stop("OPERATOR");thread.join(3000);check(!thread.isAlive(),"listener stopped");}
 }
 public static void main(String[] args)throws Exception{
  test("settings fixture 45 bytes, init + one cut, no invented ACK",()->{
   ByteArrayOutputStream o=new ByteArrayOutputStream();EscPosDecoder d=parse(settings(),o);
   check(settings().length==45&&d.inits==1&&d.cuts==1&&d.complete()&&o.size()==0,"settings command decode");
  });
  test("raster payload shields embedded status/cut commands",()->{
   byte[] img=b(16,4,1,29,114,1,29,86,66,0,27,64);
   ByteArrayOutputStream o=new ByteArrayOutputStream();EscPosDecoder d=parse(raster(img,4,3),o);
   check(d.rasters==1&&d.rasterExpected==12&&d.rasterReceived==12&&d.cuts==1&&d.feeds==1&&d.complete()&&o.size()==0,"binary boundaries");
  });
  test("DLE EOT supported queries reply with documented normal status",()->{
   ByteArrayOutputStream o=new ByteArrayOutputStream();EscPosDecoder d=parse(b(16,4,1,16,4,2,16,4,3,16,4,4),o);
   check(Arrays.equals(o.toByteArray(),b(18,18,18,18))&&d.dleQueries==4&&d.replies==4&&d.complete(),"four statuses");
  });
  test("GS r paper status only; unsupported command suppresses later replies",()->{
   ByteArrayOutputStream o=new ByteArrayOutputStream();EscPosDecoder d=parse(b(29,114,1,29,114,49,29,97,1,16,4,1),o);
   check(Arrays.equals(o.toByteArray(),b(0,0))&&d.paperQueries==2&&d.replies==2&&!d.complete()&&d.unsupported,"no ASB or guessed status");
  });
  test("incomplete raster and incomplete command are distinct",()->{
   EscPosDecoder a=parse(b(29,118,48,0,4,0,3,0,1,2),new ByteArrayOutputStream());
   EscPosDecoder c=parse(b(29,86,66),new ByteArrayOutputStream());
   check(a.rasterExpected==12&&a.rasterReceived==2&&a.rasters==0&&!a.complete()&&a.pendingRaster()==10&&!c.complete()&&c.pendingCommand(),"truncation");
  });
  test("invalid raster dimensions and status are not guessed",()->{
   ByteArrayOutputStream o=new ByteArrayOutputStream();EscPosDecoder a=parse(b(29,118,48,0,0,0,1,0,16,4,1),o);
   EscPosDecoder c=parse(b(16,4,9,16,4,1),o);
   check(a.unsupported&&c.unsupported&&o.size()==0,"bad header/status");
  });
  test("persistent listener handles repeated discovery probes and separate jobs",()->{
   try(Rig r=new Rig(2097152,1200)){
    PrinterServer.Result a=r.send(b()),bb=r.send(b()),c=r.send(settings()),d=r.send(settings());
    check(a.terminal.equals("EOF")&&a.bytes==0&&bb.bytes==0&&c.bytes==45&&d.bytes==45&&d.id==4&&c.hash.equals("3b1e862f191f88db2b4547ab3d090717746d24efc6171e04185d051c92ee9fdf")&&c.fixture.equals("SETTINGS_EXACT")&&c.decoder.cuts==1,"persistent and exact");
    check(c.report().contains("paper_confirmation=false")&&!c.report().contains("XPRINTER IOS"),"privacy");
   }
  });
  test("two synthetic 40193-byte copies, one connection, two cuts",()->{
   byte[] image=new byte[40176];Arrays.fill(image,(byte)0x10);byte[] copy=raster(image,72,558);check(copy.length==40193,"fixture size");
   try(Rig r=new Rig(2097152,1200)){PrinterServer.Result a=r.send(join(copy,copy));
    check(a.bytes==80386&&a.decoder.rasters==2&&a.decoder.cuts==2&&a.decoder.rasterReceived==80352&&a.decoder.complete()&&a.terminal.equals("EOF"),"two per stream");
   }
  });
  test("split live status request returns before EOF; no final extra ACK",()->{
   try(Rig r=new Rig(2097152,2000);Socket c=r.connect()){
    c.getOutputStream().write(b(16,4));c.setSoTimeout(150);
    try{c.getInputStream().read();throw new AssertionError("premature response");}catch(SocketTimeoutException expected){}
    c.setSoTimeout(1000);c.getOutputStream().write(1);check(c.getInputStream().read()==18,"live DLE reply");
    c.getOutputStream().write(b(29,114,1));check(c.getInputStream().read()==0,"live GS r reply");
    c.shutdownOutput();check(c.getInputStream().read()==-1,"no extra ACK");
    PrinterServer.Result a=r.result();check(a.bytes==6&&a.decoder.replies==2&&a.decoder.complete(),"reply log");
   }
  });
  test("session timeout logs partial and next job remains accepted",()->{
   try(Rig r=new Rig(2097152,250);Socket c=r.connect()){
    c.getOutputStream().write(b(29,118,48,0,4,0,3,0,7));PrinterServer.Result a=r.result();
    check(a.terminal.equals("READ_TIMEOUT")&&a.bytes==9&&a.decoder.pendingRaster()==11,"partial timeout");
    check(r.send(settings()).bytes==45,"listener persists");
   }
  });
  test("EOF mid raster is not complete",()->{
   try(Rig r=new Rig(2097152,1000)){PrinterServer.Result a=r.send(b(29,118,48,0,4,0,3,0,1,2));
    check(a.terminal.equals("EOF")&&a.decoder.pendingRaster()==10&&!a.decoder.complete()&&a.fixture.equals("UNVERIFIED"),"EOF not complete");
   }
  });
  test("cap ends only offending stream",()->{
   try(Rig r=new Rig(2097152,1000)){check(r.send(settings()).bytes==45,"normal");}
   try(Rig r=new Rig(10,1000)){PrinterServer.Result a=r.send(new byte[11]);check(a.terminal.equals("OVERRUN")&&a.bytes==11,"cap");check(r.send(b()).bytes==0,"next accepted");}
  });
  test("wrong peer is rejected without reading",()->{
   try(Rig r=new Rig(2097152,1000,"127.0.0.2");Socket c=r.connect()){
    PrinterServer.Result a=r.result();check(a.terminal.equals("UNEXPECTED_PEER")&&a.bytes==0,"peer validation");
   }
  });
  test("operator stop interrupts active input and accept",()->{
   try(Rig r=new Rig(2097152,5000);Socket c=r.connect()){
    c.getOutputStream().write(b(16,4,1));check(c.getInputStream().read()==18,"active");
    r.s.stop("OPERATOR");check(r.result().terminal.equals("STOPPED"),"stopped result");
    check(r.end.get(2,TimeUnit.SECONDS).equals("OPERATOR"),"stopped listener");
   }
   try(Rig r=new Rig(2097152,5000)){r.s.stop("WIFI_LOST");check(r.end.get(2,TimeUnit.SECONDS).equals("WIFI_LOST"),"stop while accepting");}
  });
  test("invalid/public/wildcard bind rejected and occupied port reports failure",()->{
   for(String addr:List.of("0.0.0.0","8.8.8.8","localhost")){try{new PrinterServer(addr,"127.0.0.1",0,100,100);throw new AssertionError("unsafe bind");}catch(IllegalArgumentException expected){}}
   try(ServerSocket busy=new ServerSocket(0,1,InetAddress.getByName("127.0.0.1"))){
    PrinterServer s=new PrinterServer("127.0.0.1","127.0.0.1",busy.getLocalPort(),100,100);
    check(s.listen(p->{throw new AssertionError("unexpected bind");},a->{}).equals("BIND_FAILED"),"occupied port");
   }
  });
  test("log identifies analysis bytes omitted by cap and never claims complete payload",()->{
   try(Rig r=new Rig(10,1000)){PrinterServer.Result a=r.send(new byte[11]);check(a.report().contains("decoder_input_bytes=0")&&a.report().contains("stream_verified=false"),"explicit analysis coverage");}
  });
  test("abrupt socket termination does not terminate listener",()->{
   try(Rig r=new Rig(2097152,2000)){
    try(Socket c=r.connect()){c.getOutputStream().write(b(16,4,1));check(c.getInputStream().read()==18,"live response before reset");c.setSoLinger(true,0);}
    PrinterServer.Result a=r.result();check(a.bytes==3&&a.terminal.equals("SOCKET_ERROR_OR_RESET")&&a.fixture.equals("UNVERIFIED"),"reset evidence");
    check(r.send(settings()).fixture.equals("SETTINGS_EXACT"),"next job accepted");
   }
  });
  System.out.println(passed+"/17 PASS emulator contract");
 }
}
