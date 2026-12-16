package com.wwt2.printreceiver;

import java.io.*;
import java.net.*;
import java.security.*;
import java.util.Arrays;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.function.*;

/** A foreground-owned raw TCP listener; each accepted peer stream is independently measured. */
public final class PrinterServer {
 public static final int MAX_BYTES=2097152;
 private final InetAddress bind,peer;
 private final int port,cap,idleMs;
 private final Object mutex=new Object();
 private final AtomicBoolean started=new AtomicBoolean();
 private volatile String stopReason;
 private ServerSocket listener;
 private Socket client;
 public PrinterServer(String bind,String peer,int port,int cap,int idleMs){
  this.bind=privateLiteral(bind);this.peer=privateLiteral(peer);
  if(this.bind.isLoopbackAddress()!=this.peer.isLoopbackAddress()||port<0||port>65535||cap<1||cap>MAX_BYTES||idleMs<1||idleMs>120000)throw new IllegalArgumentException("Invalid receiver scope");
  this.port=port;this.cap=cap;this.idleMs=idleMs;
 }
 // Strict private IPv4 literals; no wildcard, DNS, or public listener.
 public static InetAddress privateLiteral(String value){
  if(value==null||!value.matches("[0-9]{1,3}(\\.[0-9]{1,3}){3}"))throw new IllegalArgumentException("IPv4 không hợp lệ");
  String[] a=value.split("\\.");byte[] b=new byte[4];int[] n=new int[4];
  for(int i=0;i<4;i++){n[i]=Integer.parseInt(a[i]);if(n[i]>255||!a[i].equals(Integer.toString(n[i])))throw new IllegalArgumentException("IPv4 không hợp lệ");b[i]=(byte)n[i];}
  if(!(n[0]==127||n[0]==10||(n[0]==172&&n[1]>=16&&n[1]<=31)||(n[0]==192&&n[1]==168)))throw new IllegalArgumentException("Chỉ IP nội bộ");
  try{return InetAddress.getByAddress(b);}catch(UnknownHostException impossible){throw new IllegalArgumentException(impossible);}
 }
 public static final class Result {
  public final int id;
  public final long startedAt=System.currentTimeMillis();
  public final EscPosDecoder decoder=new EscPosDecoder();
  public int bytes,reads,decoderInputBytes;
  public long firstMs=-1,lastMs=-1,maxGapMs,elapsedMs,acceptMs;
  public String terminal="UNKNOWN",hash="",fixture="UNVERIFIED",stopReason="NONE";
  Result(int id,long acceptMs){this.id=id;this.acceptMs=acceptMs;}
  public String report(){
   return "session="+id+"; terminal="+terminal+"; fixture="+fixture+"\nbytes="+bytes+"; sha256="+(hash.isEmpty()?"none":hash)+"; read_calls="+reads+"; decoder_input_bytes="+decoderInputBytes+"; stream_verified="+!fixture.equals("UNVERIFIED")+
    "\naccept_since_listen_ms="+acceptMs+"; first_byte_ms="+firstMs+"; last_byte_ms="+lastMs+"; max_read_gap_ms="+maxGapMs+"; elapsed_ms="+elapsedMs+
    "\n"+decoder.report()+"\nstop_reason="+stopReason+"; paper_confirmation=false";
  }
 }
 private static void close(Closeable c){if(c!=null)try{c.close();}catch(IOException ignored){}}
 public void stop(String reason){synchronized(mutex){if(stopReason==null)stopReason=reason==null?"STOPPED":reason;close(client);close(listener);}}
 private static long ms(long start){return (System.nanoTime()-start)/1000000;}
 private static String hex(byte[] bytes){StringBuilder h=new StringBuilder();for(byte b:bytes)h.append(String.format(Locale.ROOT,"%02x",b&255));return h.toString();}
 private Result receive(Socket sock,int id,long listenerStart){
  Result r=new Result(id,ms(listenerStart));long start=System.nanoTime();
  if(!peer.equals(sock.getInetAddress())){r.terminal="UNEXPECTED_PEER";return r;}
  MessageDigest digest;try{digest=MessageDigest.getInstance("SHA-256");}catch(NoSuchAlgorithmException e){throw new IllegalStateException(e);}
  byte[] buf=new byte[8192];
  try{
   sock.setSoTimeout(idleMs);InputStream in=sock.getInputStream();OutputStream out=sock.getOutputStream();
   while(stopReason==null){
    int n=in.read(buf,0,Math.min(buf.length,cap+1-r.bytes));
    if(n<0){r.terminal="EOF";break;}if(n==0)continue;
    long now=ms(start);if(r.firstMs<0)r.firstMs=now;else r.maxGapMs=Math.max(r.maxGapMs,now-r.lastMs);r.lastMs=now;
    r.reads++;r.bytes+=n;digest.update(buf,0,n);
    if(r.bytes>cap){r.terminal="OVERRUN";break;}
    for(int i=0;i<n;i++){r.decoderInputBytes++;r.decoder.accept(buf[i]&255,b->{out.write(b);out.flush();});}
    Arrays.fill(buf,0,n,(byte)0);
   }
  }catch(SocketTimeoutException e){r.terminal="READ_TIMEOUT";}
  catch(SocketException e){r.terminal="SOCKET_ERROR_OR_RESET";}
  catch(IOException e){r.terminal="IO_ERROR";}
  finally{
   Arrays.fill(buf,(byte)0);
   if(stopReason!=null){r.terminal="STOPPED";r.stopReason=stopReason;}
   r.elapsedMs=ms(start);
   if(r.bytes>0){r.hash=hex(digest.digest());
    if(r.terminal.equals("EOF")&&r.decoder.complete()){
     if(r.bytes==45&&r.hash.equals("3b1e862f191f88db2b4547ab3d090717746d24efc6171e04185d051c92ee9fdf"))r.fixture="SETTINGS_EXACT";
     if(r.bytes==80386&&r.hash.equals("9219e4704c9f6a7dfd6f12b273cf464ca2329a9bccb5bc2a6bfdd174aa8b6303"))r.fixture="SHORT_SYNTHETIC_EXACT";
     if(r.bytes==108322&&r.hash.equals("8a498e4cfd16dd29fccb7716711e98e70336b322388003cd04401fe5f0405ea8"))r.fixture="LONG_SYNTHETIC_EXACT";
    }
   }
  }
  return r;
 }
 /** Blocks until explicit stop, bind/network/listener failure. No outgoing connections or retry. */
 public String listen(IntConsumer onBound,Consumer<Result> onSession){
  if(!started.compareAndSet(false,true))return "ALREADY_STARTED";
  boolean bound=false;int id=0;long start=System.nanoTime();
  try(ServerSocket server=new ServerSocket()){
   synchronized(mutex){if(stopReason!=null)return stopReason;listener=server;server.bind(new InetSocketAddress(bind,port),8);bound=true;}
   onBound.accept(server.getLocalPort());
   while(stopReason==null){
    Socket accepted=server.accept();
    try(Socket sock=accepted){
     synchronized(mutex){if(stopReason!=null)break;client=sock;}
     Result result=receive(sock,++id,start);
     // Close the client before doing any history persistence, so the next accept is isolated.
     close(sock);
     onSession.accept(result);
    }finally{synchronized(mutex){client=null;}}
   }
  }catch(IOException|SecurityException e){return stopReason!=null?stopReason:bound?"LISTENER_ERROR":"BIND_FAILED";}
  finally{synchronized(mutex){listener=null;client=null;}}
  return stopReason==null?"LISTENER_ENDED":stopReason;
 }
}
