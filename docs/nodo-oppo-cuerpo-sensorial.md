# El cuerpo de Remi: nodo sensorial OPPO + mente en la LAN

> "Una expresión corporal de un modelo de IA": el teléfono no es la pantalla de un
> chatbot, es el **cuerpo** que siente; el modelo es la **mente** que acompaña.

Este documento consolida el trabajo de habilitación de un nodo Android reciclado
como cuerpo sensorial de Remi, en un contexto educativo solidario (escuela
especial, infancias con trastornos de la comunicación). Está pensado para que
otra persona o agente pueda retomarlo sin repetir nuestros errores.

Última actualización: 2026-12-08.

---

## 0. Un poco de historia

Esta repo es anterior a la versión actual del proyecto. Hubo una primera versión
del algoritmo de Remi que fue víctima de un ataque para robar el código y quedó
truncada: el trabajo se cortó ahí.

Lo que sigue es la continuación de esa misma materia en otro momento: un nodo
físico, medido y documentado, que retoma el hilo desde la evidencia y no desde
la memoria de lo perdido. No documentamos el incidente para señalarlo, sino
porque es parte de la historia: quien retome esto debe saber que hubo un corte
y que lo que está aquí se reconstruyó midiendo cada paso.

---

## 1. La idea

Remi no es una app: es un organismo distribuido.

| Rol | Dónde vive | Qué hace |
|---|---|---|
| **Cuerpo** | Nodo Android (OPPO CPH2783, MT6835, arm64, Android 16) | Captura sensores (acelerómetro, giroscopio virtual, vector de rotación, gravedad, aceleración lineal), escucha, muestra estímulos y responde localmente |
| **Mente** | Equipo headless de la LAN (`Ollama`: modelos coder + embed) expuesto por esta API FastAPI | Razonamiento, generación y embeddings de mayor capacidad |
| **Soberanía** | El propio cuerpo | Un modelo pequeño local (Qwen2.5-1.5B Q4_K_M) permite seguir funcionando si la red o la mente no están disponibles |

La clave del diseño: el nodo es **independiente y soberano** (siente, decide y
responde solo) y a la vez **interface** de una red mayor. Si la LAN está activa,
delega; si no, no se apaga.

---

## 2. Hardware y entorno

- Dispositivo: OPPO CPH2783 (MediaTek MT6835), `arm64-v8a`, Android 16 (SDK 36).
- RAM: ~3,6 GB (clave para todas las decisiones de memoria de este documento).
- Almacenamiento: amplio (decenas de GB libres).
- Sin root. ADB por USB + Termux (`com.termux`, `com.termux.api`, `com.termux.boot`).
- Termux y Termux:Boot exentos de optimización de batería (whitelist de Doze).
- Red: WiFi de la LAN + Tailscale para acceso remoto. El 4G de la operadora no
  es necesario.

---

## 3. Arquitectura

```
sensores (termux-sensor)
   └─ remi-capture.sh  ──►  /sdcard/Download/remi-sensors.jsonl   (rotación 50 MB)
                                   │
                                   ▼
                       remi-interaction.py  (parser incremental)
                                   │  solo el evento más reciente, máx. 1 cada 8 s
                                   ▼
                    ┌──────────────────────────────┐
                    │ inferencia (router LAN/local)│
                    └──────────────┬───────────────┘
                                   │
              ┌────────────────────┴────────────────────┐
              ▼                                         ▼
  llama-server local 127.0.0.1:8080          Remi-ai en LAN (FastAPI/Ollama)
  Qwen2.5-1.5B Q4_K_M                        /infer · /chat · /embed
  (soberanía si no hay red)                  (mente de mayor capacidad)
              └────────────────────┬────────────────────┘
                                   ▼
                        ~/remi/responses.jsonl
                  {"ts", "latency_ms", "event", "resp"}
```

Persistencia al arranque con Termux:Boot (`~/.termux/boot/`), en este orden:

1. `10-remi-ssh.sh`     → `sshd` + wake-lock
2. `20-remi-ai.sh`      → `llama-server` + loop de interacción
3. `30-remi-capture.sh` → captura infinita de sensores (siempre al final)

---

## 4. Despliegue reproducible

Punto de intercambio: `/sdcard/Download/` del teléfono. Todo script que deba
ejecutarse *dentro* de Termux se deja ahí y se lanza con `sh`, porque desde ADB
no se puede entrar al home privado de Termux (`run-as` no es posible: la app no
es debuggable).

```sh
# 0) Host con ADB autorizado
adb devices

# 1) Habilitar SSH dentro de Termux (script en /sdcard/Download/enable-ssh.sh)
sh /sdcard/Download/enable-ssh.sh

# 2) Desde el host: acceder por USB o por red
adb forward tcp:8022 tcp:8022
ssh -p 8022 -i <clave> <usuario_termux>@127.0.0.1
# o, con Tailscale:  ssh -p 8022 <usuario_termux>@<IP_TAILSCALE>

# 3) Toolchain en Termux (openblas, no libomp: no existe en los repos)
pkg install -y python cmake clang make git wget libopenblas blas-openblas \
               openssl python-numpy jq

# 4) Compilar llama.cpp (2 hilos: el MT6835 tiene poca RAM disponible)
git clone --depth 1 https://github.com/ggml-org/llama.cpp
cd llama.cpp
cmake -B build -DCMAKE_BUILD_TYPE=Release -DGGML_OPENMP=OFF \
      -DGGML_BLAS=ON -DGGML_BLAS_VENDOR=OpenBLAS -DLLAMA_CURL=OFF
cmake --build build -j2 --target llama-cli llama-server

# 5) Modelo
wget -c https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf -O ~/model.gguf

# 6) Loop de interacción (script: /sdcard/Download/remi-interaction.py)
cp /sdcard/Download/remi-interaction.py ~/remi/ && chmod +x ~/remi/remi-interaction.py

# 7) Persistencia (Termux:Boot)
#    copiar remi-ssh.sh / remi-ai.sh / remi-capture.sh a ~/.termux/boot/ con
#    prefijos numéricos según el orden de la sección 3.
```

