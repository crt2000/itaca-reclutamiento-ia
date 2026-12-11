from sqlalchemy import select
from app.modules.auth_tenant.models import Permission, Role, RolePermission

# Catálogo global fijo; cambios requieren revisión de GDH.
MATRIX = {
    'superadmin': {'tenants.manage','config.global'},
    'admin_empresa': {'users.manage','org.read','org.write','org.import','audit.read','config.read','config.write'},
    'gerente_unidad': {'org.read','org.validate','audit.read','config.read','recruitment.read','recruitment.request'},
    'analista_gdh': {'org.read','org.write','org.import','config.read','recruitment.read','recruitment.review'},
    'postulante': {'consent.own'},
}

def seed_catalog(db):
    for role in MATRIX:
        if db.get(Role, role) is None:
            db.add(Role(codigo=role))
    for permission in sorted(set().union(*MATRIX.values())):
        if db.get(Permission, permission) is None:
            db.add(Permission(codigo=permission))
    db.flush()
    for role, permissions in MATRIX.items():
        for permission in sorted(permissions):
            if db.get(RolePermission, (role,permission)) is None:
                db.add(RolePermission(rol=role,permiso=permission))
    db.flush()

def has_permission(db, role, permission):
    return db.get(RolePermission, (role,permission)) is not None
