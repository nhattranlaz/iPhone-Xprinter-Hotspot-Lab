package com.wwt2.printreceiver;

import android.app.Activity;
import android.os.Bundle;
import android.content.*;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.*;
import android.view.*;
import android.widget.*;
import org.json.JSONArray;
import java.net.*;
import java.text.SimpleDateFormat;
import java.util.*;
import java.util.concurrent.atomic.AtomicBoolean;

/** Small, foreground-only printer socket measurement app. No outgoing network calls. */
public final class MainActivity extends Activity {
 private static final AtomicBoolean ACTIVE = new AtomicBoolean();
 private static final int PORT=9100, MAX_HISTORY=100, CAP=2097152;
 private static final long DEADLINE_MS=45000;
 private ConnectivityManager cm;
 private TextView routeLabel,status,latest,history;
 private Button start,stop,refresh,copy;
 private CheckBox confirm;
 private Spinner fixture;
 private Receiver.Session session;
 private ConnectivityManager.NetworkCallback callback;
 private Candidate selected;
 private boolean visible, destroyed;
 private SharedPreferences prefs;
 private static final class Candidate {
  final Network network; final String local,peer;
  Candidate(Network n,String a,String b){network=n;local=a;peer=b;}
  boolean same(Candidate c){return c!=null&&network.equals(c.network)&&local.equals(c.local)&&peer.equals(c.peer);}
 }
 @Override public void onCreate(Bundle state){super.onCreate(state);cm=(ConnectivityManager)getSystemService(CONNECTIVITY_SERVICE);prefs=getSharedPreferences("receiver_history_v1",MODE_PRIVATE);
  ScrollView scroll=new ScrollView(this);LinearLayout root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);root.setPadding(dp(20),dp(18),dp(20),dp(22));scroll.addView(root);setContentView(scroll);
  TextView heading=text("Máy in thử",28);heading.setTypeface(Typeface.DEFAULT,Typeface.BOLD);root.addView(heading);
  routeLabel=text("",16);root.addView(routeLabel);refresh=button("Kiểm tra mạng Wi-Fi");root.addView(refresh);refresh.setOnClickListener(v->refreshRoute());
  confirm=new CheckBox(this);confirm.setText("Đang nối trực tiếp Hotspot iPhone; chỉ dùng dữ liệu thử");root.addView(confirm);confirm.setOnCheckedChangeListener((v,c)->updateButtons());
  fixture=new Spinner(this);ArrayAdapter<Receiver.Fixture> adapter=new ArrayAdapter<>(this,android.R.layout.simple_spinner_item,Receiver.Fixture.values());adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);fixture.setAdapter(adapter);root.addView(fixture);
  LinearLayout actions=new LinearLayout(this);actions.setOrientation(LinearLayout.HORIZONTAL);start=button("Bắt đầu nhận");stop=button("Dừng");actions.addView(start,new LinearLayout.LayoutParams(0,-2,2));actions.addView(stop,new LinearLayout.LayoutParams(0,-2,1));root.addView(actions);start.setOnClickListener(v->begin());stop.setOnClickListener(v->stopSession("Đang dừng đầu nhận...","OPERATOR"));
  status=text("Chưa chạy",17);status.setTypeface(Typeface.DEFAULT,Typeface.BOLD);root.addView(status);latest=text("Chưa có kết quả.",15);latest.setTypeface(Typeface.MONOSPACE);latest.setTextIsSelectable(true);root.addView(latest);
  TextView logHeading=text("Nhật ký nhận dữ liệu",21);logHeading.setTypeface(Typeface.DEFAULT,Typeface.BOLD);root.addView(logHeading);copy=button("Sao chép nhật ký");root.addView(copy);history=text("",13);history.setTypeface(Typeface.MONOSPACE);history.setTextIsSelectable(true);root.addView(history);copy.setOnClickListener(v->{ClipboardManager cb=(ClipboardManager)getSystemService(CLIPBOARD_SERVICE);cb.setPrimaryClip(ClipData.newPlainText("WWT2 nhận TCP",history.getText()));status.setText("Đã sao chép nhật ký đo, không có nội dung Bill.");});
  refreshHistory();refreshRoute();
 }
 private int dp(int v){return Math.round(v*getResources().getDisplayMetrics().density);}
 private TextView text(String s,int size){TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(Color.rgb(20,30,40));t.setPadding(0,dp(8),0,dp(8));return t;}
 private Button button(String s){Button b=new Button(this);b.setText(s);b.setAllCaps(false);return b;}
 private static boolean sameSubnet(Inet4Address a,Inet4Address b,int prefix){if(prefix<1||prefix>30)return false;byte[] aa=a.getAddress(),bb=b.getAddress();long x=0,y=0;for(int i=0;i<4;i++){x=(x<<8)|(aa[i]&255);y=(y<<8)|(bb[i]&255);}long mask=(0xffffffffL<<(32-prefix))&0xffffffffL;long network=x&mask,broadcast=network|(0xffffffffL^mask);return x!=y&&x!=network&&x!=broadcast&&y!=network&&y!=broadcast&&(y&mask)==network;}
 private Candidate fromLink(Network n,LinkProperties lp){if(lp==null)return null;ArrayList<LinkAddress> addresses=new ArrayList<>();Set<String> gateways=new HashSet<>();for(LinkAddress a:lp.getLinkAddresses())if(a.getAddress() instanceof Inet4Address)addresses.add(a);for(RouteInfo r:lp.getRoutes())if(r.isDefaultRoute()&&r.getGateway() instanceof Inet4Address)gateways.add(r.getGateway().getHostAddress());if(addresses.size()!=1||gateways.size()!=1)return null;LinkAddress a=addresses.get(0);String local=a.getAddress().getHostAddress(),peer=gateways.iterator().next();try{InetAddress l=Receiver.privateLiteral(local),p=Receiver.privateLiteral(peer);if(l.isLoopbackAddress()||p.isLoopbackAddress()||!sameSubnet((Inet4Address)l,(Inet4Address)p,a.getPrefixLength()))return null;}catch(IllegalArgumentException e){return null;}return new Candidate(n,local,peer);}
 private Candidate getCandidate(){try{ArrayList<Candidate> out=new ArrayList<>();for(Network n:cm.getAllNetworks()){NetworkCapabilities c=cm.getNetworkCapabilities(n);if(c==null||!c.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)||c.hasTransport(NetworkCapabilities.TRANSPORT_VPN))continue;Candidate candidate=fromLink(n,cm.getLinkProperties(n));if(candidate!=null)out.add(candidate);else return null;}return out.size()==1?out.get(0):null;}catch(RuntimeException e){return null;}}
 private void refreshRoute(){if(session!=null)return;Candidate c=getCandidate();selected=c;confirm.setChecked(false);routeLabel.setText(c==null?"Chưa xác định một mạng Wi-Fi nội bộ và gateway phù hợp. Kết nối Android vào Hotspot iPhone trước.":"IP Android: "+c.local+":"+PORT+"\nGateway (iPhone cần xác nhận): "+c.peer);updateButtons();}
 private void updateButtons(){boolean running=session!=null;start.setEnabled(visible&&!running&&!ACTIVE.get()&&selected!=null&&confirm.isChecked());stop.setEnabled(running);refresh.setEnabled(!running);confirm.setEnabled(!running);fixture.setEnabled(!running);copy.setEnabled(!running);}
 private void begin(){Candidate saved=selected,current=getCandidate();if(!visible||session!=null||!confirm.isChecked()||saved==null||!saved.same(current)){status.setText("Mạng thay đổi hoặc chưa xác nhận. Không nhận.");refreshRoute();return;}if(!ACTIVE.compareAndSet(false,true)){status.setText("Phiên cũ chưa kết thúc. Không mở lại.");return;}
  Receiver.Fixture mode=(Receiver.Fixture)fixture.getSelectedItem();Receiver.Session newSession;try{newSession=new Receiver.Session(saved.local,saved.peer,PORT,mode,CAP,DEADLINE_MS);}catch(RuntimeException failure){ACTIVE.set(false);status.setText("Không mở được đầu nhận.");updateButtons();return;}
  session=newSession;status.setText("Đang mở TCP 9100...");latest.setText("Chờ dữ liệu thử từ iPhone. Mỗi lần bấm chỉ nhận một lệnh.");getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);updateButtons();
  callback=new ConnectivityManager.NetworkCallback(){@Override public void onLost(Network n){if(saved.network.equals(n))runOnUiThread(()->stopIfOwned(newSession,"Mất Wi-Fi; đang dừng.","WIFI_LOST"));}@Override public void onLinkPropertiesChanged(Network n,LinkProperties lp){if(saved.network.equals(n)&&!saved.same(fromLink(n,lp)))runOnUiThread(()->stopIfOwned(newSession,"IP hoặc gateway đổi; đang dừng.","ROUTE_CHANGED"));}};
  try{cm.registerNetworkCallback(new NetworkRequest.Builder().addTransportType(NetworkCapabilities.TRANSPORT_WIFI).build(),callback);}catch(RuntimeException failure){callback=null;newSession.stop("NETWORK_WATCH_UNAVAILABLE");}
  new Thread(()->{Receiver.Result result=newSession.receive(p->runOnUiThread(()->{if(session==newSession&&!destroyed)status.setText("Đang chờ trên "+saved.local+":"+p+" · tối đa 45 giây");}));String stamp=new SimpleDateFormat("yyyy-MM-dd HH:mm:ss Z",Locale.ROOT).format(new Date(result.startedAt));String record=stamp+"\nroute=WIFI; port=9100\n"+result.report();boolean recorded=append(record);ACTIVE.set(false);runOnUiThread(()->{if(session!=newSession||destroyed)return;session=null;unregister();getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);status.setText(recorded?result.status:"Lỗi lưu nhật ký — xem kết quả hiện tại");latest.setText(record);refreshHistory();refreshRoute();});},"wwt2-one-shot-receiver").start();
 }
 private void stopIfOwned(Receiver.Session expected,String message,String reason){if(session==expected)stopSession(message,reason);}
 private void stopSession(String message,String reason){if(session!=null){status.setText(message);session.stop(reason);}}
 private void unregister(){if(callback!=null){try{cm.unregisterNetworkCallback(callback);}catch(RuntimeException ignored){}callback=null;}}
 private JSONArray readHistory(){try{return new JSONArray(prefs.getString("history","[]"));}catch(Exception e){return new JSONArray();}}
 private boolean append(String record){synchronized(ACTIVE){JSONArray old=readHistory(),next=new JSONArray();next.put(record);for(int i=0;i<old.length()&&next.length()<MAX_HISTORY;i++)next.put(old.optString(i));return prefs.edit().putString("history",next.toString()).commit();}}
 private void refreshHistory(){JSONArray a=readHistory();StringBuilder s=new StringBuilder();for(int i=0;i<a.length();i++){if(i>0)s.append("\n────────────────\n");s.append(a.optString(i));}history.setText(s.length()==0?"Chưa có phiên nhận.":s.toString());}
 @Override protected void onStart(){super.onStart();visible=true;refreshHistory();refreshRoute();updateButtons();}
 @Override protected void onStop(){visible=false;stopSession("App xuống nền; đang dừng.","APP_BACKGROUND");updateButtons();super.onStop();}
 @Override protected void onDestroy(){destroyed=true;if(session!=null)session.stop("ACTIVITY_DESTROYED");unregister();getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);super.onDestroy();}
}
