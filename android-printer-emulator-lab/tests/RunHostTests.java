import java.nio.file.*;
import javax.tools.ToolProvider;
import java.net.URLClassLoader;
class RunHostTests {
 public static void main(String[] args) throws Exception {
  Path work=Files.createTempDirectory("wwt2-rx-host-");
  try {
   var c=ToolProvider.getSystemJavaCompiler(); if(c==null) throw new IllegalStateException("Java compiler module unavailable");
   var diagnostics=new javax.tools.DiagnosticCollector<javax.tools.JavaFileObject>();
   try(var fm=c.getStandardFileManager(diagnostics,null,null)){
    var src=fm.getJavaFileObjectsFromStrings(java.util.List.of("app/src/main/java/com/wwt2/printreceiver/MainActivity.java"));
    var task=(com.sun.source.util.JavacTask)c.getTask(null,fm,diagnostics,java.util.List.of("-proc:none"),null,src);
    for(var ignored:task.parse()){}
    if(diagnostics.getDiagnostics().stream().anyMatch(d->d.getKind()==javax.tools.Diagnostic.Kind.ERROR))
     throw new AssertionError("Activity syntax error: "+diagnostics.getDiagnostics());
    System.out.println("PASS Activity Java syntax only (Android SDK/type checking NOT_RUN)");
   }
   int status=c.run(null,null,null,"-d",work.toString(),"app/src/main/java/com/wwt2/printreceiver/EscPosDecoder.java","app/src/main/java/com/wwt2/printreceiver/PrinterServer.java","tests/PrinterContract.java");
   if(status!=0) throw new AssertionError("Host compile failed: "+status);
   try(var loader=new URLClassLoader(new java.net.URL[]{work.toUri().toURL()})) {
    try { loader.loadClass("com.wwt2.printreceiver.PrinterContract").getMethod("main",String[].class).invoke(null,(Object)new String[0]); }
    catch(java.lang.reflect.InvocationTargetException e){throw new AssertionError("Host contract rejected",e.getCause());}
   }
  } finally {try(var stream=Files.walk(work)){for(Path p:stream.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);}}
 }
}
