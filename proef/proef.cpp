// proef <dll> <sw|gpu> <app|std> <file...>
#define _CRT_SECURE_NO_WARNINGS
#include <windows.h>
#include <mpv/client.h>
#include <mpv/render.h>
#include <stdio.h>
#include <string.h>
#include <string>
#include <stdlib.h>
#define F(n) decltype(&n) p_##n
F(mpv_create);F(mpv_set_option);F(mpv_set_option_string);F(mpv_request_log_messages);F(mpv_initialize);F(mpv_command);F(mpv_wait_event);F(mpv_set_property);F(mpv_get_property_string);F(mpv_terminate_destroy);F(mpv_free);F(mpv_error_string);
F(mpv_render_context_create);F(mpv_render_context_update);F(mpv_render_context_render);F(mpv_render_context_free);
#undef F
static mpv_handle*m; static mpv_render_context*rc; static const int W=320,H=180; static unsigned char px[W*H*4];
static double now(){return GetTickCount64()/1000.0;}
static std::string g(const char*n){char*s=p_mpv_get_property_string(m,n);std::string r=s?s:"-";if(s)p_mpv_free(s);return r;}
static int draw(){ MSG q; while(PeekMessage(&q,0,0,0,PM_REMOVE)){TranslateMessage(&q);DispatchMessage(&q);} if(!rc||!(p_mpv_render_context_update(rc)&MPV_RENDER_UPDATE_FRAME))return 0;
 int sz[2]={W,H}; size_t st=W*4; char fm[]="rgb0"; mpv_render_param p[]={{MPV_RENDER_PARAM_SW_SIZE,sz},{MPV_RENDER_PARAM_SW_FORMAT,fm},{MPV_RENDER_PARAM_SW_STRIDE,&st},{MPV_RENDER_PARAM_SW_POINTER,px},{MPV_RENDER_PARAM_INVALID,0}}; p_mpv_render_context_render(rc,p); return 1; }
