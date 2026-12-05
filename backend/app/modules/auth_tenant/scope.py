"""Defensa adicional para sesiones ORM autenticadas; no reemplaza los filtros de repositorio ni RLS."""
from fastapi import HTTPException
from sqlalchemy import event, inspect
from sqlalchemy.orm import Session, with_loader_criteria
from sqlalchemy.sql.elements import TextClause
from app.core.db import Base
from app.modules.auth_tenant.models import Tenant

def scoped_models():
    return [mapper.class_ for mapper in Base.registry.mappers if 'tenant_id' in mapper.columns]

@event.listens_for(Session,'do_orm_execute')
def scope_queries(state):
    tid=state.session.info.get('tenant_scope')
    if tid is None:return
    if isinstance(state.statement,TextClause) or (state.is_insert and not state.is_orm_statement):
        raise HTTPException(403,'SQL sin ámbito de empresa no permitido.')
    if state.is_insert:
        raise HTTPException(403,'Utiliza modelos ORM para las inserciones de empresa.')
    if state.is_update or state.is_delete:
        # Las operaciones masivas explícitas de la app son sobre AuthSession; aplicar filtro a la entidad objetivo.
        mapper=state.bind_mapper
        if mapper is None or 'tenant_id' not in mapper.columns:
            raise HTTPException(403,'Escritura sin ámbito de empresa no permitida.')
        state.statement=state.statement.where(mapper.class_.tenant_id==tid)
        if state.is_update:
            # Evitar modificar identidad de empresa mediante DML masivo.
            values=getattr(state.statement,'_values',None) or {}
            if any(getattr(key,'key',key)=='tenant_id' for key in values):
                raise HTTPException(403,'No puedes reasignar la empresa.')
    elif state.is_select:
        options=[with_loader_criteria(model,model.tenant_id==tid,include_aliases=True) for model in scoped_models()]
        options.append(with_loader_criteria(Tenant,Tenant.id==tid,include_aliases=True))
        state.statement=state.statement.options(*options)

@event.listens_for(Session,'before_flush')
def scope_writes(session,ctx,instances):
    tid=session.info.get('tenant_scope')
    if tid is None:return
    for obj in set(session.new)|set(session.dirty)|set(session.deleted):
        if isinstance(obj,Tenant):
            if obj.id!=tid:raise HTTPException(403,'Empresa fuera del ámbito de sesión.')
        elif hasattr(obj,'tenant_id'):
            if obj.tenant_id!=tid:raise HTTPException(403,'Empresa fuera del ámbito de sesión.')
            history=inspect(obj).attrs.tenant_id.history
            if any(old!=tid for old in history.deleted):raise HTTPException(403,'No puedes reasignar la empresa.')
