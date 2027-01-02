"""Namespace por tenant; no es una frontera criptográfica ni reemplaza autorización."""
import json
from uuid import UUID
from app.core.config import settings

def tenant_key(tenant_id:UUID,namespace:str,key:str)->str:
    tid=UUID(str(tenant_id))
    if not namespace or ':' in namespace or not key:raise ValueError('Namespace o clave inválida')
    return f'tenant:{tid}:{namespace}:{key}'

class TenantRedis:
    def __init__(self,tenant_id,client=None):
        self.tenant_id=UUID(str(tenant_id))
        if client is None:
            from redis import Redis
            client=Redis.from_url(settings.redis_url,decode_responses=True,socket_connect_timeout=3,socket_timeout=3)
        self.client=client
    def set_json(self,namespace,key,value,ttl=300):
        return self.client.set(tenant_key(self.tenant_id,namespace,key),json.dumps(value),ex=ttl)
    def get_json(self,namespace,key):
        value=self.client.get(tenant_key(self.tenant_id,namespace,key))
        return json.loads(value) if value is not None else None
    def delete(self,namespace,key):
        return self.client.delete(tenant_key(self.tenant_id,namespace,key))
