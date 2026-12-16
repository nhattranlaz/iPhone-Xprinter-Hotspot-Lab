import java.nio.file.*;
import javax.tools.ToolProvider;
import java.net.URLClassLoader;
class RunHostTests {
 public static void main(String[] args) throws Exception {
  Path work=Files.createTempDirectory("wwt2-rx-host-");
  try {
   var c=ToolProvider.getSystemJavaCompiler(); if(c==null) throw new IllegalStateException("Java compiler module unavailable");
   int status=c.run(null,null,null,"-d",work.toString(),"app/src/main/java/com/wwt2/printreceiver/Receiver.java","tests/ReceiverContract.java");
   if(status!=0) throw new AssertionError("Host compile failed: "+status);
   try(var loader=new URLClassLoader(new java.net.URL[]{work.toUri().toURL()})) {
    try { loader.loadClass("com.wwt2.printreceiver.ReceiverContract").getMethod("main",String[].class).invoke(null,(Object)new String[0]); }
    catch(java.lang.reflect.InvocationTargetException e){throw new AssertionError("Host contract rejected",e.getCause());}
   }
  } finally {try(var stream=Files.walk(work)){for(Path p:stream.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);}}
 }
}
