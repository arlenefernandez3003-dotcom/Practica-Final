# Laboratorio L3 — Sucursales con OSPF autenticado y ACL

### Arlene Fernández Herrera · Matrícula: 2025-0730

**ITLA**

---

## 🎥 Video Demostrativo

**[▶ Ver video de demostración](https://youtu.be/REEMPLAZAR-CON-TU-ID)**

---

## 📋 Tabla de Contenido

1. [Propósito del laboratorio](#1-propósito-del-laboratorio)
2. [Topología y direccionamiento](#2-topología-y-direccionamiento)
3. [Implementación](#3-implementación)
   - [3.1 Direccionamiento y conectividad base](#31-direccionamiento-y-conectividad-base)
   - [3.2 Router-on-a-stick, DHCP y VLAN nativa](#32-router-on-a-stick-dhcp-y-vlan-nativa)
   - [3.3 OSPF con autenticación cifrada](#33-ospf-con-autenticación-cifrada)
   - [3.4 ACL extendidas](#34-acl-extendidas)
   - [3.5 Gestión protegida por SSH](#35-gestión-protegida-por-ssh)
4. [Estructura del repositorio](#4-estructura-del-repositorio)

---

## 1. Propósito del laboratorio

La sede principal tiene dos departamentos, **Ventas (VLAN 10)** y **TI (VLAN 20)**, que deben alcanzar un servidor ubicado en la LAN de una sucursal. Los dos sitios se unen con dos routers que intercambian rutas por **OSPF con autenticación cifrada (MD5)**, y el acceso al servidor y a los equipos de red se controla con ACL:

* **Router-on-a-stick** en R1 para las VLAN 10 y 20, con **DHCP por VLAN** y la **VLAN 99 como nativa** (distinta de la 1).
* **OSPF área 0** entre R1 y R2 con autenticación MD5 e interfaces LAN pasivas. Una clave incorrecta rompe la adyacencia.
* **ACL extendidas:** la VLAN 10 llega al servidor solo por HTTPS; la VLAN 20, solo por SSH; las VLAN 10 y 20 no se comunican entre sí.
* **Gestión protegida:** los dos routers y el switch se administran únicamente por SSH desde la VLAN 20 (`access-class`).

---

## 2. Topología y direccionamiento

> Las redes salen de `10.7.30.0/24` (matrícula 0730) y se reparten con **VLSM**. Los gateways usan la segunda IP utilizable de cada red.

### 2.1 Diagrama de topología

```
Laboratorio L3 · Arlene Fernández Herrera · 2025-0730

      SEDE PRINCIPAL                                            SUCURSAL
      ┌──────────────────────────┐                              ┌──────────────────────────┐
      │      R1-Arlene-0730      │                              │      R2-Arlene-0730      │
      │ Et0/0.10 · 10.7.30.2/26  │                              │     OSPF 1 · área 0      │
      │ Et0/0.20 · 10.7.30.66/26 │        10.7.30.128/30        │  Et0/1 · 10.7.30.138/29  │
      │  Et0/1 · 10.7.30.129/30  ├──────────────────────────────┤  Et0/0 · 10.7.30.130/30  │
      └─────────────┬────────────┘         OSPF con MD5         └─────────────┬────────────┘
                    │ Et0/0 ⇄ e0/0 · trunk 802.1Q                             │
                    │ VLAN 10 y 20 · nativa 99                                │
                    │                                                         │
      ┌─────────────┴────────────┐                                            │
      │     SW1-Arlene-0730      │                                            │
      │  Vlan20 · 10.7.30.67/26  │                                            │ 10.7.30.136/29
      └──────────────────────────┘                                            │
                /       \                                                     │
e0/1 · VLAN 10 /         \ e0/2 · VLAN 20                                     │
              /           \                                                   │
             /             \                                                  │
            /               \                                                 │
   ┌───────┴──────┐  ┌───────┴──────┐                          ┌──────────────┴─────────────┐
   │    PC-V10    │  │    PC-V20    │                          │ Servidor · 10.7.30.139/29  │
   └──────────────┘  └──────────────┘                          └────────────────────────────┘
```

![Topología en PNETLab con nombre y matrícula](images/01_topologia.png)

### 2.2 Redes y VLSM sobre `10.7.30.0/24`

| Red | Dirección | Gateway | Hosts utilizables | Uso |
|---|---|---|---|---|
| VLAN 10 · Ventas | 10.7.30.0/26 | 10.7.30.2 | .1 – .62 | PC-V10 por DHCP (.7 – .62) |
| VLAN 20 · TI | 10.7.30.64/26 | 10.7.30.66 | .65 – .126 | PC-V20 por DHCP (.71 – .126) y gestión del switch (.67) |
| Enlace R1–R2 | 10.7.30.128/30 | — | .129 – .130 | Enlace punto a punto con OSPF |
| LAN del servidor | 10.7.30.136/29 | 10.7.30.138 | .137 – .142 | Servidor (.139) |
| Libre | 10.7.30.132 – .135 y 10.7.30.144 – .255 | — | — | Sin uso |

### 2.3 Tabla de direccionamiento

| Equipo | Interfaz | Dirección IP | Máscara | Conectado a |
|---|---|---|---|---|
| **R1-Arlene-0730** | Et0/0 | — | — | Trunk hacia SW1 `e0/0` |
| | Et0/0.10 | 10.7.30.2 | 255.255.255.192 | VLAN 10 |
| | Et0/0.20 | 10.7.30.66 | 255.255.255.192 | VLAN 20 |
| | Et0/0.99 | — | — | VLAN nativa |
| | Et0/1 | 10.7.30.129 | 255.255.255.252 | R2 `Et0/0` |
| **R2-Arlene-0730** | Et0/0 | 10.7.30.130 | 255.255.255.252 | R1 `Et0/1` |
| | Et0/1 | 10.7.30.138 | 255.255.255.248 | Servidor |
| **SW1-Arlene-0730** | e0/0 | — | — | Trunk hacia R1 `Et0/0` |
| | e0/1 | — | — | PC-V10 (acceso VLAN 10) |
| | e0/2 | — | — | PC-V20 (acceso VLAN 20) |
| | Vlan20 | 10.7.30.67 | 255.255.255.192 | Gestión (gateway 10.7.30.66) |
| **PC-V10** | ens33 | DHCP (10.7.30.7) | 255.255.255.192 | SW1 `e0/1` |
| **PC-V20** | ens33 | DHCP (10.7.30.71) | 255.255.255.192 | SW1 `e0/2` |
| **Servidor** | ens33 | 10.7.30.139 | 255.255.255.248 | R2 `Et0/1` (gateway 10.7.30.138) |

### 2.4 Credenciales de laboratorio

| Elemento | Usuario | Contraseña |
|---|---|---|
| SSH de R1, R2 y SW1 | `admin` | `Lab12345` |
| `enable secret` de R1, R2 y SW1 | — | `Lab12345` |
| Servidor (SSH) | `admin` | `Lab12345` |
| Clave OSPF (MD5, key-id 1) | — | `Ospf0730` |

---

## 3. Implementación

Los equipos son dos routers Cisco IOL, un switch Cisco IOL L2 y tres VMs Ubuntu de VMware (PC-V10, PC-V20 y el servidor) conectadas a PNETLab con nodos Cloud. Los archivos completos de cada equipo están en [`configs/`](configs/).

### 3.1 Direccionamiento y conectividad base

**Hostname, seguridad básica y enlaces entre routers.** En R1:

```
enable
configure terminal
hostname R1-Arlene-0730
no ip domain-lookup
service password-encryption
enable secret Lab12345
interface Ethernet0/1
 description Enlace hacia R2-Arlene-0730
 ip address 10.7.30.129 255.255.255.252
 no shutdown
end
write memory
```

En R2:

```
enable
configure terminal
hostname R2-Arlene-0730
no ip domain-lookup
service password-encryption
enable secret Lab12345
interface Ethernet0/0
 description Enlace hacia R1-Arlene-0730
 ip address 10.7.30.130 255.255.255.252
 no shutdown
interface Ethernet0/1
 description LAN del servidor
 ip address 10.7.30.138 255.255.255.248
 ip tcp adjust-mss 1420
 no shutdown
end
write memory
```

> El `ip tcp adjust-mss 1420` es un ajuste del entorno PNETLab y VMware: los paquetes de 1500 bytes no atraviesan completos los nodos Cloud, y limitar el MSS TCP evita que las descargas se congelen. Se aplica en las interfaces que dan hacia las máquinas virtuales (también en las subinterfaces de R1, apartado 3.2).

En SW1:

```
enable
configure terminal
hostname SW1-Arlene-0730
no ip domain-lookup
service password-encryption
enable secret Lab12345
spanning-tree mode rapid-pvst
end
write memory
```

**Servidor.** Direccionamiento estático en `/etc/netplan/50-cloud-init.yaml` (el nombre de la interfaz se consulta con `ip -br link`):

```yaml
network:
  version: 2
  ethernets:
    ens33:
      addresses: [10.7.30.139/29]
      routes:
        - to: default
          via: 10.7.30.138
```

```
sudo netplan apply
```

**Verificación:**

| Equipo | Comando | Resultado esperado |
|---|---|---|
| R1 | `show ip interface brief` | `Ethernet0/1` con `10.7.30.129` en `up/up` |
| R2 | `show ip interface brief` | `Ethernet0/0` con `10.7.30.130` y `Ethernet0/1` con `10.7.30.138` en `up/up` |
| R1 | `ping 10.7.30.130` | Éxito (5/5) |
| R2 | `ping 10.7.30.139` | Éxito (5/5) hacia el servidor |

Los *prompts* de los equipos muestran el nombre y la matrícula en el hostname.

![Conectividad base: hostnames, interfaces y pings entre R1, R2 y el servidor](images/02_conectividad_base.png)

---

### 3.2 Router-on-a-stick, DHCP y VLAN nativa

**SW1: VLAN, trunk con VLAN nativa 99 y puertos de acceso:**

```
configure terminal
vlan 10
 name VENTAS
vlan 20
 name TI
vlan 99
 name NATIVA
exit
interface Ethernet0/0
 description Trunk hacia R1-Arlene-0730
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 99
 switchport trunk allowed vlan 10,20,99
 no shutdown
interface Ethernet0/1
 description PC-V10
 switchport mode access
 switchport access vlan 10
 spanning-tree portfast
 no shutdown
interface Ethernet0/2
 description PC-V20
 switchport mode access
 switchport access vlan 20
 spanning-tree portfast
 no shutdown
end
write memory
```

**R1: subinterfaces (router-on-a-stick) y DHCP por VLAN:**

```
configure terminal
interface Ethernet0/0
 description Trunk hacia SW1-Arlene-0730
 no ip address
 no shutdown
interface Ethernet0/0.10
 description VLAN 10 - Ventas
 encapsulation dot1Q 10
 ip address 10.7.30.2 255.255.255.192
 ip tcp adjust-mss 1420
interface Ethernet0/0.20
 description VLAN 20 - TI
 encapsulation dot1Q 20
 ip address 10.7.30.66 255.255.255.192
 ip tcp adjust-mss 1420
interface Ethernet0/0.99
 description VLAN nativa
 encapsulation dot1Q 99 native
exit
ip dhcp excluded-address 10.7.30.1 10.7.30.6
ip dhcp excluded-address 10.7.30.65 10.7.30.70
ip dhcp pool VLAN10
 network 10.7.30.0 255.255.255.192
 default-router 10.7.30.2
ip dhcp pool VLAN20
 network 10.7.30.64 255.255.255.192
 default-router 10.7.30.66
end
write memory
```

> La VLAN nativa 99 se declara en los dos extremos del trunk: `switchport trunk native vlan 99` en SW1 y `encapsulation dot1Q 99 native` en R1. Las direcciones `.1 – .6` y `.65 – .70` quedan fuera del DHCP (la `.67` es la IP de gestión de SW1).

**Verificación en los equipos de red:**

| Equipo | Comando | Resultado esperado |
|---|---|---|
| SW1 | `show vlan brief` | VLAN 10 `VENTAS` con `Et0/1`, VLAN 20 `TI` con `Et0/2` y VLAN 99 `NATIVA` |
| SW1 | `show interfaces trunk` | `Et0/0` en trunk `802.1q`, nativa `99`, VLAN permitidas `10,20,99` |
| R1 | `show ip interface brief` | `Ethernet0/0.10` con `10.7.30.2` y `Ethernet0/0.20` con `10.7.30.66` en `up/up` |
| R1 | `show ip dhcp pool` | Pools `VLAN10` y `VLAN20` con clientes asignados |
| R1 | `show ip dhcp binding` | Una concesión por cada PC |

![SW1: VLAN y trunk con VLAN nativa 99](images/03_switch_vlan_trunk.png)

![R1: subinterfaces del router-on-a-stick](images/04_r1_subinterfaces.png)

![R1: pools DHCP y concesiones](images/05_dhcp_pool_binding.png)

**Verificación en las PCs** (Ubuntu), con el DHCP del router:

```
ip -br addr
ip route
ping -c 3 10.7.30.2
```

En PC-V20 el gateway es `10.7.30.66`:

```
ping -c 3 10.7.30.66
```

![PC-V10 y PC-V20 con IP por DHCP y ping a su gateway](images/06_pcs_dhcp.png)

**Comunicación entre VLAN (demostración inicial, antes de aplicar las ACL):**

| Origen | Comando | Resultado esperado |
|---|---|---|
| PC-V10 | `ping -c 3 10.7.30.71` | Responde PC-V20 |
| PC-V20 | `ping -c 3 10.7.30.7` | Responde PC-V10 |

![Comunicación entre VLAN 10 y VLAN 20](images/07_comunicacion_entre_vlan.png)

---

### 3.3 OSPF con autenticación cifrada

OSPF proceso 1, área 0, autenticación **MD5** en el enlace entre los routers e interfaces LAN pasivas (`passive-interface default` y solo el enlace R1–R2 activo).

**R1:**

```
configure terminal
interface Ethernet0/1
 ip ospf authentication message-digest
 ip ospf message-digest-key 1 md5 Ospf0730
exit
router ospf 1
 router-id 1.1.1.1
 passive-interface default
 no passive-interface Ethernet0/1
 network 10.7.30.0 0.0.0.63 area 0
 network 10.7.30.64 0.0.0.63 area 0
 network 10.7.30.128 0.0.0.3 area 0
end
write memory
```

**R2:**

```
configure terminal
interface Ethernet0/0
 ip ospf authentication message-digest
 ip ospf message-digest-key 1 md5 Ospf0730
exit
router ospf 1
 router-id 2.2.2.2
 passive-interface default
 no passive-interface Ethernet0/0
 network 10.7.30.128 0.0.0.3 area 0
 network 10.7.30.136 0.0.0.7 area 0
end
write memory
```

**Vecinos, rutas, autenticación e interfaces pasivas:**

| Equipo | Comando | Resultado esperado |
|---|---|---|
| R1 y R2 | `show ip ospf neighbor` | Vecino en estado `FULL` (`2.2.2.2` en R1 y `1.1.1.1` en R2) |
| R1 | `show ip route ospf` | Ruta `O` hacia `10.7.30.136/29` por `10.7.30.130` |
| R2 | `show ip route ospf` | Rutas `O` hacia `10.7.30.0/26` y `10.7.30.64/26` por `10.7.30.129` |
| R1 | `show ip ospf interface Ethernet0/1` | `Message digest authentication enabled` con `key id 1` |
| R2 | `show ip ospf interface Ethernet0/0` | `Message digest authentication enabled` con `key id 1` |
| R1 | `show ip protocols` | Interfaces pasivas: `Ethernet0/0`, `Ethernet0/0.10`, `Ethernet0/0.20` y `Ethernet0/0.99` |
| R2 | `show ip protocols` | Interfaz pasiva: `Ethernet0/1` |

![Vecinos OSPF en R1 y R2](images/08_ospf_vecinos.png)

![Rutas OSPF aprendidas en R1 y R2](images/09_ospf_rutas.png)

![Autenticación MD5 e interfaces pasivas](images/10_ospf_autenticacion_pasivas.png)

**Alcance al servidor por las rutas OSPF** (antes de aplicar las ACL):

| Origen | Comando | Resultado esperado |
|---|---|---|
| R1 | `ping 10.7.30.139 source Ethernet0/0.20` | Éxito |
| PC-V10 | `ping -c 3 10.7.30.139` | Responde el servidor |
| PC-V20 | `ping -c 3 10.7.30.139` | Responde el servidor |

![Alcance al servidor desde las dos VLAN a través de OSPF](images/11_alcance_servidor_ospf.png)

**Una clave incorrecta rompe la adyacencia.** En R2 se cambia la clave del enlace:

```
configure terminal
interface Ethernet0/0
 ip ospf message-digest-key 1 md5 ClaveIncorrecta
end
```

Al vencer el *dead interval* (40 segundos), en R1 y R2:

```
show ip ospf neighbor
show ip route ospf
```

La tabla de vecinos queda vacía y desaparecen las rutas `O`. El motivo se ve con:

```
debug ip ospf adj
```

El *debug* muestra que los paquetes recibidos del vecino se descartan por clave de autenticación distinta. Se apaga con `undebug all`.

![Adyacencia rota con la clave incorrecta](images/12_ospf_clave_incorrecta.png)

**Se restaura la clave correcta** en R2:

```
configure terminal
interface Ethernet0/0
 ip ospf message-digest-key 1 md5 Ospf0730
end
```

Pasados unos segundos, `show ip ospf neighbor` vuelve a mostrar el vecino en `FULL` y `show ip route ospf` recupera las rutas.

![Adyacencia restablecida con la clave correcta](images/13_ospf_restaurado.png)

---

### 3.4 ACL extendidas

**Servidor.** Usuario `admin`, Apache con HTTPS (certificado autofirmado) y OpenSSH. Se instala con acceso temporal a Internet, antes de conectarlo al router (script: [`scripts/servidor.sh`](scripts/servidor.sh)):

```
sudo useradd -m -s /bin/bash admin
echo 'admin:Lab12345' | sudo chpasswd
sudo apt update
sudo apt install -y apache2 openssh-server
sudo a2enmod ssl
sudo a2ensite default-ssl
echo '<h1>Servidor L3 - Arlene Fernandez Herrera - 2025-0730</h1>' | sudo tee /var/www/html/index.html
sudo systemctl enable --now apache2 ssh
sudo systemctl reload apache2
```

Verificación en el servidor:

```
ss -tlnp | grep -E ':(22|443)'
```

Deben aparecer los puertos `22` (sshd) y `443` (apache2).

![Servidor con SSH (22) y HTTPS (443) escuchando](images/14_servidor_servicios.png)

**R2: ACL del servidor.** Se aplica en la salida de `Ethernet0/1`, hacia el servidor: la VLAN 10 solo por HTTPS y la VLAN 20 solo por SSH. Lo demás se deniega, y la línea final `deny ip any any` registra los bloqueos en sus contadores.

```
configure terminal
ip access-list extended ACL-SERVIDOR
 permit tcp 10.7.30.0 0.0.0.63 host 10.7.30.139 eq 443
 permit tcp 10.7.30.64 0.0.0.63 host 10.7.30.139 eq 22
 deny ip any any
exit
interface Ethernet0/1
 ip access-group ACL-SERVIDOR out
end
write memory
```

**R1: ACL entre VLAN.** Se aplican en la salida de cada subinterfaz y bloquean el tráfico de una VLAN hacia la otra, después de la demostración inicial del apartado 3.2:

```
configure terminal
ip access-list extended ACL-SALIDA-V10
 deny ip 10.7.30.64 0.0.0.63 10.7.30.0 0.0.0.63
 permit ip any any
ip access-list extended ACL-SALIDA-V20
 deny ip 10.7.30.0 0.0.0.63 10.7.30.64 0.0.0.63
 permit ip any any
interface Ethernet0/0.10
 ip access-group ACL-SALIDA-V10 out
interface Ethernet0/0.20
 ip access-group ACL-SALIDA-V20 out
end
write memory
```

> Las ACL se aplican en la salida para que no afecten al tráfico dirigido a los propios routers (DHCP, OSPF y SSH de gestión), que se controla por separado en el apartado 3.5.

```
show access-lists
show running-config | section ip access-group
```

![ACL configuradas y aplicadas en R1 y R2](images/15_acl_configuracion.png)

**Pruebas desde las PCs:**

| Origen | Comando | Resultado esperado |
|---|---|---|
| PC-V10 | `curl -k -m 5 -I https://10.7.30.139` | Respuesta HTTP del servidor |
| PC-V10 | `ssh -o ConnectTimeout=5 admin@10.7.30.139` | La conexión falla |
| PC-V10 | `ping -c 3 10.7.30.139` | Sin respuesta |
| PC-V20 | `ssh admin@10.7.30.139` | Inicio de sesión en el servidor |
| PC-V20 | `curl -k -m 5 -I https://10.7.30.139` | La conexión falla |
| PC-V20 | `ping -c 3 10.7.30.139` | Sin respuesta |
| PC-V10 | `ping -c 3 10.7.30.71` | Sin respuesta (VLAN 20 bloqueada) |
| PC-V20 | `ping -c 3 10.7.30.7` | Sin respuesta (VLAN 10 bloqueada) |

![VLAN 10: HTTPS permitido; SSH y ping bloqueados](images/16_vlan10_https_permitido.png)

![VLAN 20: SSH permitido; HTTPS y ping bloqueados](images/17_vlan20_ssh_permitido.png)

![VLAN 10 y VLAN 20 sin comunicación entre sí](images/18_vlans_bloqueadas.png)

**Contadores de las ACL** (después de las pruebas anteriores):

```
show access-lists ACL-SERVIDOR
```

En R2, la línea `eq 443` acumula los accesos de la VLAN 10, la línea `eq 22` los de la VLAN 20 y `deny ip any any` los intentos bloqueados.

![Contadores de ACL-SERVIDOR en R2](images/19_acl_contadores_r2.png)

```
show access-lists ACL-SALIDA-V10
show access-lists ACL-SALIDA-V20
```

En R1, la línea `deny` de cada ACL acumula los pings bloqueados entre las VLAN.

![Contadores de ACL-SALIDA-V10 y ACL-SALIDA-V20 en R1](images/20_acl_contadores_r1.png)

---

### 3.5 Gestión protegida por SSH

Los routers y el switch solo aceptan SSH, y solo desde la VLAN 20 (`10.7.30.64/26`), con una ACL estándar aplicada a las líneas VTY (`access-class`). Este bloque se aplica **igual en R1, R2 y SW1**:

```
configure terminal
ip domain-name itla.local
username admin privilege 15 secret Lab12345
crypto key generate rsa modulus 2048
ip ssh version 2
ip access-list standard ACL-SSH-V20
 permit 10.7.30.64 0.0.0.63
 deny any
exit
line vty 0 4
 access-class ACL-SSH-V20 in
 login local
 transport input ssh
 exec-timeout 10 0
end
write memory
```

**SW1** necesita además una IP de gestión en la VLAN 20 y su gateway:

```
configure terminal
interface Vlan20
 description Gestion
 ip address 10.7.30.67 255.255.255.192
 no shutdown
exit
ip default-gateway 10.7.30.66
end
write memory
```

**Pruebas desde las PCs.** IOS ofrece algoritmos SSH antiguos que OpenSSH moderno tiene deshabilitados, así que en las PCs se define un alias que los habilita solo para estas conexiones:

```
alias sshc='ssh -oKexAlgorithms=+diffie-hellman-group14-sha1,diffie-hellman-group1-sha1 -oHostKeyAlgorithms=+ssh-rsa'
```

| Origen | Comando | Resultado esperado |
|---|---|---|
| PC-V20 | `sshc admin@10.7.30.66` | Acceso permitido a R1 |
| PC-V20 | `sshc admin@10.7.30.130` | Acceso permitido a R2 |
| PC-V20 | `sshc admin@10.7.30.67` | Acceso permitido a SW1 |
| PC-V10 | `sshc admin@10.7.30.2` | Conexión rechazada o cerrada por R1 |
| PC-V10 | `sshc admin@10.7.30.130` | Conexión rechazada o cerrada por R2 |
| PC-V10 | `sshc admin@10.7.30.67` | Sin respuesta (el tráfico hacia la VLAN 20 lo bloquea `ACL-SALIDA-V20` en R1) |

![SSH permitido desde la VLAN 20 hacia R1, R2 y SW1](images/21_ssh_vlan20_permitido.png)

![SSH negado desde la VLAN 10](images/22_ssh_vlan10_negado.png)

**Contadores del `access-class`**, en R1 y en R2:

```
show access-lists ACL-SSH-V20
```

La línea `permit` acumula las conexiones de la VLAN 20 y `deny any` los intentos de la VLAN 10.

![Contadores de ACL-SSH-V20: permitidos y negados](images/23_access_class_contadores.png)

---

## 4. Estructura del repositorio

```
/
├── README.md                    ← este documento
├── configs/
│   ├── R1-Arlene-0730.txt       ← router de la sede principal
│   ├── R2-Arlene-0730.txt       ← router de la sucursal
│   └── SW1-Arlene-0730.txt      ← switch de la sede principal
├── images/                      ← capturas numeradas de cada requisito
└── scripts/
    └── servidor.sh              ← servidor: usuario, Apache con HTTPS y SSH
```
