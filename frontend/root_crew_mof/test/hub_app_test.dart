import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/app/hub_app.dart';
import 'package:root_crew_mof/core/files/servicio_archivos.dart';

import 'helpers/mock_helpers.dart';

void tamano(WidgetTester tester, Size s) {
  tester.view.physicalSize = s;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

const escritorio = Size(1400, 900);
const movil = Size(390, 844);

Future<void> abrirYEntrar(
  WidgetTester tester,
  String email, {
  String password = passwordDemo,
  ArchivosFalsos? archivos,
}) async {
  await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba(archivos: archivos)));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), email);
  await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), password);
  await tester.tap(find.text('Ingresar'));
  await tester.pumpAndSettle();
}

/// Etiquetas del menú lateral.
List<String> menuLateral(WidgetTester tester) => [
      for (final d in tester.widget<NavigationRail>(find.byType(NavigationRail)).destinations)
        (d.label as Text).data!,
    ];

void main() {
  testWidgets('login: valida campos vacíos', (tester) async {
    tamano(tester, escritorio);
    await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu correo.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
  });

  testWidgets('login: credenciales incorrectas muestran el error y conservan el correo', (tester) async {
    tamano(tester, escritorio);
    await abrirYEntrar(tester, 'admin@grupoitaca.test', password: 'incorrecta');
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(find.text('admin@grupoitaca.test'), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('login: usuario de prueba rellena el formulario', (tester) async {
    tamano(tester, escritorio);
    await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuarios de prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('superadmin@itaca.test · Ítaca · Plataforma'));
    await tester.pump();
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(menuLateral(tester), ['Empresas']);
  });

  group('cada rol ve solo lo que le corresponde', () {
    const esperado = {
      'superadmin@itaca.test': ['Empresas'],
      'admin@grupoitaca.test': ['Puestos', 'Organigrama', 'Importar', 'Historial', 'Usuarios'],
      'gerente@grupoitaca.test': [
        'Puestos',
        'Organigrama',
        'Solicitudes',
        'Historial',
        'Convocatorias',
      ],
      'analista@grupoitaca.test': [
        'Puestos',
        'Organigrama',
        'Importar',
        'Solicitudes',
        'Convocatorias',
      ],
      'postulante@grupoitaca.test': ['Mi postulación'],
    };
    for (final e in esperado.entries) {
      testWidgets(e.key, (tester) async {
        tamano(tester, escritorio);
        await abrirYEntrar(tester, e.key);
        expect(menuLateral(tester), e.value);
      });
    }
  });

  testWidgets('Superadmin: panel de empresas con licencia por vencer', (tester) async {
    tamano(tester, escritorio);
    await abrirYEntrar(tester, 'superadmin@itaca.test');
    expect(find.text('Andina Retail'), findsOneWidget);
    expect(find.text('Constructora Sur'), findsOneWidget);
    expect(find.text('Registrar licencia'), findsOneWidget); // Constructora Sur
    expect(find.text('Asignar administrador'), findsOneWidget);

    await tester.tap(find.text('Nueva empresa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear empresa'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa el nombre de la empresa.'), findsOneWidget);
    expect(find.text('Ingresa el RUC.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre de la empresa *'), 'Clínica Norte');
    await tester.enterText(find.widgetWithText(TextFormField, 'RUC *'), '20601234567'); // ya existe
    await tester.tap(find.text('Crear empresa'));
    await tester.pumpAndSettle();
    expect(find.text('Ya existe una empresa con el RUC 20601234567.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'RUC *'), '20111222333');
    await tester.tap(find.text('Crear empresa'));
    await tester.pumpAndSettle();
    expect(find.text('Clínica Norte'), findsOneWidget);
  });

  testWidgets('Admin: la gestión de usuarios muestra solo su empresa y protege su propio usuario',
      (tester) async {
    tamano(tester, escritorio);
    await abrirYEntrar(tester, 'admin@grupoitaca.test');
    await tester.tap(find.text('Usuarios'));
    await tester.pumpAndSettle();
    expect(find.text('Jorge Salazar'), findsOneWidget);
    expect(find.text('Pedro Huamán'), findsNothing); // otra empresa
    expect(find.text('Tú'), findsOneWidget);
    expect(find.text('5 usuarios · 4 activos'), findsOneWidget);

    // Desactivar a otro usuario pide confirmación.
    final switches = find.byType(Switch);
    await tester.tap(switches.at(1)); // Jorge Salazar (orden alfabético: Carla, Jorge, ...)
    await tester.pumpAndSettle();
    expect(find.text('¿Desactivar a Jorge Salazar?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Desactivar'));
    await tester.pumpAndSettle();
    expect(find.text('Jorge Salazar fue desactivado.'), findsOneWidget);
    expect(find.text('5 usuarios · 3 activos'), findsOneWidget);
  });

  testWidgets('móvil: barra inferior con "Más" y cierre de sesión', (tester) async {
    tamano(tester, movil);
    await abrirYEntrar(tester, 'admin@grupoitaca.test');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
    expect(find.text('Historial'), findsOneWidget);
    expect(find.text('Usuarios'), findsOneWidget);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('importación: vista previa marca los errores y no deja confirmar', (tester) async {
    tamano(tester, escritorio);
    final archivos = ArchivosFalsos(
      elegido: ArchivoElegido(
        nombre: 'S5_Dandy_Prueba_con_errores.xlsx',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
    );
    await abrirYEntrar(tester, 'analista@grupoitaca.test', archivos: archivos);
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Plantilla Excel'));
    await tester.pumpAndSettle();
    expect(archivos.guardados, ['plantilla_organigrama.xlsx']);

    await tester.tap(find.text('Elegir archivo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hay 9 errores en 9 filas'), findsOneWidget);
    expect(find.text('• reporta_a: Un puesto no puede reportarse a sí mismo'), findsOneWidget);
    final boton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Corrige los errores para confirmar'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(boton.onPressed, isNull);

    // Un archivo correcto sí se puede confirmar.
    archivos.elegido = ArchivoElegido(nombre: 'organigrama.xlsx', bytes: Uint8List.fromList([1]));
    await tester.tap(find.text('Elegir otro'));
    await tester.pumpAndSettle();
    expect(find.text('El archivo no tiene errores. Revisa las filas y confirma la carga.'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirmar carga'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar carga'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirmar carga').last);
    await tester.pumpAndSettle();
    expect(find.text('3. Carga confirmada'), findsOneWidget);
  });

  testWidgets('al volver al historial se ven los cambios hechos en otra sección', (tester) async {
    tamano(tester, escritorio);
    final archivos = ArchivosFalsos(
      elegido: ArchivoElegido(nombre: 'organigrama.xlsx', bytes: Uint8List.fromList([1])),
    );
    await abrirYEntrar(tester, 'admin@grupoitaca.test', archivos: archivos);
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    final antes = find.textContaining('Mostrando ').evaluate().single.widget as Text;

    // Importar un archivo correcto registra un cambio nuevo en la auditoría.
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir archivo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Confirmar carga'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar carga'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirmar carga').last);
    await tester.pumpAndSettle();
    expect(find.text('3. Carga confirmada'), findsOneWidget);

    // Antes el historial seguía mostrando la lista vieja hasta cerrar sesión.
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    final despues = find.textContaining('Mostrando ').evaluate().single.widget as Text;
    expect(despues.data, isNot(antes.data));
    expect(find.text('organigrama.xlsx'), findsWidgets);

    // La importación no se reinicia al cambiar de sección: conserva su estado.
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();
    expect(find.text('3. Carga confirmada'), findsOneWidget);
  });

  testWidgets('historial: el gerente ve los cambios de su empresa', (tester) async {
    tamano(tester, escritorio);
    await abrirYEntrar(tester, 'gerente@grupoitaca.test');
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('Mostrando 15 de 15 cambios'), findsOneWidget);
    expect(find.text('Organigrama Grupo Ítaca'), findsWidgets);
  });

  testWidgets('activar cuenta: código inválido avisa; válido vuelve al login y permite entrar',
      (tester) async {
    tamano(tester, escritorio);
    final servidor = servidorDePrueba();
    await servidor.preparar();
    final codigo = servidor.invitar('u-a-04');
    await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba(servidor: servidor)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('¿Te invitaron? Activa tu cuenta'));
    await tester.pumpAndSettle();
    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'x' * 30);
    await tester.enterText(campos.at(1), 'mi frase muy segura');
    await tester.enterText(campos.at(2), 'otra frase');
    await tester.tap(find.widgetWithText(FilledButton, 'Activar cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);

    await tester.enterText(campos.at(2), 'mi frase muy segura');
    await tester.tap(find.widgetWithText(FilledButton, 'Activar cuenta'));
    await tester.pumpAndSettle();
    expect(find.textContaining('El código no es válido, ya se usó o venció'), findsOneWidget);

    await tester.enterText(campos.at(0), codigo);
    await tester.tap(find.widgetWithText(FilledButton, 'Activar cuenta'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu cuenta quedó activada'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), 'postulante@grupoitaca.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), 'mi frase muy segura');
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(menuLateral(tester), ['Mi postulación']);
  });
}
