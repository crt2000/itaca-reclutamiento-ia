# Entrega 2 · Auditoría y validación oficial

- `GET /api/v1/org/auditoria?usuario=&entidad=&accion=&desde=&hasta=&page=&size=`: admin de empresa y gerente (restringido a su unidad). `hasta` inclusivo UTC. Orden fecha descendente. Un evento por campo; `campo=null` para alta/baja. Registro de importación y de transiciones.
- `GET /api/v1/org/organigrama/estado?unidad_id=<id>` devuelve estado, revisión, UUID del validador y fecha.
- `POST /api/v1/org/organigrama/validar` con `{"unidad_id":1,"revision":1}` requiere gerente de esa unidad. Revisión antigua: 409. Editar área/puesto después de validar regresa a borrador y aumenta revisión; historial conserva aprobación previa.
- Implementación: `app/modules/auth_tenant/audit.py`, `models.py`, `router.py`; hooks antes del commit en `org_mof/service.py` e `import_export.py`. Migración `org_audit_0001`. Pruebas en `tests/test_auth_tenant.py`.
- Evidencia a producir en entorno destino: `python scripts/demo_entregables.py` con Uvicorn y Redis funcionando. Adjuntar captura de sección ENTREGA 2 o video y `.local_evidencias/S5_auditoria_validacion.json` revisado. No incluir credenciales.
- El estado se consulta por unidad y el árbol existente no cambia de formato. Isabel/Edu deben integrar los endpoints de estado/validación; permisos pendientes de revisión de GDH.
