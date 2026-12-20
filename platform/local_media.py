from pathlib import Path
from flask import send_from_directory,abort
import json
def install(app):
 root=Path(__file__).resolve().parent
 photos=root.parent/'private-media'
 data=json.loads((root.parent/'media.json').read_text(encoding='utf-8'))
 @app.get('/local-covers')
 def covers():
  return {k:v for k,v in data.items() if (photos/(('%03d.png')%int(k))).is_file()}
 @app.get('/local-cover/<int:item>')
 def photo(item):
  if str(item) not in data:abort(404)
  return send_from_directory(photos,'%03d.png'%item)
