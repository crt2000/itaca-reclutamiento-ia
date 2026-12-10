import '../../auth_tenant/domain/entities/rol.dart';

/// Quién puede crear, editar y eliminar puestos (permiso `org.write` de la
/// matriz RBAC del backend de Diego). El Gerente de Unidad solo consulta.
///
/// La pantalla solo oculta los botones: quien realmente protege los datos es
/// el backend, que responde 403 si alguien lo intenta igual.
bool puedeEditarPuestos(Rol rol) =>
    rol == Rol.adminEmpresa || rol == Rol.analistaGdh;
