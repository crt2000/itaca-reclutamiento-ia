enum TipoNodo { area, puesto }

enum EstadoOrganigrama { borrador, validado }

enum RolUsuario {
  superadmin('Superadmin'),
  adminEmpresa('Admin de Empresa'),
  gerenteUnidad('Gerente de Unidad'),
  analistaGdh('Analista GDH'),
  postulante('Postulante');

  const RolUsuario(this.etiqueta);
  final String etiqueta;
}

class OrgNodo {
  OrgNodo({
    required this.id,
    required this.tipo,
    required this.nombre,
    required this.padreId,
  });

  final String id;
  final TipoNodo tipo;
  String nombre;
  String? padreId;

  factory OrgNodo.fromJson(Map<String, dynamic> j) => OrgNodo(
        id: j['id'] as String,
        tipo: j['tipo'] == 'area' ? TipoNodo.area : TipoNodo.puesto,
        nombre: j['nombre'] as String,
        padreId: j['padre_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tipo': tipo.name,
        'nombre': nombre,
        'padre_id': padreId,
      };
}

class Organigrama {
  Organigrama({
    required this.nodos,
    this.estado = EstadoOrganigrama.borrador,
    this.validadoPor,
    this.validadoEn,
  });

  final List<OrgNodo> nodos;
  EstadoOrganigrama estado;
  String? validadoPor;
  DateTime? validadoEn;
}
