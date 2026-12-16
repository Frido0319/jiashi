from pathlib import Path
from flask import send_from_directory,abort,request
import json
def install(app):
 root=Path(__file__).resolve().parent
 photos=root.parent/'private-media'
 data=json.loads((root.parent/'media.json').read_text())
 @app.get('/local-covers')
 def covers():
  if request.host.split(':')[0] not in ('127.0.0.1','localhost'):abort(403)
  return {k:v for k,v in data.items() if (photos/(('%03d.png')%int(k))).is_file()}
 @app.get('/local-cover/<int:item>')
 def photo(item):
  if request.host.split(':')[0] not in ('127.0.0.1','localhost') or str(item) not in data:abort(404)
  return send_from_directory(photos,'%03d.png'%item)
