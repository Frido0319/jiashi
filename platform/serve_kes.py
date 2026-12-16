import os
from flask import Flask,request,send_from_directory,Response
from pathlib import Path
import requests
root=Path(os.environ['JIASHI_DIST']).resolve()
app=Flask(__name__,static_folder=None)
from local_media import install
install(app)
@app.route('/api/<path:key>',methods=['GET','POST','PUT','DELETE','PATCH'])
def api(key):
 if request.host not in ['127.0.0.1:7827','localhost:7827']:return 'Local only',403
 r=requests.request(request.method,os.environ.get('KES_URL','http://127.0.0.1:8088').rstrip('/')+'/'+key,params=list(request.args.items(multi=True)),headers={k:v for k,v in request.headers if k.lower() not in ['host','content-length','connection','accept-encoding']},data=request.get_data(),timeout=25,allow_redirects=False)
 body=r.content
 return Response(body,status=r.status_code,headers={k:v for k,v in r.headers.items() if k.lower() not in ['transfer-encoding','connection','content-encoding','content-length']})
@app.get('/')
@app.get('/<path:key>')
def page(key='index.html'):return send_from_directory(root,key if (root/key).is_file() else 'index.html')
app.run('127.0.0.1',7827)
