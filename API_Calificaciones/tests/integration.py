"""Pruebas HTTP reales contra Tomcat + MySQL. Solo base local de pruebas.
No usa SQLite/H2/mocks. Requiere start-local.ps1 -Database calificaciones_test -Port 8082.
"""
import json
import pathlib
import urllib.request
import urllib.error
import uuid
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parents[1]
CONFIG = dict(line.split('=', 1) for line in (ROOT / '.local/calificaciones_test.properties').read_text().splitlines() if '=' in line)
assert CONFIG['MYSQLDATABASE'] == 'calificaciones_test'
BASE = 'http://127.0.0.1:8082/API_Calificaciones/api'
checks = []

def call(method, path, body=None, token=None, expected=200, label=None, raw=None):
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    data = raw.encode() if raw is not None else (json.dumps(body).encode() if body is not None else None)
    request = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        response = urllib.request.urlopen(request, timeout=20)
    except urllib.error.HTTPError as error:
        response = error
    with response:
        status = response.status
        text = response.read().decode()
    assert status == expected, f'{label or method + " " + path}: {status} != {expected}: {text}'
    value = json.loads(text) if text else None
    checks.append(label or f'{method} {path}: {expected}')
    return value

def check(condition, label):
    assert condition, label
    checks.append(label)

def login(email, password):
    return call('POST', '/auth/login', {'email': email, 'password': password})['token']

