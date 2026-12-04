# MiauShop en AWS: arquitectura de referencia en alta disponibilidad

Proyecto transversal del máster (UNIR, Administración de Sistemas, Actividad 3). MiauShop es una tienda de artículos para gatos con tres capas: frontend estático servido por nginx, API REST en Python (Flask) y base de datos MySQL en RDS.

## Arquitectura

```
Internet ──> ALB público (2 zonas) ──> ASG frontend (nginx, subredes privadas web-a / web-b)
                                           │  /api/
                                           ▼
                                    ALB interno (2 zonas) ──> ASG backend (Flask, subredes privadas app-a / app-b)
                                                                   │
                                                                   ▼
                                                  RDS MySQL Multi-AZ (principal + standby, subredes db-a / db-b)
```

- VPC `10.30.0.0/16` con 8 subredes en `us-east-1a` y `us-east-1b`. Solo el ALB público está en subredes públicas.
- Un NAT Gateway por zona para la salida a Internet de las instancias privadas.
- Grupos de seguridad encadenados: cada capa solo acepta tráfico de la anterior.
- Los datos de conexión a la base de datos están en el Parameter Store de SSM (la contraseña como `SecureString`).

## Estructura

| Carpeta | Contenido |
|---|---|
| `frontend/` | Página web (lo que despliega el pipeline) |
| `backend/` | API Flask y esquema de la base de datos |
| `infra/` | Scripts de AWS CLI que crean y destruyen la infraestructura |
| `.github/workflows/frontend.yml` | Pipeline de CI/CD del frontend |

## Despliegue de la infraestructura

Con las credenciales del Learner Lab en `~/.aws/credentials`, desde Git Bash:

```bash
bash infra/01_red.sh      # VPC, subredes, IGW, NAT, rutas y grupos de seguridad
bash infra/02_rds.sh      # RDS Multi-AZ y parámetros en SSM
bash infra/03_s3.sh       # bucket de artefactos con el código
bash infra/04_alb.sh      # balanceadores y target groups
bash infra/05_asg.sh      # plantillas de lanzamiento y grupos de autoescalado
bash infra/06_github.sh   # variables y secretos del repositorio
bash infra/99_destruir.sh # borra todo
```

## Pipeline del frontend

Cada `push` a `main` que cambie `frontend/` ejecuta:

1. **Validar y empaquetar**: valida el HTML con HTMLHint y genera `version.json` con el commit.
2. **Desplegar en AWS**: sube el paquete al bucket S3, actualiza las instancias en servicio del grupo de autoescalado con SSM Run Command y comprueba a través del ALB que se sirve la nueva versión.

Las instancias nuevas que cree el autoescalado descargan del mismo bucket la última versión al arrancar.

Las credenciales del Learner Lab caducan cada sesión, así que antes de lanzar el pipeline hay que actualizar los secretos con `infra/06_github.sh`.
