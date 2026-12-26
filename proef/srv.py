# https on 8443 with a self-signed certificate; http on 8080 that drops the first connection halfway.
import http.server,ssl,threading,os,re,sys
root=sys.argv[1]; seen=[]
class H(http.server.BaseHTTPRequestHandler):
    cut=False
    def log_message(s,*a): pass
    def do_GET(s):
        b=open(os.path.join(root,os.path.basename(s.path)),'rb').read(); r=re.match(r'bytes=(\d+)-',s.headers.get('Range') or ''); o=int(r[1]) if r else 0
        s.send_response(206 if r else 200); s.send_header('Accept-Ranges','bytes'); s.send_header('Content-Length',str(len(b)-o))
        if r: s.send_header('Content-Range',f'bytes {o}-{len(b)-1}/{len(b)}')
        s.end_headers(); print(s.server.server_port,s.headers.get('User-Agent'),'vanaf',o,flush=True)
        d=b[o:]
        if s.server.server_port==8080 and o==0: d=d[:len(b)//2]
        try: s.wfile.write(d); s.wfile.flush()
        except OSError: pass
        s.close_connection=True
a=http.server.ThreadingHTTPServer(('127.0.0.1',8443),H); c=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain('c.pem','k.pem'); a.socket=c.wrap_socket(a.socket,server_side=True)
threading.Thread(target=a.serve_forever,daemon=True).start(); http.server.ThreadingHTTPServer(('127.0.0.1',8080),H).serve_forever()
