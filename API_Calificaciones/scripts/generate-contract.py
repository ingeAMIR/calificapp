"""Genera OpenAPI/Postman sin incluir configuración privada ni credenciales."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def integer(low=1, high=None):
    value={'type':'integer','format':'int64','minimum':low}
    if high is not None: value['maximum']=high
    return value
def string(maximum=120, **extra):
    return {'type':'string','minLength':1,'maxLength':maximum,**extra}
boolean={'type':'boolean','default':True}
catalogs={
    'usuarios':{'nombre':string(),'email':string(190,format='email'),'password':string(128,format='password',minLength=12),'rol':{'type':'string','enum':['COORDINADOR','PROFESOR']},'activo':boolean},
    'ciclos':{'nombre':string(50),'fecha_inicio':string(10,format='date'),'fecha_fin':string(10,format='date'),'activo':boolean},
    'grupos':{'ciclo_id':integer(),'grado':integer(1,3),'nombre':string(30),'activo':boolean},
    'materias':{'nombre':string(100),'activo':boolean},
    'alumnos':{'matricula':string(40),'nombre':string(),'apellidos':string(150),'activo':boolean},
    'inscripciones':{'alumno_id':integer(),'grupo_id':integer(),'ciclo_id':integer(),'activo':boolean},
    'asignaciones':{'profesor_id':integer(),'grupo_id':integer(),'materia_id':integer(),'activo':boolean},
    'periodos':{'ciclo_id':integer(),'nombre':string(50),'numero':integer(1,3),'abierto':boolean,'activo':boolean},
}
def obj(properties, required=None, closed=False):
    out={'type':'object','properties':properties}
    if required: out['required']=required
    if closed: out['additionalProperties']=False
    return out
def ref(name): return {'$ref':'#/components/schemas/'+name}
def content(schema): return {'application/json':{'schema':schema}}
def result(schema, description='Operación correcta'): return {'description':description,'content':content(schema)}
def body(schema): return {'required':True,'content':content(schema)}
def parameter(name,schema,place='query',required=False): return {'name':name,'in':place,'required':required,'schema':schema}
pagination=[parameter('limit',{'type':'integer','minimum':1,'maximum':100,'default':100}),parameter('offset',{'type':'integer','minimum':0,'default':0})]
id_parameter=parameter('id',integer(),'path',True)
errors={str(code):result(ref('Error'),description) for code,description in [(400,'Entrada inválida'),(401,'Sesión inválida'),(403,'Acción no autorizada'),(404,'No existe o no es visible'),(409,'Conflicto de datos o versión'),(413,'Cuerpo superior a 16 KiB'),(415,'Content-Type inválido'),(429,'Demasiados intentos'),(500,'Error interno')]}
spec={'openapi':'3.0.3','info':{'title':'API Calificaciones Secundaria','version':'1.0.0','description':'Java 21 / Jersey 4 / MySQL. Catálogos: baja lógica. Calificaciones: versión optimista y auditoría. PUT de catálogos acepta campos parciales.'},'servers':[{'url':'https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api','description':'Northflank Sandbox; MySQL privado con TLS'},{'url':'http://localhost:8081/API_Calificaciones/api','description':'Windows local'}],'security':[{'bearerAuth':[]}],'paths':{},'components':{'securitySchemes':{'bearerAuth':{'type':'http','scheme':'bearer','description':'Token opaco de login; dura ocho horas. No es JWT.'}},'schemas':{}}}
schemas=spec['components']['schemas']
schemas['Error']=obj({'error':obj({'status':integer(100,599),'mensaje':string(1000),'referencia':{'type':'string'}},['status','mensaje','referencia'])},['error'])
schemas['Perfil']=obj({'id':integer(),'nombre':string(),'email':string(190),'rol':{'type':'string','enum':['COORDINADOR','PROFESOR']}},['id','nombre','email','rol'])
def operation(name,tag,success=None,status=200,**extra):
    responses=dict(errors)
    responses[str(status)]=result(success) if success is not None else {'description':'Sin cuerpo'}
    return {'operationId':name,'tags':[tag],'responses':responses,**extra}
for resource,fields in catalogs.items():
    name=resource.title()
    schemas[name+'Crear']=obj(fields,[k for k in fields if k not in ['activo','abierto']],True)
    schemas[name+'Editar']=obj(fields,closed=True)
    response_fields={'id':integer(),**{k:v for k,v in fields.items() if k!='password'}}
    if resource=='usuarios': response_fields['creado_en']={'type':'string','format':'date-time'}
    schemas[name]=obj(response_fields,list(response_fields))
    schemas[name+'Pagina']=obj({'datos':{'type':'array','items':ref(name)},'total':integer(0),'limit':integer(1,100),'offset':integer(0)},['datos','total','limit','offset'])
    filters=[parameter(k,fields[k]) for k in fields if k in ['activo','ciclo_id','grupo_id','alumno_id','materia_id','profesor_id','rol']]
    spec['paths']['/'+resource]={
        'get':operation('listar'+name,resource,ref(name+'Pagina'),parameters=pagination+filters,summary='Lista filtrada por permisos'),
        'post':operation('crear'+name,resource,ref(name),201,requestBody=body(ref(name+'Crear')),summary='Solo coordinador'),
    }
    spec['paths']['/'+resource+'/{id}']={'parameters':[id_parameter],
        'get':operation('obtener'+name,resource,ref(name)),
        'put':operation('editar'+name,resource,ref(name),requestBody=body(ref(name+'Editar')),summary='Solo coordinador; cambios parciales'),
        'delete':operation('baja'+name,resource,status=204,summary='Solo coordinador; establece activo=false'),
    }
schemas['Login']=obj({'email':string(190,format='email'),'password':string(128,format='password')},['email','password'],True)
schemas['Sesion']=obj({'token':{'type':'string'},'tipo':{'type':'string','enum':['Bearer']},'expira_en':{'type':'string','format':'date-time'},'usuario':ref('Perfil')},['token','tipo','expira_en','usuario'])
spec['paths']['/auth/login']={'post':operation('login','Autenticación',ref('Sesion'),security=[],requestBody=body(ref('Login')))}
spec['paths']['/auth/me']={'get':operation('perfil','Autenticación',ref('Perfil'))}
spec['paths']['/auth/logout']={'post':operation('logout','Autenticación',status=204)}
spec['paths']['/auth/password']={'put':operation('cambiarPassword','Autenticación',obj({'mensaje':{'type':'string'}}),requestBody=body(obj({'actual':string(128),'nueva':string(128,minLength=12)},['actual','nueva'],True)),summary='Revoca todas las sesiones del usuario')}
spec['paths']['/salud']={'get':{'operationId':'salud','tags':['Salud'],'security':[],'responses':{'200':result(obj({'estado':{'type':'string','enum':['ok']},'base_de_datos':{'type':'string','enum':['MySQL']},'version':{'type':'string'}})),'503':result(obj({'estado':{'type':'string','enum':['no_disponible']}}),'MySQL no disponible')}}}
grade_fields={'inscripcion_id':integer(),'asignacion_id':integer(),'periodo_id':integer(),'valor':{'type':'number','minimum':0,'maximum':10,'multipleOf':0.01},'observaciones':{'type':'string','maxLength':500}}
schemas['CalificacionCrear']=obj(grade_fields,['inscripcion_id','asignacion_id','periodo_id','valor'],True)
schemas['CalificacionEditar']=obj({'valor':grade_fields['valor'],'observaciones':grade_fields['observaciones'],'version':integer()},['valor','version'],True)
grade_response={'id':integer(),**grade_fields,'version':integer(),'grupo_id':integer(),'actualizado_por':integer(),'actualizado_en':{'type':'string','format':'date-time'},'alumno_id':integer(),'matricula':string(40),'alumno_nombre':string(),'apellidos':string(150),'materia_id':integer(),'materia_nombre':string(100),'grado':integer(1,3),'grupo_nombre':string(30),'ciclo_id':integer(),'periodo_nombre':string(50),'profesor_id':integer()}
schemas['Calificacion']=obj(grade_response,list(grade_response))
schemas['CalificacionPagina']=obj({'datos':{'type':'array','items':ref('Calificacion')},'total':integer(0),'limit':integer(1,100),'offset':integer(0)},['datos','total','limit','offset'])
spec['paths']['/calificaciones']={
    'get':operation('listarCalificaciones','Calificaciones',ref('CalificacionPagina'),parameters=pagination+[parameter(k,integer()) for k in ['alumno_id','inscripcion_id','asignacion_id','grupo_id','materia_id','periodo_id','ciclo_id']]),
    'post':operation('crearCalificacion','Calificaciones',ref('Calificacion'),201,requestBody=body(ref('CalificacionCrear'))),
}
spec['paths']['/calificaciones/{id}']={'parameters':[id_parameter],
    'get':operation('obtenerCalificacion','Calificaciones',ref('Calificacion')),
    'put':operation('editarCalificacion','Calificaciones',ref('Calificacion'),requestBody=body(ref('CalificacionEditar'))),
    'delete':operation('eliminarCalificacion','Calificaciones',status=204,parameters=[parameter('version',integer(),required=True)],summary='Solo coordinador; auditoría y versión obligatoria'),
}
spec['paths']['/reportes/alumnos/{id}']={'get':operation('boletaAlumno','Reportes',{'type':'object','description':'alumno, inscripcion, calificaciones y promedios; véase API.md'},parameters=[id_parameter,parameter('ciclo_id',integer(),required=True)],summary='Solo coordinador')}
spec['paths']['/reportes/resumen']={'get':operation('resumen','Reportes',obj({k:integer(0) for k in ['alumnos_activos','profesores_activos','grupos_activos','calificaciones_capturadas']}),summary='Solo coordinador')}
spec['paths']['/reportes/auditoria']={'get':operation('auditoria','Reportes',{'type':'object'},parameters=pagination,summary='Solo coordinador; snapshots sin hashes ni tokens')}
(ROOT/'docs/openapi.json').write_text(json.dumps(spec,ensure_ascii=False,indent=2),encoding='utf-8')

def request(name,method,path,payload=None,noauth=False):
    req={'method':method,'header':[{'key':'Content-Type','value':'application/json'}],'url':'{{base_url}}'+path}
    if noauth: req['auth']={'type':'noauth'}
    if payload is not None: req['body']={'mode':'raw','raw':json.dumps(payload,ensure_ascii=False,indent=2),'options':{'raw':{'language':'json'}}}
    return {'name':name,'request':req}
login=request('1. Login (completar clave local)','POST','/auth/login',{'email':'{{email}}','password':'{{password}}'},True)
login['event']=[{'listen':'test','script':{'type':'text/javascript','exec':['if (pm.response.code === 200) { pm.collectionVariables.set("token", pm.response.json().token); }']}}]
collection={'info':{'name':'API Calificaciones Secundaria','schema':'https://schema.getpostman.com/json/collection/v2.1.0/collection.json','description':'Completar password con el archivo privado local. No compartir tokens ni claves. Los IDs vacíos requieren seleccionar un registro de prueba.'},'auth':{'type':'bearer','bearer':[{'key':'token','value':'{{token}}','type':'string'}]},'variable':[{'key':key,'value':value,'type':'string'} for key,value in [('base_url','https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api'),('email','mate@demo.escuela'),('password',''),('token',''),('asignacion_id',''),('inscripcion_id',''),('periodo_id',''),('calificacion_id',''),('version',''),('alumno_id',''),('ciclo_id','')]],'item':[request('Salud','GET','/salud',noauth=True),login,request('2. Mi perfil','GET','/auth/me'),{'name':'Catálogos (visibilidad por rol)','item':[request('Listar '+r,'GET','/'+r) for r in catalogs]},request('Calificaciones de una asignación','GET','/calificaciones?asignacion_id={{asignacion_id}}'),request('Crear calificación','POST','/calificaciones',{'inscripcion_id':'ID_NUMERICO','asignacion_id':'ID_NUMERICO','periodo_id':'ID_NUMERICO','valor':8.5,'observaciones':'Ejemplo'}),request('Editar calificación','PUT','/calificaciones/{{calificacion_id}}',{'valor':9,'version':1}),request('Eliminar calificación (coordinador)','DELETE','/calificaciones/{{calificacion_id}}?version={{version}}'),request('Boleta (coordinador)','GET','/reportes/alumnos/{{alumno_id}}?ciclo_id={{ciclo_id}}'),request('Auditoría (coordinador)','GET','/reportes/auditoria'),request('Cerrar sesión','POST','/auth/logout')]}
# Variables numéricas sin comillas para un cuerpo JSON correcto al completar IDs.
for item in collection['item']:
    if item.get('name')=='Crear calificación':
        item['request']['body']['raw']='{\n  "inscripcion_id": {{inscripcion_id}},\n  "asignacion_id": {{asignacion_id}},\n  "periodo_id": {{periodo_id}},\n  "valor": 8.5,\n  "observaciones": "Ejemplo"\n}'
(ROOT/'docs/postman_collection.json').write_text(json.dumps(collection,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Generadas {len(spec["paths"])} rutas OpenAPI y colección Postman sin secretos.')
