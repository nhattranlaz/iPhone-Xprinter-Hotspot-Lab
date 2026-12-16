package com.wwt2.printreceiver;

import java.io.*;
import java.net.*;
import java.security.*;
import java.util.Locale;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.function.IntConsumer;

/** One explicitly armed, bounded TCP receiver. Measures bytes; never stores payload or responds. */
public final class Receiver {
 public enum Fixture {
  SETTINGS("In thử 45 byte",45,"3b1e862f191f88db2b4547ab3d090717746d24efc6171e04185d051c92ee9fdf"),
  SHORT("Bill mẫu ngắn",80386,"9219e4704c9f6a7dfd6f12b273cf464ca2329a9bccb5bc2a6bfdd174aa8b6303"),
  LONG("Bill mẫu dài",108322,"8a498e4cfd16dd29fccb7716711e98e70336b322388003cd04401fe5f0405ea8"),
  MEASURE("Mẫu khác (chỉ đo)",-1,"");
  public final String label,hash; public final int bytes;
  Fixture(String label,int bytes,String hash){this.label=label;this.bytes=bytes;this.hash=hash;}
  @Override public String toString(){return label;}
 }
 public static final class Result {
  public final Fixture fixture; public final long startedAt;
  public int bytes,reads,emptyProbes,connections; public long firstMs=-1,lastMs=-1,acceptMs=-1,maxGapMs,elapsedMs;
  public String hash="",status="NO_PAYLOAD",terminal="UNKNOWN",stopReason="NONE";
  Result(Fixture fixture,long startedAt){this.fixture=fixture;this.startedAt=startedAt;}
  public String report(){return "fixture="+fixture.name()+"\nresult="+status+"\nterminal="+terminal+"\nbytes="+bytes+" / "+(fixture.bytes<0?"unknown":fixture.bytes)+"\nsha256="+(hash.isEmpty()?"none":hash)+"\nexpected_sha256="+(fixture.hash.isEmpty()?"none":fixture.hash)+"\nconnections="+connections+"; empty_probes="+emptyProbes+"; read_calls="+reads+"\naccept_ms="+acceptMs+"; first_byte_ms="+firstMs+"; last_byte_ms="+lastMs+"; max_read_gap_ms="+maxGapMs+"; total_ms="+elapsedMs+"\nstop_reason="+stopReason+"\npaper_confirmation=false";}
 }
 // Strict IPv4 literals only; avoids DNS and never accepts wildcard or public endpoint.
 public static InetAddress privateLiteral(String value) {
  if(value==null||!value.matches("[0-9]{1,3}(\\.[0-9]{1,3}){3}"))throw new IllegalArgumentException("IPv4 không hợp lệ");
  String[] a=value.split("\\.");byte[] b=new byte[4];int[] n=new int[4];
  for(int i=0;i<4;i++){n[i]=Integer.parseInt(a[i]);if(n[i]>255||!a[i].equals(Integer.toString(n[i])))throw new IllegalArgumentException("IPv4 không hợp lệ");b[i]=(byte)n[i];}
  if(!(n[0]==127||n[0]==10||(n[0]==172&&n[1]>=16&&n[1]<=31)||(n[0]==192&&n[1]==168)))throw new IllegalArgumentException("Chỉ IP nội bộ");
  try{return InetAddress.getByAddress(b);}catch(UnknownHostException impossible){throw new IllegalArgumentException(impossible);}
 }
 public static final class Session {
  private final InetAddress bind,peer; private final int port,cap; private final long timeoutMs; private final Fixture fixture;
  private final AtomicBoolean started=new AtomicBoolean(),stopped=new AtomicBoolean();private final java.util.concurrent.atomic.AtomicReference<String> stopReason=new java.util.concurrent.atomic.AtomicReference<>("NONE");private final CountDownLatch ready=new CountDownLatch(1);
  private final Object lock=new Object(); private volatile int boundPort; private ServerSocket listener; private Socket client;
  public Session(String bind,String peer,int port,Fixture fixture,int cap,long timeoutMs){
   this.bind=privateLiteral(bind);this.peer=privateLiteral(peer);
   if(this.bind.isLoopbackAddress()!=this.peer.isLoopbackAddress()||port<0||port>65535||fixture==null||cap<1||cap>2097152||timeoutMs<1||timeoutMs>120000)throw new IllegalArgumentException("Invalid receiver scope");
   this.port=port;this.fixture=fixture;this.cap=cap;this.timeoutMs=timeoutMs;
  }
  public int awaitPort(long ms)throws InterruptedException{ready.await(ms,TimeUnit.MILLISECONDS);return boundPort;}
  private static void close(Closeable c){if(c!=null)try{c.close();}catch(IOException ignored){}}
  public void stop(){stop("OPERATOR");}
  public void stop(String reason){stopReason.compareAndSet("NONE",reason);stopped.set(true);synchronized(lock){close(client);close(listener);}ready.countDown();}
  private int remaining(long deadline)throws SocketTimeoutException{long ns=deadline-System.nanoTime();if(ns<=0)throw new SocketTimeoutException();return (int)Math.max(1,Math.min(Integer.MAX_VALUE,(ns+999999)/1000000));}
  private long ms(long start){return (System.nanoTime()-start)/1000000;}
  public Result receive(){return receive(p->{});}
  public Result receive(IntConsumer onBound){
   Result r=new Result(fixture,System.currentTimeMillis());long start=System.nanoTime(),deadline=start+timeoutMs*1000000;
   if(!started.compareAndSet(false,true)){r.terminal="ALREADY_USED";return r;}
   MessageDigest digest;try{digest=MessageDigest.getInstance("SHA-256");}catch(NoSuchAlgorithmException e){throw new IllegalStateException(e);}
   try(ServerSocket server=new ServerSocket()){
    synchronized(lock){listener=server;if(stopped.get())throw new SocketException("stopped");}
    server.bind(new InetSocketAddress(bind,port),1);boundPort=server.getLocalPort();ready.countDown();onBound.accept(boundPort);
    while(!stopped.get()){
     server.setSoTimeout(remaining(deadline));Socket accepted;
     try{accepted=server.accept();}catch(SocketTimeoutException e){r.terminal="ACCEPT_TIMEOUT";break;}
     try(Socket sock=accepted){
      synchronized(lock){client=sock;if(stopped.get())throw new SocketException("stopped");}
      r.connections++;r.acceptMs=ms(start);
      if(!peer.equals(sock.getInetAddress())){r.terminal="UNEXPECTED_PEER";break;}
      byte[] buf=new byte[8192];
      try{InputStream in=sock.getInputStream();while(!stopped.get()){
       sock.setSoTimeout(remaining(deadline));int n=in.read(buf,0,Math.min(buf.length,cap+1-r.bytes));
       if(n<0){r.terminal="EOF";break;}
       if(n==0)continue;
       long now=ms(start);if(r.firstMs<0)r.firstMs=now;else r.maxGapMs=Math.max(r.maxGapMs,now-r.lastMs);r.lastMs=now;
       r.reads++;r.bytes+=n;digest.update(buf,0,n);java.util.Arrays.fill(buf,0,n,(byte)0);
       if(r.bytes>cap){r.terminal="OVERRUN";break;}
      }}catch(SocketTimeoutException e){r.terminal="READ_TIMEOUT";}catch(SocketException e){r.terminal=stopped.get()?"STOPPED":"SOCKET_ERROR_OR_RESET";}finally{java.util.Arrays.fill(buf,(byte)0);}
      if(stopped.get()){r.terminal="STOPPED";break;}
      if(r.bytes==0&&r.terminal.equals("EOF")&&r.emptyProbes==0){r.emptyProbes++;r.terminal="UNKNOWN";continue;}
      if(r.bytes==0&&r.terminal.equals("EOF"))r.terminal="SECOND_EMPTY_PROBE_STOP";
      break;
     }finally{synchronized(lock){client=null;}}
    }
   }catch(SocketTimeoutException e){r.terminal="ACCEPT_TIMEOUT";}catch(IOException|SecurityException e){r.terminal=stopped.get()?"STOPPED":boundPort==0?"BIND_FAILED":"SOCKET_ERROR";}
   finally{synchronized(lock){listener=null;client=null;}ready.countDown();}
   if(stopped.get()&&r.terminal.equals("UNKNOWN"))r.terminal="STOPPED";
   r.elapsedMs=ms(start);r.stopReason=stopReason.get();
   if(r.bytes>0){StringBuilder h=new StringBuilder();for(byte b:digest.digest())h.append(String.format(Locale.ROOT,"%02x",b&255));r.hash=h.toString();
    if(r.terminal.equals("EOF")&&fixture.bytes==r.bytes&&fixture.hash.equals(r.hash))r.status="EXACT_STREAM_EOF";
    else if(r.terminal.equals("EOF")&&fixture==Fixture.MEASURE)r.status="MEASURED_EOF_NOT_VERIFIED";
    else r.status="MISMATCH_OR_UNCERTAIN";
   }
   return r;
  }
 }
}
