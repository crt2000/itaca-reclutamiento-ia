"""Primera barrera JWT; la dependencia verifica sesión, cuenta, licencia y permisos."""
from fastapi import HTTPException
from starlette.responses import JSONResponse
from app.core.config import settings
from app.modules.auth_tenant.security import decode_token, unauthorized

async def jwt_middleware(request, call_next):
    path=request.url.path.rstrip('/')
    prefix=settings.api_prefix.rstrip('/')
    public={prefix+'/auth/'+x for x in ('login','refresh','logout','activar')}
    if path.startswith(prefix+'/') and path not in public and request.method!='OPTIONS':
        try:
            auth=request.headers.get('authorization','').split()
            if len(auth)!=2 or auth[0].lower()!='bearer':
                raise unauthorized()
            request.state.jwt_claims=decode_token(auth[1],'access')
        except HTTPException as exc:
            return JSONResponse(status_code=exc.status_code,headers=exc.headers,
                content={'error':{'codigo':'http_error','mensaje':str(exc.detail),'detalles':[]}})
    return await call_next(request)
