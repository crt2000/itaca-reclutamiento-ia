"""Herencia profunda por empresa. PostgreSQL es la fuente de verdad."""
from copy import deepcopy
from app.core.errors import NotFound
from app.modules.auth_tenant.models import BaseConfig,TenantConfig,PositionConfig

def merge(base,override):
    out=deepcopy(base)
    for k,v in override.items():
        out[k]=merge(out[k],v) if isinstance(out.get(k),dict) and isinstance(v,dict) else deepcopy(v)
    return out

def effective(db,tenant_id,key,puesto_id=None):
    base=db.get(BaseConfig,key)
    if not base:raise NotFound('Configuración no encontrada.')
    override=db.get(TenantConfig,(tenant_id,key))
    value=merge(base.valor,override.valor if override else {})
    if puesto_id is not None:
        position=db.get(PositionConfig,(tenant_id,puesto_id,key))
        if position:value=merge(value,position.valor)
    return {'clave':key,'version':base.version,'valor':value}
