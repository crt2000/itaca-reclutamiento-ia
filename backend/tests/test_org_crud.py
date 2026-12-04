API = "/api/v1/org"


# ------------------------------------------------------------------ Áreas
def test_crear_y_listar_areas_con_jerarquia(client, estructura):
    r = client.get(f"{API}/areas", params={"solo_raiz": True})
    assert r.status_code == 200
    assert [a["nombre"] for a in r.json()["items"]] == ["Marketing"]

    r = client.get(f"{API}/areas", params={"area_padre_id": estructura["mkt"]["id"]})
    assert [a["nombre"] for a in r.json()["items"]] == ["Diseño"]


def test_area_padre_inexistente_422(client):
    r = client.post(f"{API}/areas", json={"nombre": "X", "area_padre_id": 999})
    assert r.status_code == 422
    assert r.json()["error"]["codigo"] == "regla_de_negocio"


def test_area_nombre_repetido_en_mismo_nivel_409(client, estructura):
    r = client.post(f"{API}/areas", json={"nombre": "diseño", "area_padre_id": estructura["mkt"]["id"]})
    assert r.status_code == 409


def test_area_no_puede_crear_ciclo(client, estructura):
    mkt, dis = estructura["mkt"]["id"], estructura["dis"]["id"]
    assert client.patch(f"{API}/areas/{mkt}", json={"area_padre_id": mkt}).status_code == 422
    r = client.patch(f"{API}/areas/{mkt}", json={"area_padre_id": dis})
    assert r.status_code == 422
    assert "ciclo" in r.json()["error"]["mensaje"]


def test_no_elimina_area_con_puestos_o_subareas(client, estructura):
    assert client.delete(f"{API}/areas/{estructura['mkt']['id']}").status_code == 409
    vacia = client.post(f"{API}/areas", json={"nombre": "Temporal"}).json()
    assert client.delete(f"{API}/areas/{vacia['id']}").status_code == 204
    assert client.get(f"{API}/areas/{vacia['id']}").status_code == 404


def test_campos_obligatorios_area(client):
    r = client.post(f"{API}/areas", json={"nombre": "   "})
    assert r.status_code == 422
    assert r.json()["error"]["detalles"][0]["campo"] == "nombre"


# ------------------------------------------------------------------ Puestos + MOF
def test_crear_puesto_con_mof_y_consultarlo(client, estructura):
    p = estructura["disenador"]
    assert p["codigo"] == "MKT-002"
    assert p["area_nombre"] == "Diseño"
    assert p["reporta_a_nombre"] == "Gerente de Marketing"
    assert p["tiene_mof"] is True
    assert p["mof"]["funciones_principales"] == ["Diseñar flyers"]
    assert p["mof"]["version"] == 1

    r = client.get(f"{API}/puestos/{p['id']}")
    assert r.status_code == 200
    assert r.json()["mof"]["competencias_blandas"] == ["Creatividad"]


def test_codigo_automatico(client, estructura):
    r = client.post(f"{API}/puestos", json={"nombre": "Asistente", "area_id": estructura["mkt"]["id"]})
    assert r.status_code == 201
    assert r.json()["codigo"].startswith("P")


def test_puesto_no_puede_reportarse_a_si_mismo(client, estructura):
    pid = estructura["ger"]["id"]
    r = client.patch(f"{API}/puestos/{pid}", json={"reporta_a_puesto_id": pid})
    assert r.status_code == 422
    assert r.json()["error"]["detalles"][0]["campo"] == "reporta_a_puesto_id"


def test_puesto_ciclo_en_linea_de_mando(client, estructura):
    ger, dis = estructura["ger"]["id"], estructura["disenador"]["id"]
    r = client.patch(f"{API}/puestos/{ger}", json={"reporta_a_puesto_id": dis})
    assert r.status_code == 422


def test_puesto_area_inexistente_y_codigo_duplicado(client, estructura):
    assert client.post(f"{API}/puestos", json={"nombre": "X", "area_id": 999}).status_code == 422
    r = client.post(f"{API}/puestos", json={"nombre": "X", "codigo": "mkt-001", "area_id": estructura["mkt"]["id"]})
    assert r.status_code == 409


def test_mof_requiere_funcion_principal(client, estructura):
    r = client.put(f"{API}/puestos/{estructura['ger']['id']}/mof", json={"responsabilidades": ["algo"]})
    assert r.status_code == 422


def test_mof_put_sube_version_y_limpia_listas(client, estructura):
    pid = estructura["disenador"]["id"]
    r = client.put(
        f"{API}/puestos/{pid}/mof",
        json={"funciones_principales": [" Diseñar flyers ", "", "Diseñar flyers", "Editar video"]},
    )
    assert r.status_code == 200
    assert r.json()["version"] == 2
    assert r.json()["funciones_principales"] == ["Diseñar flyers", "Editar video"]


def test_get_mof_inexistente_404(client, estructura):
    assert client.get(f"{API}/puestos/{estructura['ger']['id']}/mof").status_code == 404


def test_editar_puesto_parcial_y_quitar_jefe(client, estructura):
    pid = estructura["disenador"]["id"]
    r = client.patch(f"{API}/puestos/{pid}", json={"nombre": "Diseñador Senior", "reporta_a_puesto_id": None})
    assert r.status_code == 200
    assert r.json()["nombre"] == "Diseñador Senior"
    assert r.json()["reporta_a_puesto_id"] is None
    assert r.json()["mof"]["version"] == 1  # el MOF no se tocó


