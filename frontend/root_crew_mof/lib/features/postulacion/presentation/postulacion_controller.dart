import 'package:flutter/foundation.dart';

import '../domain/oferta_publica.dart';
import '../domain/postulacion.dart';
import '../domain/postulacion_repository.dart';
import '../domain/validaciones_postulacion.dart';

/// Pasos del formulario. "Preguntas" se salta si el puesto no tiene preguntas.
enum PasoPostulacion {
  datos('Tus datos'),
  cv('Tu CV'),
  preguntas('Preguntas'),
  confirmar('Confirmar');

  const PasoPostulacion(this.titulo);

  final String titulo;
}

/// Estado del formulario por pasos (la pantalla solo dibuja lo que hay aquí).
///
/// Cada paso se valida al pulsar "Siguiente": así el postulante corrige poco a
/// poco en el celular, en vez de encontrar todos los errores al final.
class PostulacionController extends ChangeNotifier {
  PostulacionController({
    required this.oferta,
    required PostulacionRepository repositorio,
    this.fuente,
  }) : _repositorio = repositorio;

  final OfertaPublica oferta;
  final PostulacionRepository _repositorio;
  final String? fuente;

  late final List<PasoPostulacion> pasos = [
    PasoPostulacion.datos,
    PasoPostulacion.cv,
    if (oferta.preguntas.isNotEmpty) PasoPostulacion.preguntas,
    PasoPostulacion.confirmar,
  ];

  int _indice = 0;
  DatosPostulante datos = const DatosPostulante();
  ArchivoCv? cv;
  final Map<String, String> respuestas = {};
  bool consentimiento = false;

  Map<String, String> errores = const {};
  bool enviando = false;
  String? errorEnvio;
  ConfirmacionPostulacion? confirmacion;
  bool _cerrado = false;

  int get indice => _indice;
  PasoPostulacion get paso => pasos[_indice];
  bool get esPrimero => _indice == 0;
  bool get esUltimo => _indice == pasos.length - 1;

  /// 0 a 1, para la barra de progreso.
  double get progreso => (_indice + 1) / pasos.length;

  // ------------------------------------------------------------ Cambios

  void cambiarDatos(DatosPostulante nuevos) {
    datos = nuevos;
    if (errores.isNotEmpty) errores = validarDatos(datos);
    _avisar();
  }

  void elegirCv(ArchivoCv? archivo) {
    cv = archivo;
    final error = validarCv(cv);
    errores = error == null ? const {} : {CampoPostulante.cv: error};
    _avisar();
  }

  void quitarCv() {
    cv = null;
    errores = const {};
    _avisar();
  }

  void responder(String preguntaId, String valor) {
    respuestas[preguntaId] = valor;
    if (errores.isNotEmpty) errores = validarRespuestas(oferta.preguntas, respuestas);
    _avisar();
  }

  void aceptarConsentimiento(bool valor) {
    consentimiento = valor;
    errores = const {};
    _avisar();
  }

  // --------------------------------------------------------- Navegación

  Map<String, String> _validarPaso(PasoPostulacion p) => switch (p) {
        PasoPostulacion.datos => validarDatos(datos),
        PasoPostulacion.cv => {
            if (validarCv(cv) case final error?) CampoPostulante.cv: error,
          },
        PasoPostulacion.preguntas => validarRespuestas(oferta.preguntas, respuestas),
        PasoPostulacion.confirmar => {
            if (validarConsentimiento(consentimiento) case final error?)
              CampoPostulante.consentimiento: error,
          },
      };

  /// Pasa al siguiente paso si el actual está bien. Devuelve si avanzó.
  bool siguiente() {
    errores = _validarPaso(paso);
    if (errores.isEmpty && !esUltimo) _indice++;
    _avisar();
    return errores.isEmpty;
  }

  void atras() {
    if (esPrimero || enviando) return;
    _indice--;
    errores = const {};
    _avisar();
  }

  /// Volver a un paso ya completado (desde el resumen).
  void irA(PasoPostulacion destino) {
    final i = pasos.indexOf(destino);
    if (i < 0 || i > _indice || enviando) return;
    _indice = i;
    errores = const {};
    _avisar();
  }

  /// Revisa todo otra vez y envía. Devuelve la confirmación o null si falló.
  Future<ConfirmacionPostulacion?> enviar() async {
    if (enviando) return null;
    for (final p in pasos) {
      final e = _validarPaso(p);
      if (e.isNotEmpty) {
        _indice = pasos.indexOf(p);
        errores = e;
        _avisar();
        return null;
      }
    }
    enviando = true;
    errorEnvio = null;
    _avisar();
    try {
      final r = await _repositorio.postular(NuevaPostulacion(
        ofertaId: oferta.id,
        datos: datos,
        cv: cv!,
        respuestas: {
          for (final p in oferta.preguntas)
            if ((respuestas[p.id] ?? '').trim().isNotEmpty) p.id: respuestas[p.id]!.trim(),
        },
        consentimientoAceptado: consentimiento,
        consentimientoVersion: oferta.consentimiento.version,
        fuente: fuente,
      ));
      confirmacion = r;
      return r;
    } on PostulacionException catch (e) {
      errorEnvio = e.mensaje;
      return null;
    } on Object {
      errorEnvio = 'No pudimos enviar tu postulación. Inténtalo otra vez.';
      return null;
    } finally {
      enviando = false;
      _avisar();
    }
  }

  void _avisar() {
    if (!_cerrado) notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
