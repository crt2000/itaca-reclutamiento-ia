"""Exporta el contrato real de la app en ejecución, no un JSON simulado."""
import json
from pathlib import Path
import httpx

response=httpx.get('http://127.0.0.1:8000/openapi.json',timeout=15)
response.raise_for_status();spec=response.json()
required={'/api/v1/auth/login','/api/v1/auth/refresh','/api/v1/auth/logout','/api/v1/org/auditoria','/api/v1/org/organigrama/validar','/api/v1/configuracion/efectiva/{clave}'}
if not required<=spec['paths'].keys() or 'BearerJWT' not in spec.get('components',{}).get('securitySchemes',{}):raise SystemExit('El servidor no expone la API nueva completa.')
out=Path('../entregas');out.mkdir(exist_ok=True)
for filename in ('S3_Diego_API.json','S5_Diego_API.json'):
    (out/filename).write_text(json.dumps(spec,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
print('OpenAPI real exportado a entregas/S3_Diego_API.json y S5_Diego_API.json.')
