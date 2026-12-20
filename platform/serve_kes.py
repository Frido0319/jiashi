"""Serve an existing KES Plus build. Only the explicit LAN launcher enables sharing."""
import json
import os
import re
from pathlib import Path
from urllib.parse import urlsplit

import requests
from flask import Flask, abort, request, Response, send_from_directory
from local_media import install


def create_app(root, upstream, host=None, clients=()):
    root = Path(root).resolve(strict=True)
    if not (root / 'index.html').is_file():
        raise ValueError('请选择正式版 dist 目录')
    app = Flask(__name__, static_folder=None)
    app.config['MAX_CONTENT_LENGTH'] = 256 * 1024
    install(app)
    allowed = set()
    if host:
        code = json.loads((root / 'server.json').read_text(encoding='utf-8-sig'))['appCode']
        if not re.fullmatch('[A-Za-z0-9_-]+', code):
            raise ValueError('appCode 不合法')
        parsed = urlsplit(upstream)
        if parsed.hostname != '127.0.0.1' or parsed.scheme != 'http' or parsed.path:
            raise ValueError('请使用本机 KES Plus 服务')
        allowed = {'code','login','login/v2','logout'}
        allowed.update(f'kes/{code}/{path}' for path in (
            f'kesplus/app/config/{code}', 'kesplus/token/refresh',
            'system/menu/owner/tree','system/operation/owner/list','system/jiashi/action'))

    @app.before_request
    def gate():
        if host:
            if request.remote_addr not in clients or request.host != host:
                abort(403)
            if request.method not in ('GET','HEAD') and request.headers.get('Origin') != 'https://' + host:
                abort(403)
        elif request.host not in ('localhost:7827','127.0.0.1:7827'):
            abort(403)

    @app.after_request
    def protect(response):
        response.headers['Cache-Control'] = 'no-store'
        response.headers['X-Content-Type-Options'] = 'nosniff'
        response.headers['X-Frame-Options'] = 'DENY'
        return response

    @app.route('/api/<path:key>',methods=['GET','POST','PUT','DELETE','PATCH'])
    def api(key):
        if host and (key not in allowed or request.method not in ('GET','POST')):
            abort(403)
        headers = {k:v for k,v in request.headers if k.lower() not in
                   ('host','content-length','connection','accept-encoding','forwarded','x-real-ip')
                   and not k.lower().startswith('x-forwarded-')}
        try:
            with requests.Session() as session:
                session.trust_env = False
                r = session.request(request.method, upstream+'/'+key,params=list(request.args.items(multi=True)),
                                    headers=headers,data=request.get_data(),timeout=25,allow_redirects=False)
        except requests.RequestException:
            return {'message':'本机 KES Plus 服务未就绪'},502
        return Response(r.content,status=r.status_code,headers={k:v for k,v in r.headers.items()
                        if k.lower() not in ('transfer-encoding','connection','content-encoding','content-length')})

    @app.get('/')
    @app.get('/<path:key>')
    def page(key='index.html'):
        if host and (key=='action' or key.endswith('.map') or '..' in key or '\\' in key):
            abort(404)
        return send_from_directory(root,key if (root/key).is_file() else 'index.html')
    return app


if __name__=='__main__':
    create_app(os.environ['JIASHI_DIST'], os.environ.get('KES_URL','http://127.0.0.1:8088').rstrip('/')).run('127.0.0.1',7827)
