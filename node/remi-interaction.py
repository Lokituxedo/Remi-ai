#!/data/data/com.termux/files/usr/bin/python3
"""Remi interaction loop: sensores -> llama-server local -> respuestas JSONL.

- Lee /sdcard/Download/remi-sensors.jsonl de forma incremental (offset + inode).
- El log NO es JSONL: son objetos JSON indentados concatenados -> raw_decode.
- Procesa solo el evento mas reciente (descarta backlog) y limita la frecuencia.
- Habla con llama-server en 127.0.0.1:8080 (modelo cargado una sola vez).
"""
import hashlib
import json
import os
import time
import urllib.request

LOG = "/sdcard/Download/remi-sensors.jsonl"
OUT = os.path.expanduser("~/remi/responses.jsonl")
SERVER = "http://127.0.0.1:8080/v1/chat/completions"
LAN_URL = os.environ.get("REMI_LAN_URL", "").rstrip("/")   # ej: http://192.168.1.50:8000
LAN_MODEL = os.environ.get("REMI_LAN_MODEL", "")           # vacio: usa DEFAULT_MODEL
LAN_TTL = float(os.environ.get("REMI_LAN_TTL", "60"))
MIN_INTERVAL = float(os.environ.get("REMI_MIN_INTERVAL", "4"))
MAX_TOKENS = int(os.environ.get("REMI_MAX_TOKENS", "48"))
CHUNK = 262144
_lan = {"ok": False, "t": 0.0}

SENSOR_KEYS = ("gravity", "linear_acc", "rot_vec", "stk8329_acc", "oem-pseudo-gyro")
SYSTEM = ('Eres Remi, asistente de terapia infantil que lee sensores de movimiento. '
          'Responde SOLO un JSON corto: {"status":"...","action":"..."}')


def summarize(ev):
    parts = []
    for k in SENSOR_KEYS:
        v = ev.get(k, {}).get("values")
        if v:
            parts.append(k + "=" + ",".join("%.2f" % x for x in v[:4]))
    return "; ".join(parts)


def read_events(path, state):
    """Genera objetos JSON completos desde el offset guardado."""
    try:
        st = os.stat(path)
    except FileNotFoundError:
        return
    if state.get("inode") != st.st_ino or st.st_size < state.get("offset", 0):
        state["inode"], state["offset"] = st.st_ino, 0  # rotado o truncado
    if state["offset"] == 0 and st.st_size > CHUNK:
        state["offset"] = st.st_size - CHUNK  # arranque: solo la cola, no el backlog
    if st.st_size <= state.get("offset", 0):
        return
    with open(path, "rb") as f:
        f.seek(state["offset"])
        raw = f.read(CHUNK)
    buf = raw.decode("utf-8", "replace")
    dec = json.JSONDecoder()
    i, n = 0, len(buf)
    while i < n:
        while i < n and buf[i] in " \t\r\n":
            i += 1
        if i >= n:
            break
        try:
            obj, end = dec.raw_decode(buf, i)
        except json.JSONDecodeError:
            nxt = buf.find("\n{", i)  # objeto parcial: saltar al siguiente evento
            if nxt == -1:
                break
            i = nxt + 1
            continue
        i = end
        yield obj
    state["offset"] += len(buf[:i].encode("utf-8"))


def ask_local(prompt):
    body = json.dumps({
        "messages": [
            {"role": "system", "content": SYSTEM},
            {"role": "user", "content": prompt},
        ],
        "max_tokens": MAX_TOKENS,
        "temperature": 0.1,
    }).encode()
    req = urllib.request.Request(SERVER, data=body,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        out = json.load(r)
    return out["choices"][0]["message"]["content"].strip()


def lan_available():
    """Health de Remi-ai en LAN, cacheado LAN_TTL segundos."""
    if not LAN_URL:
        return False
    if time.time() - _lan["t"] < LAN_TTL:
        return _lan["ok"]
    ok = False
    try:
        with urllib.request.urlopen(LAN_URL + "/health", timeout=2) as r:
            ok = r.status == 200
    except Exception:
        ok = False
    _lan.update(ok=ok, t=time.time())
    return ok


def _lan_text(out):
    for k in ("response", "text", "content", "output"):
        if isinstance(out.get(k), str):
            return out[k].strip()
    if isinstance(out.get("message"), dict) and "content" in out["message"]:
        return out["message"]["content"].strip()
    if out.get("choices"):
        return out["choices"][0]["message"]["content"].strip()
    return json.dumps(out)[:200]


def ask_lan(prompt):
    payload = {"prompt": prompt, "system": SYSTEM}
    if LAN_MODEL:
        payload["model"] = LAN_MODEL
    req = urllib.request.Request(LAN_URL + "/infer", data=json.dumps(payload).encode(),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return _lan_text(json.load(r))


def infer(prompt):
    """Devuelve (motor, respuesta, latencia_ms). Prefiere LAN, cae a local."""
    order = ["lan", "local"] if lan_available() else ["local", "lan"]
    errs = []
    for eng in order:
        if eng == "lan" and not LAN_URL:
            continue
        t0 = time.time()
        try:
            resp = ask_lan(prompt) if eng == "lan" else ask_local(prompt)
            return eng, resp, int((time.time() - t0) * 1000)
        except Exception as e:
            errs.append(eng + ": " + str(e))
            _lan.update(ok=False, t=time.time())
    raise RuntimeError("; ".join(errs) or "sin motor de inferencia")


def append(rec):
    with open(OUT, "a") as f:
        f.write(json.dumps(rec, ensure_ascii=False) + "\n")


def main():
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    state, last_hash, last_t = {"offset": 0, "inode": None}, None, 0.0
    print("Remi interaction loop iniciado", flush=True)
    while True:
        try:
            latest = None
            for ev in read_events(LOG, state):
                latest = ev
            if latest is None:
                time.sleep(1)
                continue
            s = summarize(latest)
            h = hashlib.sha1(s.encode()).hexdigest()
            if h == last_hash or time.time() - last_t < MIN_INTERVAL:
                time.sleep(0.5)
                continue
            last_hash, last_t = h, time.time()
            t0 = time.time()
            try:
                eng, resp, ms = infer("Contexto: terapia infantil. Sensores: " + s + ". Responde JSON.")
                append({"ts": int(t0), "latency_ms": ms, "engine": eng,
                        "event": s, "resp": resp})
            except Exception as e:
                append({"ts": int(t0), "error": str(e)})
        except KeyboardInterrupt:
            break
        except Exception as e:
            append({"ts": int(time.time()), "error": "loop: " + str(e)})
            time.sleep(2)


if __name__ == "__main__":
    main()
