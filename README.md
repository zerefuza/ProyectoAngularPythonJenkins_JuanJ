# Demo CI/CD con Jenkins: Flask + Angular

Tres contenedores simulan tres máquinas:

| Contenedor   | Función                   | Acceso desde tu PC               |
|--------------|---------------------------|----------------------------------|
| jenkins      | Orquestador del pipeline  | http://localhost:8080            |
| srv-python   | API Flask con gunicorn    | http://localhost:8000/api/health |
| srv-angular  | Angular servido por Nginx | http://localhost:8081            |

Nginx (srv-angular) reenvía `/api/` a srv-python, así Angular usa rutas relativas.

## Puesta en marcha

1. Genera las claves SSH: `./scripts/gen-keys.sh`

Ese paso crea un par de claves SSH para que Jenkins pueda desplegar la aplicación en los contenedores srv-python y srv-angular:

- La clave pública (keys/id_ed25519.pub) se copia a los servidores (Angular y Python) y permite autorizar el acceso de Jenkins.

- La clave privada (keys/id_ed25519) se pega después en Jenkins como credencial ssh-deploy. 

2. Arranca todo: `docker compose up -d --build`

3. Contraseña inicial del administrador de Jenkins: `docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword`.

4. Entra en la interfaz web de Jenkins y continúa el asistente (instalar los plugins sugeridos).

## Desarrollo local

```bash
# Backend
cd backend && python3 -m venv venv && . venv/bin/activate
pip install -r requirements.txt pytest flake8
pytest && python app.py            # http://localhost:5000

# Frontend (en otra terminal; usa proxy.conf.json hacia :5000)
cd frontend && npm install
npm start                          # http://localhost:4200
npm test
```

Tras el primer `npm install`, haz commit de `package-lock.json` y cambia `npm install` por `npm ci` en el Jenkinsfile.

## Comandos útiles

```bash
docker compose logs -f srv-python
docker exec -it srv-python supervisorctl status
ssh -i keys/id_ed25519 -p 2221 deploy@localhost   # entrar al servidor Python
docker compose down -v                            # borra todo, incluido Jenkins
```
