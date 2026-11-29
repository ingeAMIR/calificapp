"""Verifica que solo los archivos autorizados del proyecto se preparen para Git."""
import pathlib
import subprocess

root=pathlib.Path(__file__).resolve().parents[1]
files=subprocess.check_output(['git','-C',str(root),'ls-files','-z']).decode().split('\0')
files=[name for name in files if name]
secrets=[]
for config in (root/'.local').glob('*.properties'):
    for line in config.read_text().splitlines():
        if '=' in line:
            key,value=line.split('=',1)
            if ('PASSWORD' in key or 'TOKEN' in key) and len(value)>=8:
                secrets.append(value.encode())
for name in files:
    if any(part in {'.local','.env','build','dist','private'} for part in pathlib.PurePosixPath(name).parts):
        raise RuntimeError('Archivo privado preparado para Git: '+name)
    data=(root/name).read_bytes()
    if any(value in data for value in secrets):
        raise RuntimeError('Se encontró un secreto local en: '+name)
print(f'Paquete revisado: {len(files)} archivos; sin configuración privada ni claves locales.')
