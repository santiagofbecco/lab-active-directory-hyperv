# Laboratorio de Active Directory con Windows Server y Hyper-V

Dominio de Active Directory armado desde cero en máquinas virtuales para practicar la administración de un entorno corporativo de punta a punta, simulando la empresa ficticia **Admiral Tech**.

## Resumen

Un controlador de dominio con Windows Server 2022 y un cliente Windows 10 Pro unido al dominio `lab.local`. El laboratorio incluye servicios de dominio y DNS, una estructura de unidades organizativas (OU) y grupos de seguridad, políticas de grupo (GPO), un servidor de archivos con permisos por grupo y el alta masiva de usuarios con PowerShell. Todo corre en una red virtual aislada, sin contacto con la red de producción.

- **Herramientas:** Hyper-V, Windows Server 2022, Windows 10 Pro, Active Directory, DNS, GPO, PowerShell
- **Escala:** 2 máquinas virtuales, 9 usuarios, 4 departamentos y 4 recursos compartidos

## Objetivo y alcance

El objetivo fue reproducir, a escala reducida, cómo una empresa gestiona identidades, seguridad y recursos compartidos con Active Directory, y automatizar las tareas repetitivas con PowerShell.

**Qué cubre el laboratorio**

- Centralizar las cuentas de usuarios, grupos y equipos en un dominio.
- Aplicar políticas de seguridad con GPO: contraseñas, bloqueo de cuentas, bloqueo por inactividad y restricciones por departamento.
- Administrar carpetas compartidas con permisos por grupo de seguridad y unidades de red asignadas por GPO.
- Dar de alta usuarios en masa desde un archivo CSV.
- Validar todo desde un equipo cliente unido al dominio.


## Arquitectura

Todo corre en un solo equipo físico con Hyper-V. Las dos máquinas virtuales se comunican por un conmutador virtual interno, aislado de la red de la empresa, y pertenecen al dominio `lab.local` (nombre NetBIOS `LAB`).

```mermaid
flowchart TB
    subgraph Host["Equipo físico con Hyper-V"]
        SRV["<b>SRV-DC01</b><br/>Windows Server 2022<br/>AD DS, DNS y servidor de archivos<br/>192.168.50.10"]
        CLI["<b>CLI-01</b><br/>Windows 10 Pro<br/>Unido al dominio lab.local<br/>192.168.50.20"]
        NET(["LabNet · red interna 192.168.50.0/24 · sin salida a Internet"])
        SRV --- NET
        CLI --- NET
    end
```

| Componente | Rol | Sistema | Dirección y recursos |
| --- | --- | --- | --- |
| Equipo físico | Hipervisor Hyper-V | Windows | 16 GB de RAM; máquinas virtuales en `D:\Lab\VMs` |
| `SRV-DC01` | Controlador de dominio, DNS y servidor de archivos | Windows Server 2022 Standard Evaluation, con escritorio | 192.168.50.10; 2 procesadores virtuales; disco de 60 GB |
| `CLI-01` | Estación cliente | Windows 10 Pro | 192.168.50.20; 2 procesadores virtuales; disco de 60 GB |
| `LabNet` | Conmutador virtual interno | | Red 192.168.50.0/24, sin puerta de enlace; el DNS de los equipos es `SRV-DC01` |

## Implementación

El laboratorio se armó en seis etapas:

1. **Hyper-V:** conmutador virtual interno y dos máquinas virtuales de generación 2.
2. **Servidor:** nombre `SRV-DC01`, IP fija, rol AD DS y promoción a controlador del bosque `lab.local` con DNS integrado.
3. **Estructura:** unidades organizativas, usuarios y grupos de seguridad.
4. **Cliente:** `CLI-01` con IP fija, unido al dominio.
5. **Políticas:** GPO a nivel de dominio y por OU.
6. **Recursos compartidos:** carpetas con permisos por grupo y unidades de red asignadas por GPO.

### Estructura de Active Directory

La OU raíz `Admiral Tech` contiene la OU `Users`, y dentro de ella hay una OU por departamento. Las políticas (GPO) siguen a la OU donde está la cuenta; los permisos sobre carpetas se otorgan a grupos de seguridad.

