# Uso de Claude: widget para KDE Plasma 6

Plasmoide para el panel que muestra cuánto has usado de tu suscripción de Claude y los tokens que consume Claude Code.

- **En el panel:** un anillo con el porcentaje de la sesión de 5 h y otro con el semanal (`5h` y `7d`), cada uno con el tiempo que falta para su reinicio. También se puede mostrar solo uno de los dos o el más alto. Cada anillo se pone amarillo al 70% y rojo al 90%.
- **Al hacer clic:** las barras de cada límite con la hora de reinicio, el reparto del uso semanal por producto, los tokens de hoy y de los últimos 7 días, un gráfico por día y el desglose por modelo y por proyecto.
- **Clic central:** fuerza la actualización. **Clic derecho:** "Actualizar ahora" y "Abrir uso en claude.ai".

## Instalación

Requiere Plasma 6 y Python 3 (solo la biblioteca estándar). Funciona en Fedora y en Kubuntu.

```bash
./install.sh      # instala o actualiza
./uninstall.sh    # desinstala y borra la caché
```

Después: clic derecho en el panel → *Añadir elementos gráficos* → **Uso de Claude**.
Si actualizas el widget y no ves los cambios, reinicia Plasma con `plasmashell --replace & disown`.

## De dónde salen los datos

| Dato | Fuente |
|---|---|
| Límites del plan (%) | `GET https://api.anthropic.com/api/oauth/usage` con el token OAuth de `~/.claude/.credentials.json`. Es el mismo endpoint que usa `/usage` en Claude Code. **No está documentado y puede cambiar.** |
| Tokens locales | `~/.claude/projects/**/*.jsonl`, los registros que guarda Claude Code. Solo cuentan el uso de este equipo. |

- El widget **no renueva el token**. Si ha caducado, muestra los últimos datos guardados con un aviso; basta con abrir `claude` para que se renueve.
- El token solo se envía a `api.anthropic.com`.
- Las consultas remotas se limitan al intervalo configurado (5 min por defecto). Los resúmenes por archivo se guardan en caché en `~/.cache/claude-usage-widget/`.
- Respeta `CLAUDE_CONFIG_DIR` si lo usas, aunque solo cuando la variable está definida en el entorno de Plasma.

## Configuración

Clic derecho → *Configurar Uso de Claude…*: intervalo de actualización, qué límite mostrar en el panel, qué elementos se ven (círculo, días, porcentaje, tiempo hasta el reinicio), desactivar la consulta remota (solo datos locales) y la ruta de Python.

## Depurar

```bash
python3 package/contents/code/claude_usage.py --force | python3 -m json.tool
journalctl --user -f | grep -i claudeusage
```
