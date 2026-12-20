"""Explicit, short-lived HTTPS LAN gateway for an isolated classroom network."""
import argparse
import datetime as dt
import ipaddress
import os
import tempfile
from pathlib import Path

from cheroot.wsgi import Server
from cheroot.ssl.builtin import BuiltinSSLAdapter
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from serve_kes import create_app


def address(value):
    ip = ipaddress.IPv4Address(value)
    if not any(ip in ipaddress.ip_network(block) for block in
               ('10.0.0.0/8','172.16.0.0/12','192.168.0.0/16')):
        raise ValueError('必须使用局域网私有 IPv4 地址')
    return str(ip)


def certificate(folder, ip):
    key = ec.generate_private_key(ec.SECP256R1())
    name = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, ip)])
    now = dt.datetime.now(dt.timezone.utc)
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name)
            .public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(now-dt.timedelta(minutes=5)).not_valid_after(now+dt.timedelta(hours=12))
            .add_extension(x509.SubjectAlternativeName([x509.IPAddress(ipaddress.ip_address(ip))]),False)
            .sign(key,hashes.SHA256()))
    pem, private = Path(folder)/'server.pem', Path(folder)/'server.key'
    pem.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    with os.fdopen(os.open(private,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),'wb') as f:
        f.write(key.private_bytes(serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption()))
    print('SHA-256',cert.fingerprint(hashes.SHA256()).hex(':').upper(),flush=True)
    return str(pem),str(private)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--bind',required=True,type=address)
    parser.add_argument('--client',action='append',required=True,type=address)
    parser.add_argument('--dist',required=True)
    args=parser.parse_args()
    host=args.bind+':8443'
    app=create_app(args.dist,os.environ.get('KES_URL','http://127.0.0.1:8088').rstrip('/'),
                   host,{args.bind,*args.client})
    with tempfile.TemporaryDirectory() as folder:
        server=Server((args.bind,8443),app,numthreads=6)
        server.ssl_adapter=BuiltinSSLAdapter(*certificate(folder,args.bind))
        print('https://'+host+'/jiashi/explore',flush=True)
        try:
            server.start()
        except KeyboardInterrupt:
            pass
        finally:
            server.stop()


if __name__=='__main__':
    main()