| Departamento | OU | Grupo de seguridad | Usuarios en la OU |
| --- | --- | --- | --- |
| Finanzas | Finance | GG_Finance | jperez, smolina |
| Recursos Humanos | HR | GG_HR | mgomez, ptorres |
| Tecnología | IT | GG_IT | ldiaz, cramirez |
| Ventas | Sales | GG_Sales | alopez, lfernandez, dsuarez |

![Estructura de unidades organizativas](/img/OU.png)

### Políticas de grupo (GPO)

Se configuró una política a nivel de dominio y tres GPO vinculadas a OUs. La política de contraseñas y de bloqueo de cuentas solo se aplica desde el dominio, por eso se define en la Default Domain Policy y no en una OU.

| GPO | Alcance | Configuración |
| --- | --- | --- |
| Default Domain Policy | Todo el dominio | Contraseña de 8 caracteres como mínimo y con complejidad. Bloqueo de la cuenta tras 3 intentos fallidos, durante 5 minutos |
| Restricción de Panel de control | OU Sales | Prohíbe el acceso al Panel de control y a la configuración del equipo |
| Bloqueo por inactividad | Equipos del dominio | Bloquea la sesión tras 600 segundos (10 minutos) sin actividad |
| Users-Network-Drives | OU Users | Asigna unidades de red según el grupo de seguridad del usuario; `Comun` para todos |

![Consola de Administración de directivas de grupo](/img/gpos.png)

### Servidor de archivos y permisos

El servidor `SRV-DC01` comparte cuatro carpetas desde `C:\Shares`. Cada recurso compartido queda abierto a todos en la capa de red, y el control real se hace con permisos NTFS por grupo, con la herencia cortada.

| Recurso compartido | Quién accede | Permiso NTFS |
| --- | --- | --- |
| `Comun` | Domain Users | Modificar |
| `Sales` | GG_Sales | Modificar |
| `RRHH` | GG_HR | Modificar |
| `IT` | GG_IT | Modificar |

En todas las carpetas, `Administrators` y `SYSTEM` tienen control total. Como el acceso depende de los grupos y no de la OU, un usuario ve las unidades de su grupo y `Comun`, y recibe «Acceso denegado» en las demás.

### Validación en el cliente

Desde `CLI-01`, unido al dominio, se comprobó que la red y las políticas funcionan como se configuraron:

- **Red y DNS:** `ipconfig /all` muestra la IP `192.168.50.20`, y `nslookup lab.local` devuelve `192.168.50.10`.
- **Hora:** `w32tm /query /status` confirma que el cliente se sincroniza con el servidor.
- **Políticas aplicadas:** `gpupdate /force` y `gpresult /r` listan las GPO que recibe cada equipo y cada usuario.
- **Restricción por OU:** un usuario de `Sales` no puede abrir el Panel de control, y uno de otra OU sí.
- **Bloqueo de cuenta:** tras 3 contraseñas erróneas, la cuenta queda bloqueada hasta que se desbloquea desde Active Directory.
- **Unidades de red:** cada usuario recibe `Comun` y la unidad de su grupo.


## Automatización con PowerShell

El script [`Alta-Usuarios.ps1`](/scripts/Alta-Usuarios.ps1) lee un archivo CSV, crea cada cuenta en la OU de su departamento y la suma al grupo `GG_<departamento>`. Creó 5 usuarios en una sola ejecución.

El CSV de entrada tiene cuatro columnas y datos ficticios:

```csv
Nombre,Apellido,Usuario,Departamento
Carlos,Ramirez,cramirez,IT
Laura,Fernandez,lfernandez,Sales
Diego,Suarez,dsuarez,Sales
Paula,Torres,ptorres,HR
Sofia,Molina,smolina,Finance
```

**Cómo funciona**

- Recorre el CSV con `Import-Csv` y repite el proceso por cada fila.
- Antes de crear, verifica que el usuario no exista y que exista la OU de destino; si algo falla, lo informa y sigue con la fila siguiente.
- Crea la cuenta con `New-ADUser` y el nombre principal `usuario@lab.local`.
- Pide la contraseña inicial con `Read-Host -AsSecureString`, así no queda escrita en el script.
- Agrega la cuenta al grupo del departamento, y avisa si el grupo no existe (así se detectó que faltaba `GG_Finance`).
- Muestra al final cuántas cuentas creó y cuántas omitió.

**Resultado:** las 5 cuentas quedaron en su OU y en su grupo. Una segunda ejecución omitió las 5 sin duplicar nada (`Creados: 0, Omitidos: 5`).

