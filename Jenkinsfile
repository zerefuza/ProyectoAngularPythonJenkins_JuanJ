// Función auxiliar para detectar si la rama actual es main
def esMain() {
    def rama = env.BRANCH_NAME ?: env.GIT_BRANCH ?: ''
    return rama in ['main', 'origin/main'] // Devuelve true solo si la rama coincide con main o origin/main
}

pipeline { // Inicio del pipeline
    agent any // Puede ejecutarse en cualquier agente/nodo disponible

    // Definición de parámetros del job --E2-p1--
    parameters {
        choice( //El tipo del paremetro. tipo choice que permite elegir entre varios valores 
            name: 'ENTORNO', //nombre del parametro 
            choices: ['desarrollo', 'producción'], //posibles valores
            description: 'Selecciona el entorno de despliegue' 
        )
        booleanParam( //El tipo del paremetro. tipo booleanParam solo puede ser TRUE o FALSE
            name: 'EJECUTAR_TEST', 
            defaultValue: true, //valor por defecto TRUE
            description: 'Marca esta casilla para ejecutar los tests'
        )
    }

    environment { // Variables de entorno disponibles en todo el pipeline
        PY_HOST  = 'deploy@srv-python' // Usuario y host SSH del servidor de backend
        WEB_HOST = 'deploy@srv-angular' // Usuario y host SSH del servidor de frontend
        PY_DIR   = '/opt/miapp-backend' // Directorio destino del backend en el servidor
        WEB_DIR  = '/var/www/miapp' // Directorio destino del frontend en el servidor --E1-p1--
        SSH_OPTS = '-o StrictHostKeyChecking=no' // Evita pedir confirmación manual de huella SSH
    }

    stages { // Conjunto de etapas del pipeline
        stage('Checkout') { // Etapa para obtener el código fuente
            steps { checkout scm } // Descarga el repositorio configurado en el job
        }

        // Mostrar los valores de los parametros en los logs --E2-p2--
        stage('Mostrar Parámetros') {
            steps {
                echo "Entorno seleccionado: ${params.ENTORNO}"
                echo "¿Ejecutar tests?: ${params.EJECUTAR_TEST}"
            }
        }

        stage('Backend: dependencias') { // Prepara el entorno de Python y sus librerías
            steps {
                dir('backend') { // Entra en la carpeta backend
                // Ejecuta un bloque de comandos de terminal (shell)
                    sh ''' 
                      set -eu # Detiene el script inmediatamente si hay un error (-e) o variable no definida (-u)
                      pwd
                      python3 -m venv venv # Crea un entorno virtual llamado venv
                      . venv/bin/activate # Activa el entorno virtual en la sesión del shell
                      pip install -q -r requirements.txt pytest flake8 # Instala dependencias de la app (requirements.txt que tiene gracias al dockerfile), pytest y flake8
                    '''
                }
            }
        }

        stage('Backend: lint') { // Revisa calidad y estilo del código Python
            steps {
                dir('backend') { 
                    sh '''
                      set -eu 
                      . venv/bin/activate 
                      flake8 app.py tests --max-line-length=120 # Ejecuta flake8 con límite de 120 caracteres por línea (flake es un validador de codigo python, devuelve un error si encuentra alguna parte de codigo no valida para las normas de python)
                    '''
                }
            }
        }

        stage('Backend: tests') { // Ejecuta los tests unitarios de integración del backend
            when { //Ejecuta solo si el parametro EJECUTAR_TEST esta en TRUE. --E2-p3--
                expression { return params.EJECUTAR_TEST }
            }
            steps {
                dir('backend') { 
                    sh '''
                      set -eu
                      . venv/bin/activate
                      pytest --junitxml=report.xml # Corre pytest y guarda resultados en XML formato JUnit
                    '''
                }
            }
            post { always { junit 'backend/report.xml' } } // Publica siempre el informe JUnit en Jenkins (pase o falle el test)
        }

        stage('Frontend: dependencias') { // Instala las dependencias de Angular
            steps {
                dir('frontend') { // Trabaja dentro de frontend
                    sh '''
                      set -eu
                      npm install --no-audit --no-fund # Instala paquetes npm sin auditoría ni mensajes de financiación
                    '''
                }
            }
        }

        stage('Frontend: tests') { // Ejecuta los tests del frontend
            when { //Ejecuta solo si el parametro EJECUTAR_TEST esta en TRUE. --E2-p3--
                expression { return params.EJECUTAR_TEST }
            }
            steps {
                dir('frontend') {
                    sh '''
                      set -eu
                      npx ng test --watch=false --browsers=ChromeHeadlessCI # Lanza pruebas de Angular una vez en Chrome sin interfaz gráfica
                    '''
                }
            }
        }

        stage('Frontend: build') { // Compila el frontend para producción
            steps {
                dir('frontend') {
                    sh '''
                      set -eu
                      npx ng build --configuration production # Genera los archivos optimizados de producción en dist/
                    '''
                }
            }
        }

        stage('Deploy backend') { // Despliega el backend al servidor remoto
            when { expression { esMain() } } // Solo se ejecuta si esMain() devuelve true
            steps {
                sshagent(['ssh-deploy']) { // Carga la credencial SSH 'ssh-deploy' en el agente SSH
                    sh '''
                      set -eu # Falla si algún comando devuelve error o si hay variables sin definir

                      echo "[Deploy backend] Sincronizando archivos..." # Mensaje de progreso
                      rsync -az --delete \
                        --itemize-changes \
                        --exclude venv --exclude tests --exclude __pycache__ --exclude pytest.ini --exclude report.xml \
                        -e "ssh $SSH_OPTS" backend/ "$PY_HOST:$PY_DIR/" # Sincroniza la carpeta backend/ desde el contenedor backer hasya la carpeta destino. estas son variables que se definen al principio

                      echo "[Deploy backend] Instalando dependencias y reiniciando el servicio..." # Mensaje de progreso
                      ssh $SSH_OPTS "$PY_HOST" "
                        set -eu
                        cd '$PY_DIR' # Se cambia al directorio de backed del destino, utiliza variable definida al principio
                        python3 -m venv venv # Crea un entorno virtual aislado llamado 'venv' para instalar las dependencias del proyecto sin afectar al Python del sistema
                        . venv/bin/activate
                        pip install -r requirements.txt
                        (sudo supervisorctl restart miapp-backend || sudo supervisorctl start miapp-backend)
                      " # Ejecuta instalación y reinicio del servicio en el servidor remoto

                      echo "[Deploy backend] Despliegue terminado." # Confirma fin del despliegue del backend
                    '''
                }
            }
        }

        stage('Deploy frontend') { // Despliega los archivos estáticos compilados de Angular
            when { expression { esMain() } } // Solo se ejecuta en rama main
            steps {
                sshagent(['ssh-deploy']) { // Usa la misma credencial SSH para conectar a srv-angular
                    sh '''
                      set -eu
                      rsync -az --delete -e "ssh $SSH_OPTS" \
                        frontend/dist/tareas/browser/ "$WEB_HOST:$WEB_DIR/" # Sincroniza la build de Angular al servidor web utilizando las varibales definidas al principio. --E1-p2--
                    '''
                }
            }
        }

        stage('Smoke test') { // Pruebas rápidas de humo tras el despliegue
            when {
                expression { esMain() } // Solo se ejecuta en rama main
                expression { return params.EJECUTAR_TEST } //Ejecuta solo si el parametro EJECUTAR_TEST esta en TRUE. --E2-p3--
            } 
            steps {
                sh '''
                  set -eu
                  curl -f --retry 10 --retry-delay 2 --retry-connrefused http://srv-python:8000/api/health # Comprueba salud del backend
                  curl -f --retry 5  --retry-delay 2 http://srv-angular/ # Comprueba que el frontend responde con HTTP correcto
                  curl -f --retry 5  --retry-delay 2 http://srv-angular/api/tareas # Comprueba el endpoint de tareas
                '''
            }
        }

        stage('Mostrar Info del Build') { //muestra las variables BUILD_NUMBER y JOB_NAME --E1-p3--
            steps {
                echo '---Mostrando variables del jenkins---'
                echo "Número de Build: ${env.BUILD_NUMBER}"
                echo "Nombre del Job: ${env.JOB_NAME}"
            }
        }

        stage('Verificar despliegue') { // Etapa final para comprobar que los servicios están activos y respondiendo tras el despliegue
            steps {
                echo 'Iniciando verificación automática de los servicios...'
                // Reintenta porque el servicio puede tardar unos segundos en arrancar
                // 1. Comprobar que el backend (Python) responde directamente
                retry(5) { // Si el comando interno falla, Jenkins lo reintenta un máximo de 5 veces antes de marcar error
                    sh 'sleep 3 && curl -fsS http://srv-python:8000/api/health' // Espera 3s y consulta el estado del backend
                }
                // 2. Comprobar que Nginx sirve el frontend (Angular)
                retry(5) {
                    sh 'sleep 3 && curl -fsS http://srv-angular/api/tareas'
                }
            }
        }
    }


    post { // Acciones al finalizar todo el pipeline
        success { echo 'Despliegue correcto' } // Mensaje si todas las etapas terminan bien
        failure { echo 'El pipeline ha fallado' } // Mensaje si ocurre algún fallo
    }


}