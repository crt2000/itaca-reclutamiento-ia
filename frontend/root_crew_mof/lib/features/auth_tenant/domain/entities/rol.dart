/// Los 5 roles del plan (Semana 3). [valorApi] es el texto que viaja en el JWT.
enum Rol {
  superadmin('superadmin', 'Superadmin', 'Administra la plataforma y las empresas.'),
  adminEmpresa('admin_empresa', 'Admin de Empresa', 'Gestiona usuarios y la configuración de su empresa.'),
  gerenteUnidad('gerente_unidad', 'Gerente de Unidad', 'Consulta su unidad y valida el organigrama.'),
  analistaGdh('analista_gdh', 'Analista GDH', 'Mantiene puestos, MOF y la carga de organigramas.'),
  postulante('postulante', 'Postulante', 'Ve y gestiona sus postulaciones.');

  const Rol(this.valorApi, this.etiqueta, this.descripcion);

  final String valorApi;
  final String etiqueta;
  final String descripcion;

  static Rol desdeApi(String? valor) => Rol.values.firstWhere(
        (r) => r.valorApi == valor,
        orElse: () => throw FormatException('Rol desconocido: $valor'),
      );
}

/// Secciones de la app que se muestran u ocultan según el rol.
enum Modulo {
  empresas,
  usuarios,
  puestos,
  organigrama,
  importacion,
  auditoria,
  solicitudes,
  convocatorias,
  indicadores,
  postulacion,
}

/// Matriz de permisos del frontend (qué ve cada rol en el menú).
///
/// PROPUESTA del frontend: la matriz oficial la documenta Diego y la validan
/// los supervisores de Ítaca. El backend es quien realmente protege los datos;
/// esto solo evita mostrar opciones que el usuario no puede usar.
class Permisos {
  Permisos._();

  static const Map<Rol, Set<Modulo>> matriz = {
    Rol.superadmin: {Modulo.empresas},
    Rol.adminEmpresa: {
      Modulo.usuarios,
      Modulo.puestos,
      Modulo.organigrama,
      Modulo.importacion,
      Modulo.auditoria,
      Modulo.indicadores,
    },
    Rol.gerenteUnidad: {
      Modulo.puestos,
      Modulo.organigrama,
      Modulo.auditoria,
      Modulo.solicitudes,
      Modulo.convocatorias,
    },
    Rol.analistaGdh: {
      Modulo.puestos,
      Modulo.organigrama,
      Modulo.importacion,
      Modulo.solicitudes,
      Modulo.convocatorias,
      Modulo.indicadores,
    },
    Rol.postulante: {Modulo.postulacion},
  };

  static bool puedeVer(Rol rol, Modulo modulo) => matriz[rol]!.contains(modulo);

  /// Roles que [quien] puede asignar dentro de su empresa.
  /// Nadie asigna Superadmin desde la app (es una cuenta de Ítaca).
  static List<Rol> rolesAsignables(Rol quien) => switch (quien) {
        Rol.superadmin => const [Rol.adminEmpresa],
        Rol.adminEmpresa => const [
            Rol.adminEmpresa,
            Rol.gerenteUnidad,
            Rol.analistaGdh,
            Rol.postulante,
          ],
        _ => const [],
      };
}