def test_no_elimina_puesto_con_subordinados(client, estructura):
    assert client.delete(f"{API}/puestos/{estructura['ger']['id']}").status_code == 409
    assert client.delete(f"{API}/puestos/{estructura['disenador']['id']}").status_code == 204
    assert client.delete(f"{API}/puestos/{estructura['ger']['id']}").status_code == 204


def test_listado_paginacion_y_filtros(client, estructura):
    for i in range(25):
        client.post(f"{API}/puestos", json={"nombre": f"Asesor {i:02d}", "area_id": estructura["dis"]["id"]})

    r = client.get(f"{API}/puestos", params={"size": 10, "page": 3})
    body = r.json()
    assert body["total"] == 27 and body["pages"] == 3 and len(body["items"]) == 7

    r = client.get(f"{API}/puestos", params={"q": "gerente"})
    assert [p["codigo"] for p in r.json()["items"]] == ["MKT-001"]

    r = client.get(f"{API}/puestos", params={"area_id": estructura["mkt"]["id"], "size": 100})
    assert r.json()["total"] == 1
    r = client.get(f"{API}/puestos", params={"area_id": estructura["mkt"]["id"], "incluir_subareas": True, "size": 100})
    assert r.json()["total"] == 27


# ------------------------------------------------------------------ Procesos MAPRO
def test_vincular_procesos_mapro(client, estructura):
    p1 = client.post(f"{API}/procesos", json={"codigo": "MAP-01", "nombre": "Diseño de piezas"}).json()
    p2 = client.post(f"{API}/procesos", json={"codigo": "MAP-02", "nombre": "Redes sociales"}).json()
    pid = estructura["disenador"]["id"]

    r = client.put(
        f"{API}/puestos/{pid}/procesos",
        json=[{"proceso_id": p1["id"], "rol": "responsable"}, {"proceso_id": p2["id"]}],
    )
    assert r.status_code == 200
    assert [(v["codigo"], v["rol"]) for v in r.json()] == [("MAP-01", "responsable"), ("MAP-02", "participa")]
    assert len(client.get(f"{API}/puestos/{pid}").json()["procesos"]) == 2

    # no se puede borrar un proceso vinculado
    assert client.delete(f"{API}/procesos/{p1['id']}").status_code == 409
    assert client.put(f"{API}/puestos/{pid}/procesos", json=[{"proceso_id": 999}]).status_code == 422


# ------------------------------------------------------------------ Organigrama
def test_organigrama_arbol(client, estructura):
    r = client.get(f"{API}/organigrama")
    assert r.status_code == 200
    raiz = r.json()[0]
    assert raiz["nombre"] == "Marketing"
    assert raiz["puestos"][0]["codigo"] == "MKT-001"
    assert raiz["subareas"][0]["puestos"][0]["reporta_a_puesto_id"] == estructura["ger"]["id"]


# ------------------------------------------------------------------ Aislamiento multiempresa
def test_empresa_b_no_ve_ni_modifica_datos_de_a(client, estructura, B):
    pid, aid = estructura["ger"]["id"], estructura["mkt"]["id"]

    assert client.get(f"{API}/puestos", headers=B).json()["total"] == 0
    assert client.get(f"{API}/areas", headers=B).json()["total"] == 0
    assert client.get(f"{API}/organigrama", headers=B).json() == []
    assert client.get(f"{API}/puestos/{pid}", headers=B).status_code == 404
    assert client.patch(f"{API}/puestos/{pid}", json={"nombre": "hack"}, headers=B).status_code == 404
    assert client.delete(f"{API}/puestos/{pid}", headers=B).status_code == 404
    assert client.put(f"{API}/puestos/{pid}/mof", json={"funciones_principales": ["x"]}, headers=B).status_code == 404

    # B no puede colgar su área ni su puesto de registros de A
    r = client.post(f"{API}/areas", json={"nombre": "Intrusa", "area_padre_id": aid}, headers=B)
    assert r.status_code == 422
    area_b = client.post(f"{API}/areas", json={"nombre": "Ventas"}, headers=B).json()
    r = client.post(
        f"{API}/puestos", json={"nombre": "X", "area_id": area_b["id"], "reporta_a_puesto_id": pid}, headers=B
    )
    assert r.status_code == 422

    # el mismo código puede existir en dos empresas distintas
    r = client.post(f"{API}/puestos", json={"nombre": "Gerente", "codigo": "MKT-001", "area_id": area_b["id"]}, headers=B)
    assert r.status_code == 201
    assert client.get(f"{API}/puestos/{pid}").json()["nombre"] == "Gerente de Marketing"


def test_fk_compuesta_impide_relacion_entre_empresas_en_la_base(SessionTest, estructura):
    """Aunque el código tuviera un error, la base rechaza colgar un registro de B de uno de A."""
    import uuid

    import pytest
    from sqlalchemy.exc import IntegrityError

    from app.modules.org_mof.models import Area

    db = SessionTest()
    db.add(Area(tenant_id=uuid.UUID("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"), nombre="X", area_padre_id=estructura["mkt"]["id"]))
    with pytest.raises(IntegrityError):
        db.commit()
    db.rollback()
    db.close()