static unsigned long long h(){unsigned long long x=1469598103934665603ULL;for(size_t i=0;i<sizeof px;i++)if(i%4!=3)x=(x^px[i])*1099511628211ULL;return x;}
int main(int a,char**v){ setvbuf(stdout,0,_IONBF,0); SetErrorMode(SEM_FAILCRITICALERRORS|SEM_NOGPFAULTERRORBOX);
 HMODULE d=LoadLibraryExA(v[1],0,LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR|LOAD_LIBRARY_SEARCH_SYSTEM32);
 if(!d){printf("DLL LAADT NIET fout=%lu\n",GetLastError());return 9;}
#define F(n) p_##n=(decltype(&n))GetProcAddress(d,#n); if(!p_##n){printf("mist %s\n",#n);return 8;}
F(mpv_create);F(mpv_set_option);F(mpv_set_option_string);F(mpv_request_log_messages);F(mpv_initialize);F(mpv_command);F(mpv_wait_event);F(mpv_set_property);F(mpv_get_property_string);F(mpv_terminate_destroy);F(mpv_free);F(mpv_error_string);
F(mpv_render_context_create);F(mpv_render_context_update);F(mpv_render_context_render);F(mpv_render_context_free);
 bool gpu=!strcmp(v[2],"gpu"), app=!strcmp(v[3],"app"); int bad=0;
 for(int k=4;k<a;k++){ m=p_mpv_create(); rc=0; HWND w=0;
  const char*o[][2]={{"gpu-api","auto"},{"keep-open","yes"},{"idle","yes"},{"input-default-bindings","no"},{"input-vo-keyboard","no"},{"osc","no"},{"target-colorspace-hint","auto"},{"tone-mapping","auto"},{"hdr-compute-peak","auto"},{"audio-fallback-to-null","yes"},{"hwdec","auto"},{"config","no"},{"sid","1"},{"stream-lavf-o","reconnect=1,reconnect_on_network_error=1,reconnect_streamed=1,reconnect_delay_max=5"}};
  for(auto&x:o) if(p_mpv_set_option_string(m,x[0],x[1])<0) printf("OPTIE GEWEIGERD %s\n",x[0]);
  if(app){ int e1=p_mpv_set_option_string(m,"tls-verify","no"),e2=p_mpv_set_option_string(m,"curl-enabled","no"); if(k==4) printf("tls-verify=no:%d curl-enabled=no:%d\n",e1,e2);}
  if(gpu){ w=CreateWindowA("STATIC","",WS_OVERLAPPEDWINDOW|WS_VISIBLE,0,0,640,360,0,0,GetModuleHandle(0),0); long long id=(long long)w; p_mpv_set_option(m,"wid",MPV_FORMAT_INT64,&id); p_mpv_set_option_string(m,"vo","gpu-next"); }
  else { p_mpv_set_option_string(m,"vo","libmpv"); p_mpv_set_option_string(m,"ao","null"); p_mpv_set_option_string(m,"hwdec","no"); }
  p_mpv_request_log_messages(m,"warn"); if(p_mpv_initialize(m)<0){puts("INIT FOUT");return 2;}
  if(k==4) printf("%s | %s | tls-verify=%s\n",g("mpv-version").c_str(),g("ffmpeg-version").c_str(),g("options/tls-verify").c_str());
  if(!gpu){ char t[]=MPV_RENDER_API_TYPE_SW; mpv_render_param c[]={{MPV_RENDER_PARAM_API_TYPE,t},{MPV_RENDER_PARAM_INVALID,0}}; if(p_mpv_render_context_create(&rc,m,c)<0){puts("RENDER FOUT");return 3;} }
  const char*l[]={"loadfile",v[k],0}; p_mpv_command(m,l); int fr=0,eof=0,n=0,loaded=0,ended=0; double t0=now();
  while(now()-t0<25&&!eof&&!ended){ mpv_event*e=p_mpv_wait_event(m,0.004); if(e->event_id==MPV_EVENT_LOG_MESSAGE){auto*q=(mpv_event_log_message*)e->data; if(n++<6)printf("   [%s] %s",q->prefix,q->text);} if(e->event_id==MPV_EVENT_FILE_LOADED)loaded=1; if(e->event_id==MPV_EVENT_END_FILE){auto*q=(mpv_event_end_file*)e->data; printf("EINDE reden=%d %s ",(int)q->reason,p_mpv_error_string(q->error)); ended=1;} fr+=draw(); if(loaded&&g("eof-reached")=="yes")eof=1; }
  const char*b=strrchr(v[k],'\\'); if(!b)b=strrchr(v[k],'/'); if(!eof)bad++;
  printf("%-22s v=%-11s a=%-9s hwdec=%s vo=%s ctx=%s eof=%d pos=%s",b?b+1:v[k],g("video-codec-name").c_str(),g("audio-codec-name").c_str(),g("hwdec-current").c_str(),g("current-vo").c_str(),g("current-gpu-context").c_str(),eof,g("time-pos").c_str());
  if(eof){ int y=1; p_mpv_set_property(m,"pause",MPV_FORMAT_FLAG,&y); const char*s[]={"seek","2","absolute+exact",0}; p_mpv_command(m,s); double q=now(); while(now()-q<1.2){p_mpv_wait_event(m,0.004);draw();} const char*dd=getenv("DUMP"); if(dd){std::string fn=std::string(dd)+"\\"+(b?b+1:v[k])+".rgb"; FILE*o2=fopen(fn.c_str(),"wb"); if(o2){fwrite(px,1,sizeof px,o2);fclose(o2);}} printf(" fr=%s",g("estimated-frame-number").c_str()); printf(" | sprong=%s gamma=%s sub='%s' beeld=%016llx",g("time-pos").c_str(),g("video-params/gamma").c_str(),g("sub-text").c_str(),h()); }
  puts(""); if(rc)p_mpv_render_context_free(rc); p_mpv_terminate_destroy(m); if(w)DestroyWindow(w); memset(px,0,sizeof px); }
 printf("niet uitgespeeld: %d\n",bad); return bad?1:0; }