---

## 5. Métricas medidas en el nodo

| Métrica | Valor |
|---|---|
| Generación (Qwen2.5-1.5B Q4_K_M, 2 hilos) | **11,8 tok/s** (media de 3 corridas) |
| Generación con 4 hilos | 10,3 tok/s |
| Generación con 6 hilos | 10,5 tok/s |
| Procesamiento de prompt (2 hilos) | ~35 tok/s |
| Latencia extremo a extremo del loop (p50) | **3,4 s** |
| Latencia p95 / máximo observado | 5,0 s / 24,2 s |
| Estado térmico antes / después del tuning | **3 (SEVERE) / 0 (NONE)** |
| Memoria disponible antes / después | 841 MB / 1.162 MB |

---

## 6. Lecciones de ingeniería (la parte difícil)

### 6.1 El log de sensores no es JSONL
`termux-sensor` imprime bloques JSON **indentados y concatenados**. `tail -n 1`
devuelve literalmente `}`. Hay que parsear con un decodificador incremental
(`json.JSONDecoder().raw_decode`) sobre el buffer, guardando el offset en bytes
y reiniciando si cambia el inodo (rotación).

### 6.2 El contexto por defecto mata la app
Cargar el modelo con el contexto por defecto del GGUF reserva un KV enorme. En
3,6 GB de RAM Android mató el proceso Termux entero (`am_proc_died`). Solución:
`-c 256`/`-c 512` explícitos. Con eso el server convive con el resto del sistema.

### 6.3 big.LITTLE: menos hilos es más
El MT6835 tiene 2 núcleos grandes (A78) + 6 pequeños (A55). Repartir hilos a los
pequeños no acelera la generación y calienta: 2 hilos fue lo más rápido. Es
consistente con la literatura sobre `llama.cpp` en teléfonos.

### 6.4 Térmica
La inferencia sostenida cada 4 s llevó el estado térmico Android a SEVERE. Con
2 hilos y un intervalo de 8 s volvió a NONE. En un dispositivo que va a estar
horas funcionando, esto importa más que el tok/s.

### 6.5 Termux:Boot ejecuta los scripts en secuencia
Un script con bucle infinito (captura) bloquea a todos los que van después
alfabéticamente. Por eso los prefijos numéricos y la captura al final.

### 6.6 lmkd y `oom_score_adj`
Termux en segundo plano corre con `oom_score_adj=200` (bucket de servicio): es
matable bajo presión de memoria. Sin root no se cambia; se mitiga liberando RAM y
evitando saturar CPU. Deshabilitar apps de usuario es seguro; tocar `GMS`,
launcher o servicios `com.oplus.*` no lo es.

### 6.7 Bloqueo de pantalla de la operadora
La app de bloqueo preinstalada por la operadora se neutraliza con
`pm suspend --user 0 <paquete>` (persiste tras reboot, sin root, reversible con
`pm unsuspend`). No se desinstala ni se tocan sus permisos.

### 6.8 Lo que no se puede forzar desde ADB
`pm grant` de permisos runtime (`SecurityException`), `run-as com.termux`
(no debuggable) y `RUN_COMMAND` de Termux (permiso dangerous). No reintentar a
ciegas: la ruta correcta es configuración manual una vez o scripts dentro de
Termux.

---

## 7. Privacidad y seguridad

- Este documento **no** incluye seriales del dispositivo, claves, usuarios ni
  direcciones IP reales; usa marcadores como `<IP_LAN>`.
- El acceso remoto usa clave SSH (nunca contraseña en texto plano).
- Los logs de sensores son datos de menores en contexto terapéutico: deben
  tratarse como datos sensibles, con consentimiento y retención mínima.

---

## 8. Próximos pasos

1. ~~Router de inferencia~~ → implementado: consulta `/health` de `Remi-ai`
   (cacheado 60 s) y usa `/infer` si responde; si no, cae al `llama-server`
   local. Cada registro de `responses.jsonl` guarda `engine` (`lan`/`local`)
   junto a `latency_ms`. Configurable con `REMI_LAN_URL`, `REMI_LAN_MODEL` y
   `REMI_LAN_TTL`.
2. Voz: STT/TTS en el nodo (el micrófono ya está habilitado en Termux:API).
3. Publicar los scripts del nodo (`remi-capture.sh`, `remi-interaction.py`,
   scripts de boot) en un directorio del repo para que otras comunidades los
   reutilicen en hardware reciclado.
4. Panel de observabilidad mínimo: latencia, temperatura y memoria en el JSONL.

---

## 9. Para la comunidad

Esto es hardware obsoleto convertido en cuerpo de una IA, en una escuela
especial. No hace falta root, ni 4G, ni un teléfono nuevo: hace falta entender
el sistema, medir y no rendirse cuando Android mata el proceso.

Si contribuyes: respeta las restricciones conocidas (sección 6.8), no reintentes
comandos bloqueados y documento cada medición con su contexto.

Créditos: proyecto [Remi-ai](https://github.com/Lokituxedo/Remi-ai) de
[Lokituxedo](https://github.com/Lokituxedo) y la comunidad educativa solidaria.
