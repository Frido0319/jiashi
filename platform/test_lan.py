import json
import tempfile
import threading
import unittest
from pathlib import Path
from unittest.mock import patch

import requests
from lan import address, certificate, create_app, Server, BuiltinSSLAdapter


class Lan(unittest.TestCase):
    def test_private_only(self):
        for value in ('0.0.0.0','127.0.0.1','8.8.8.8','::'):
            with self.assertRaises(ValueError):
                address(value)
        self.assertEqual(address('192.168.1.5'),'192.168.1.5')

    def test_gateway(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root/'index.html').write_text('test')
            (root/'server.json').write_text(json.dumps(dict(appCode='course')))
            app=create_app(root,'http://127.0.0.1:8088','127.0.0.1:18443',{'127.0.0.1'})
            server=Server(('127.0.0.1',18443),app,numthreads=2)
            pem,key=certificate(temp,'127.0.0.1')
            server.ssl_adapter=BuiltinSSLAdapter(pem,key)
            server.prepare()
            t=threading.Thread(target=server.serve,daemon=True)
            t.start()
            try:
                with requests.Session() as s:
                    s.trust_env=False
                    s.verify=pem
                    url='https://127.0.0.1:18443'
                    self.assertEqual(s.get(url+'/jiashi/explore',timeout=5).text,'test')
                    self.assertEqual(s.get(url+'/api/kes/other/system/jiashi/action',timeout=5).status_code,403)
                    self.assertEqual(s.post(url+'/api/login',timeout=5).status_code,403)
                    self.assertEqual(s.post(url+'/action',headers={'Origin':url},timeout=5).status_code,405)
                    self.assertEqual(s.get(url,headers={'Host':'outside'},timeout=5).status_code,403)
                c=app.test_client()
                self.assertEqual(c.get('/',base_url=url,environ_overrides={'REMOTE_ADDR':'192.168.1.30'}).status_code,403)
                with patch('requests.Session.request') as upstream:
                    upstream.return_value.status_code=200
                    upstream.return_value.content=b'{}'
                    upstream.return_value.headers={}
                    r=c.post('/api/kes/course/system/jiashi/action',base_url=url,headers={'Origin':url,'kes-token':'test'})
                    self.assertEqual(r.status_code,200)
                    self.assertEqual(upstream.call_args.args[1],'http://127.0.0.1:8088/kes/course/system/jiashi/action')
            finally:
                server.stop()
                t.join(timeout=3)


if __name__=='__main__':
    unittest.main()
