package com.wwt2.printreceiver;
import java.net.*;
import java.io.*;
import java.util.concurrent.*;
import java.nio.charset.StandardCharsets;
public class ReceiverContract {
 static final String EXACT="3b1e862f191f88db2b4547ab3d090717746d24efc6171e04185d051c92ee9fdf";
 // Independent literal ESC/POS settings-test bytes from shipped TestPrintPayload49; cut verified below.
 static byte[] fixture(){try{ByteArrayOutputStream b=new ByteArrayOutputStream(); b.write(new byte[]{27,64}); b.write("XPRINTER IOS CLEAN LAB\nTCP 9100 PASS\n\n\n".getBytes(StandardCharsets.UTF_8)); b.write(new byte[]{29,86,66,0});return b.toByteArray();}catch(IOException e){throw new AssertionError(e);}}
 static void check(boolean ok,String msg){if(!ok)throw new AssertionError(msg);}
 static Receiver.Result run(byte[] bytes, boolean probe, boolean rst, boolean wrongPeer, int cap, long timeout) throws Exception {
  return runFixture(bytes,probe,rst,wrongPeer,cap,timeout,Receiver.Fixture.SETTINGS);
 }
 static Receiver.Result runFixture(byte[] bytes, boolean probe, boolean rst, boolean wrongPeer, int cap, long timeout, Receiver.Fixture mode) throws Exception {
  var s=new Receiver.Session("127.0.0.1",wrongPeer?"127.0.0.2":"127.0.0.1",0,mode,cap,timeout);
  try(var executor=Executors.newSingleThreadExecutor()) {var task=executor.submit((Callable<Receiver.Result>)s::receive); int port=s.awaitPort(2000); check(port>0,"listener failed to bind");
   if(probe)try(Socket sock=new Socket("127.0.0.1",port)){sock.shutdownOutput();}
   if(bytes!=null)try(Socket sock=new Socket("127.0.0.1",port)){if(!wrongPeer){sock.getOutputStream().write(bytes);sock.getOutputStream().flush();if(rst)sock.setSoLinger(true,0);else sock.shutdownOutput();}}
   return task.get(4,TimeUnit.SECONDS);
  } finally{s.stop();}
 }
 public static void main(String[] args) throws Exception {
  byte[] f=fixture(); check(f.length==45,"independent fixture length");
  var a=run(f,false,false,false,100,2000);check(a.bytes==45&&a.hash.equals(EXACT)&&a.status.equals("EXACT_STREAM_EOF")&&a.reads>0&&a.firstMs>=0&&a.lastMs>=a.firstMs,"exact peer SHA/EOF/timings"); System.out.println("PASS exact SHA/EOF/timings");
  var b=run(java.util.Arrays.copyOf(f,17),false,false,false,100,2000);check(b.bytes==17&&b.terminal.equals("EOF")&&b.status.equals("MISMATCH_OR_UNCERTAIN"),"partial EOF must not PASS");System.out.println("PASS short stream");
  byte[] changed=f.clone();changed[2]^=1;var c=run(changed,false,false,false,100,2000);check(c.bytes==45&&!c.hash.equals(EXACT)&&c.status.equals("MISMATCH_OR_UNCERTAIN"),"same count wrong digest rejected");System.out.println("PASS same-size wrong hash");
  var d=run(f,true,false,false,100,2000);check(d.emptyProbes==1&&d.connections==2&&d.status.equals("EXACT_STREAM_EOF"),"one clean empty probe plus payload");System.out.println("PASS one probe");
  var e=run(new byte[101],false,false,false,100,2000);check(e.bytes==101&&e.terminal.equals("OVERRUN")&&e.status.equals("MISMATCH_OR_UNCERTAIN"),"cap bounds stream");System.out.println("PASS size cap");
  var g=run(f,false,false,true,100,2000);check(g.terminal.equals("UNEXPECTED_PEER")&&g.bytes==0,"wrong peer never read");System.out.println("PASS wrong peer");
  var h=run(null,false,false,false,100,100);check(h.terminal.equals("ACCEPT_TIMEOUT")&&h.status.equals("NO_PAYLOAD"),"no connection is not stream loss");System.out.println("PASS accept deadline");
  var x=new Receiver.Session("127.0.0.1","127.0.0.1",0,Receiver.Fixture.SETTINGS,100,2000);try(var exec=Executors.newSingleThreadExecutor()){var future=exec.submit((Callable<Receiver.Result>)x::receive);int port=x.awaitPort(2000);check(port>0,"cancel listener bind");try(Socket sock=new Socket("127.0.0.1",port)){sock.getOutputStream().write(f,0,10);sock.getOutputStream().flush();Thread.sleep(50);x.stop("WIFI_LOST");var z=future.get(2,TimeUnit.SECONDS);check(z.stopReason.equals("WIFI_LOST")&&z.terminal.equals("STOPPED")&&!z.status.equals("EXACT_STREAM_EOF"),"stop must unblock read and not PASS");}}finally{x.stop();}System.out.println("PASS cancellation");
  var measured=runFixture(new byte[80386],false,false,false,100000,2000,Receiver.Fixture.MEASURE);check(measured.bytes==80386&&measured.terminal.equals("EOF")&&measured.status.equals("MEASURED_EOF_NOT_VERIFIED"),"unknown synthetic bytes not exact PASS");System.out.println("PASS measured stream without oracle");
  var twice=run(new byte[0],true,false,false,100,2000);check(twice.emptyProbes==1&&twice.connections==2&&twice.terminal.equals("SECOND_EMPTY_PROBE_STOP"),"second empty probe stops");System.out.println("PASS second empty probe stops");
  var slow=new Receiver.Session("127.0.0.1","127.0.0.1",0,Receiver.Fixture.SETTINGS,100,300);try(var exec=Executors.newSingleThreadExecutor()){var future=exec.submit((Callable<Receiver.Result>)slow::receive);int port=slow.awaitPort(2000);try(Socket sock=new Socket("127.0.0.1",port)){sock.getOutputStream().write(f,0,4);sock.getOutputStream().flush();var result=future.get(2,TimeUnit.SECONDS);check(result.bytes==4&&result.terminal.equals("READ_TIMEOUT")&&result.status.equals("MISMATCH_OR_UNCERTAIN"),"partial data without EOF is uncertain");}}finally{slow.stop();}System.out.println("PASS partial timeout");
  try{new Receiver.Session("0.0.0.0","127.0.0.1",0,Receiver.Fixture.SETTINGS,100,2000);throw new AssertionError("wildcard accepted");}catch(IllegalArgumentException good){} System.out.println("PASS reject wildcard");
  try{new Receiver.Session("127.0.0.1","8.8.8.8",0,Receiver.Fixture.SETTINGS,100,2000);throw new AssertionError("public peer accepted");}catch(IllegalArgumentException good){} System.out.println("PASS reject public peer");
 }
}