def run():
    check(call('GET', '/salud')['base_de_datos'] == 'MySQL', 'Salud comprueba MySQL')
    call('GET', '/alumnos', expected=401, label='Sin sesión no se leen alumnos')
    call('GET', '/alumnos', token='x'*43, expected=401, label='Token falso rechazado')
    call('POST', '/auth/login', {'email':CONFIG['BOOTSTRAP_EMAIL'], 'password':'incorrecta'}, expected=401)
    call('POST', '/auth/login', raw='{email: "mal"}', expected=400, label='JSON permisivo rechazado')
    call('POST', '/auth/login', raw='{"email":"a","email":"b","password":"c"}', expected=400, label='Claves duplicadas rechazadas')
    call('POST', '/auth/login', raw='['*30+'0'+']'*30, expected=400, label='Profundidad JSON acotada')
    call('POST', '/auth/login', raw='x'*16385, expected=413, label='Cuerpo mayor a 16 KiB rechazado')
    admin = login(CONFIG['BOOTSTRAP_EMAIL'], CONFIG['BOOTSTRAP_PASSWORD'])
    math = login('mate@demo.escuela', CONFIG['DEMO_PASSWORD'])
    spanish = login('espanol@demo.escuela', CONFIG['DEMO_PASSWORD'])
    me = call('GET', '/auth/me', token=math)
    check(me['rol'] == 'PROFESOR', 'Rol proviene del servidor')
    check('password' not in json.dumps(me), 'Perfil no expone contraseñas')
    assignments = call('GET', '/asignaciones', token=math)['datos']
    others = call('GET', '/asignaciones', token=spanish)['datos']
    check(len(assignments) == 3 and all(a['profesor_id'] == me['id'] for a in assignments), 'Profesor ve sus tres grados')
    check(len(call('GET', '/materias', token=math)['datos']) == 1, 'Profesor solo ve su materia')
    call('GET', f'/asignaciones/{others[0]["id"]}', token=math, expected=404, label='ID ajeno no permite leer otra asignación')
    check(call('GET', '/calificaciones?asignacion_id='+str(others[0]['id']), token=math)['total'] == 0, 'Filtrar ID ajeno no filtra datos privados')
    check(call('GET', '/usuarios', token=math)['total'] == 1, 'Profesor no enumera usuarios')
    call('POST', '/alumnos', {'matricula':'HACK','nombre':'X','apellidos':'X'}, math, 403)
    call('DELETE', '/alumnos/1', token=math, expected=403, label='Profesor no da de baja alumnos')
    call('PUT', '/usuarios/'+str(me['id']), {'rol':'COORDINADOR'}, math, 403, label='Profesor no eleva privilegios')
    call('GET', '/reportes/auditoria', token=math, expected=403)
    call('GET', '/reportes/alumnos/1?ciclo_id=1', token=math, expected=403)
    call('GET', '/alumnos?limit=101', token=admin, expected=400)
    call('GET', '/alumnos?limit=0', token=admin, expected=400)
    call('GET', '/alumnos?offset=-1', token=admin, expected=400)
    call('GET', '/alumnos?campo_desconocido=x', token=admin, expected=400)
    call('GET', '/grupos?ciclo_id=1%20OR%201=1', token=admin, expected=400, label='Filtro SQL inyectado rechazado')
    paged = call('GET', '/alumnos?limit=2&offset=1', token=admin)
    check(len(paged['datos']) == 2 and paged['total'] >= 15, 'Paginación y total')
    prefix = uuid.uuid4().hex[:8]
    group = call('GET', '/grupos/'+str(assignments[0]['grupo_id']), token=admin)
    cycle = group['ciclo_id']
    periods = call('GET', '/periodos?ciclo_id='+str(cycle), token=admin)['datos']
    period = next(p for p in periods if p['numero'] == 2)
    student = call('POST', '/alumnos', {'matricula':'TEST-'+prefix,'nombre':'María José','apellidos':"O'Connor"}, admin, 201)
    check(student['nombre'] == 'María José', 'UTF-8 y apellidos con apóstrofe preservados')
    call('POST', '/alumnos', {'matricula':'TEST-'+prefix,'nombre':'Duplicada','apellidos':'X'}, admin, 409)
    call('POST', '/alumnos', {'matricula':'X','nombre':'','apellidos':'X'}, admin, 400)
    call('PUT', '/alumnos/'+str(student['id']), {'activo':'false'}, admin, 400)
    enrollment = call('POST', '/inscripciones', {'alumno_id':student['id'],'grupo_id':group['id'],'ciclo_id':cycle}, admin, 201)
    call('POST', '/inscripciones', {'alumno_id':student['id'],'grupo_id':assignments[1]['grupo_id'],'ciclo_id':cycle}, admin, 409, label='Un alumno no puede tener dos grupos en el mismo ciclo')
    payload = {'inscripcion_id':enrollment['id'],'asignacion_id':assignments[0]['id'],'periodo_id':period['id'],'valor':8.75,'observaciones':'Buen desempeño'}
    call('POST', '/calificaciones', {**payload,'valor':10.01}, math, 400)
    call('POST', '/calificaciones', {**payload,'valor':-1}, math, 400)
    call('POST', '/calificaciones', {**payload,'valor':8.755}, math, 400)
    call('POST', '/calificaciones', {**payload,'valor':'9'}, math, 400)
    call('POST', '/calificaciones', {**payload,'asignacion_id':others[0]['id']}, math, 403, label='Profesor no califica la materia ajena')
    call('POST', '/calificaciones', {**payload,'asignacion_id':assignments[1]['id']}, math, 400, label='Alumno de otro grupo rechazado')
    grade = call('POST', '/calificaciones', payload, math, 201)
    call('POST', '/calificaciones', payload, math, 409, label='No se duplican calificaciones por alumno/materia/periodo')
    call('GET', '/calificaciones/'+str(grade['id']), token=spanish, expected=404)
    call('PUT', '/calificaciones/'+str(grade['id']), {'valor':9,'version':1}, spanish, 404)
    call('DELETE', '/calificaciones/'+str(grade['id'])+'?version=1', token=math, expected=403)
    updated = call('PUT', '/calificaciones/'+str(grade['id']), {'valor':9,'version':1}, math)
    check(updated['version'] == 2 and updated['valor'] == 9, 'Modificar incrementa versión')
    call('PUT', '/calificaciones/'+str(grade['id']), {'valor':7,'version':1}, admin, 409, label='Versión obsoleta no pisa edición')
    call('DELETE', '/calificaciones/'+str(grade['id'])+'?version=1', token=admin, expected=409)
    call('DELETE', '/calificaciones/'+str(grade['id']), token=admin, expected=400)
    call('PUT', '/periodos/'+str(period['id']), {'abierto':False}, admin)
    try:
        call('PUT', '/calificaciones/'+str(grade['id']), {'valor':8,'version':2}, math, 403, label='Profesor no cambia periodo cerrado')
        call('PUT', '/calificaciones/'+str(grade['id']), {'valor':10,'version':2}, admin)
    finally:
        call('PUT', '/periodos/'+str(period['id']), {'abierto':True}, admin)
    report = call('GET', f'/reportes/alumnos/{student["id"]}?ciclo_id={cycle}', token=admin)
    check(any(r['valor'] is None for r in report['calificaciones']), 'Faltantes se reportan null, no cero')
    check(all(r['promedio_final'] is None for r in report['promedios']), 'Promedio final pendiente hasta completar periodos')
    call('DELETE', '/alumnos/'+str(student['id']), token=admin, expected=204)
    call('GET', '/alumnos/'+str(student['id']), token=math, expected=404)
    call('DELETE', '/inscripciones/'+str(enrollment['id']), token=admin, expected=204, label='Puede archivar inscripción después de dar de baja al alumno')
    call('POST', '/calificaciones', {**payload,'periodo_id':periods[0]['id']}, admin, 409, label='No se captura para alumno dado de baja')
    check(call('GET', '/calificaciones/'+str(grade['id']), token=admin)['valor'] == 10, 'Baja conserva historial')
    call('PUT', '/alumnos/'+str(student['id']), {'activo':True}, admin)
    call('PUT', '/inscripciones/'+str(enrollment['id']), {'activo':True}, admin)
    newcycle = call('POST', '/ciclos', {'nombre':'TEST-'+prefix,'fecha_inicio':'2027-08-01','fecha_fin':'2028-07-01'}, admin, 201)
    newperiod = call('POST', '/periodos', {'ciclo_id':newcycle['id'],'nombre':'Primer trimestre','numero':1}, admin, 201)
    call('POST', '/calificaciones', {**payload,'periodo_id':newperiod['id']}, admin, 400, label='No mezcla ciclos escolares')
    call('PUT', '/grupos/'+str(group['id']), {'ciclo_id':newcycle['id']}, admin, 409)
    call('PUT', '/asignaciones/'+str(assignments[0]['id']), {'grupo_id':assignments[1]['grupo_id']}, admin, 409)
    # Dos escrituras con la misma versión: una debe guardar y otra recibir conflicto.
    def concurrent(value):
        req=urllib.request.Request(BASE+'/calificaciones/'+str(grade['id']), data=json.dumps({'valor':value,'version':3}).encode(), headers={'Content-Type':'application/json','Authorization':'Bearer '+admin}, method='PUT')
        try:
            with urllib.request.urlopen(req,timeout=20) as res: return res.status
        except urllib.error.HTTPError as error:
            with error: return error.code
    with ThreadPoolExecutor(max_workers=2) as pool:
        statuses=sorted(pool.map(concurrent,[7,8]))
    check(statuses == [200,409], 'Concurrencia real: una escritura y un conflicto')
    call('DELETE', '/calificaciones/'+str(grade['id'])+'?version=4', token=admin, expected=204)
    call('GET', '/calificaciones/'+str(grade['id']), token=admin, expected=404)
    audit = call('GET', '/reportes/auditoria', token=admin)
    relevant=[r for r in audit['datos'] if r['recurso']=='calificaciones' and r['registro_id']==grade['id']]
    check(any(r['accion']=='ELIMINAR' and r['anterior']['valor'] in [7,8] for r in relevant), 'Auditoría preserva calificación eliminada')
    check('password_hash' not in json.dumps(audit), 'Auditoría no revela hashes de contraseñas')
    admin_id=call('GET','/auth/me',token=admin)['id']
    call('DELETE','/usuarios/'+str(admin_id),token=admin,expected=409,label='No se desactiva último coordinador')
    newuser = call('POST','/usuarios',{'nombre':'Temporal','email':prefix+'@test.escuela','rol':'PROFESOR','password':'ClaveTemporal123!'},admin,201)
    newtoken=login(newuser['email'],'ClaveTemporal123!')
    call('PUT','/auth/password',{'actual':'incorrecta','nueva':'NuevaClaveSegura123!'},newtoken,401)
    call('PUT','/auth/password',{'actual':'ClaveTemporal123!','nueva':'NuevaClaveSegura123!'},newtoken)
    call('GET','/auth/me',token=newtoken,expected=401,label='Cambiar contraseña invalida sesiones')
    newtoken=login(newuser['email'],'NuevaClaveSegura123!')
    call('DELETE','/usuarios/'+str(newuser['id']),token=admin,expected=204)
    call('GET','/auth/me',token=newtoken,expected=401,label='Desactivar usuario invalida sesiones')
    call('POST','/auth/login',{'email':newuser['email'],'password':'NuevaClaveSegura123!'},expected=401)
    call('POST','/auth/logout',token=math,expected=204)
    call('GET','/auth/me',token=math,expected=401,label='Logout revoca el token')
    for attempt in range(10):
        call('POST','/auth/login',{'email':prefix+'@no-existe.escuela','password':'incorrecta'},expected=401)
    call('POST','/auth/login',{'email':prefix+'@no-existe.escuela','password':'incorrecta'},expected=429,label='Límite de intentos de acceso')
    call('POST','/auth/logout',token=spanish,expected=204)
    call('POST','/auth/logout',token=admin,expected=204)
    report={'resultado':'PASS','comprobaciones':len(checks),'base':'calificaciones_test','url':BASE,'detalle':checks}
    (ROOT/'.local/test-results.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print(f'PASS: {len(checks)} comprobaciones HTTP contra Tomcat 11 y MySQL 8.')

if __name__ == '__main__':
    run()
