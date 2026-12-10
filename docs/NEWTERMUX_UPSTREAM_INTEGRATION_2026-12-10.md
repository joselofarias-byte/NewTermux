# NewTermux — Actualización integral 2026-12-10

## Versiones

| Componente | Antes | Después |
| --- | --- | --- |
| NewTermux (JolufaSoft) | 1.6.2 (versionCode base 202610051) | 1.6.3 (versionCode 202612101) |
| Upstream The412Banner/NewTermux | — | 2.1.1 (versionCode 34), SHA `c29904c406f55e1b7a2ca3fb2ab1a4b98f1b3935` |
| Upstream oficial termux/termux-app | — | master SHA `5dbc6ec29fd927ebdf82f54e1d75b05682703369` (0.118.0) |

## Divergencia medida

- Base Jolufa: `origin/fix/runtime-self-heal-ai-stack-20261005` (`48883611`), la más
  reciente de la cadena honor200 → IME → token-saver → runtime-self-heal. Contiene
  COPIAR/PEGAR/CLS, monitor de tareas, arreglos IME Android 16 y build directRelease
  firmada. Respaldo: `backup/pre-newtermux-20261210`. Integración:
  `integration/upstream-20261210`.
- Banner: 131 commits por delante de la base común `6001da84` (2026-08-21).
- Oficial: sin ancestro común con la línea Banner/Jolufa (historias no relacionadas);
  la integración se hizo por archivos/cherry-picks, no por merge directo.
- Ya al día antes de esta corrida (verificado en los tres repos): Gradle 9.2.1,
  AGP 8.13.2, Kotlin 2.2.20, hiddenapibypass 6.1 (fix Android 16 QPR1),
  bootstrap 2026.02.12-r1 apt-android-7, targetSdk 28 / compileSdk 36.

## Actualizaciones incorporadas

### Oficial termux/termux-app (terminal-emulator completo al master oficial)
- `AndroidUtils`, `ITermImage`, `TerminalBitmap`, `TerminalSixel`, `TextStyle`:
  soporte de imágenes Sixel/iTerm en terminal.
- `TerminalEmulator`/`TerminalBuffer`: parámetros CSI con `:`, `TerminalRow.clear()`
  resetea line-wrap (también `blockSet`), límite de combining characters, buffer
  de lectura 64KB, corrección de salida demorada tras uso prolongado, `drawTextRun`.
- `KeyHandler`: `KEYCODE_SYSRQ` no se consume (PrtScr del sistema) y typo corregido
  de termcap PAGE_UP/PAGE_DOWN (kP/kN).
- `jni/termux.c`: `ReleaseStringUTFChars` con el `jstring` correcto.
- `TerminalRenderer`: dibujo de bitmaps Sixel/iTerm.
- Tests oficiales `OperatingSystemControlTest`/`KeyHandlerTest` actualizados.
- Cherry-picks: NPE en `TermuxOpenReceiver.ContentProvider.getType()` (Android 16).
  Ya presentes en Jolufa (verificados, no duplicados): guarda BigTextStyle
  en `NotificationUtils` (401bbe54) y seguridad de resultados de
  `RunCommandService` ante `allow-external-app` (3b66f879).

### Banner 2.1.1 (The412Banner)
- PR #25: teclas extra presionadas transparentes (sin bloque sólido).
- PR: `RUN_COMMAND` vuelve a `protectionLevel="dangerous"` (como oficial/Banner):
  las apps cliente pueden pedir el permiso en tiempo de ejecución.
- Entrada de texto de la toolbar multilínea con wrap, scroll vertical y swipe
  horizontal limpio entre páginas (c059c197).
- Parcialmente incorporado el arreglo de cierre de sesión del PR #24, reforzado
  (ver abajo). NO incorporado a propósito: la interfaz "new look" de chat de
  Banner reemplaza los botones de texto COPIAR/PEGAR/CLS por iconos y el
  selector de sesiones por otra disposición; contradice los requisitos de
  identidad vigentes. Sus commits de chat/landscape no aplican a esta base.

## Customizaciones Jolufa preservadas sobre el código oficial
- `TerminalSessionClient.onOutputReceived`: salida cruda PTY para monitor de
  tareas y captura automática (la memoria de scroll `mTopRow` ya coincidía con
  el oficial y se conserva vía `TerminalView`).
- Descripción de fin de proceso en español: `[Proceso finalizado (código N)]`.
- `TerminalView`: `getVisibleText()` (acción COPIAR) y `scrollToBottom()`,
  sugerencias de teclado opcionales, geometría tras IME.
- Selector de sesiones compacto con miniaturas vivas (`MiniTerminalPipView`),
  panel de estado de tareas por sesión, teclado extra con colores por tecla.

## Errores corregidos (sesiones)
- `closeSession()`: una sesión en ejecución se marca "cierre pendiente" y se
  retira recién en `onSessionFinished` (SIGKILL es asíncrono; `finish()` ignora
  sesiones en ejecución, lo que dejaba sesiones zombie con "(signal 9)").
- Al cerrar la sesión activa se selecciona de inmediato una vecina válida
  (nunca sesiones marcadas para cierre); `ensureCurrentSessionValid()` corre en
  cada cambio de lista (salida de proceso, cierre, callback del servicio) y
  garantiza sesión activa, terminal, teclado y selector correspondan.
- Cerrar una sesión en segundo plano ya no cambia la sesión visible.
- Cambio de sesión: reenfoque del terminal y redibujado explícito.
- Limpieza de estado del monitor/captura al retirar sesiones (sin indicadores
  obsoletos); ticker del monitor de 1s solo vivo mientras hay panel visible.
- Límite de sesiones 8 → 16 (operación con 10+ sesiones simultáneas).

## Botones superiores (obligatorio)
Orden izquierda→derecha en vertical y horizontal: **COPIAR | PEGAR | CLS**.
Botones de texto con sus colores (`nt_quick_copy`, `nt_quick_paste_enter`,
`nt_quick_clear`), tamaños y funciones existentes: COPIAR copia la transcripción
completa (toque largo: pantalla visible); PEGAR pega y envía Enter (toque largo:
pegado simple con bracketed paste del emulador); CLS limpia (en pantallas
alternas/TUI envía Ctrl+L en vez de escribir "clear" en la aplicación).
CLS siempre visible (ignora el viejo toggle).

## Pruebas
- Local (host ARM64, JDK 21): `:terminal-emulator:testDirectDebugUnitTest` y
  `:terminal-emulator:testCoexistDebugUnitTest` — BUILD SUCCESSFUL.
  La compilación APK completa no corre en este host: `ndk-build` rechaza
  `aarch64` como host y AAPT2 es x86_64. La compilación/firma se hace en
  GitHub Actions (ubuntu x86_64) con el workflow `direct_release.yml`.
- Verificación de layout: orden de IDs en `newtermux_toolbar.xml`
  (build y aapt2 de CI).
- Pendiente de validación en dispositivo real (Android 16 ARM64): rotación,
  suspensión/restauración, 10 sesiones, AGY/Codex/Gemini CLI/Muse/SSH/tmux/PRoot.
  No se declara verificado sin dispositivo.

## Firma y publicación
- `applicationId com.termux` sin cambios (actualización sobre instalación existente).
- Firma permanente JolufaSoft vía secrets `NEWTERMUX_RELEASE_*` (rotación V3
  sobre el testkey histórico, igual que releases direct previas), mediante el
  workflow `direct_release.yml`.
- Publicación prevista: release en el repo privado `joselofarias-byte/JoseloFarias-Builds`.

## Estado al 2026-12-10 20:26 UTC — BLOQUEADO en CI (acción del usuario)

- Código integrado y pusheado: `integration/upstream-20261210` @ `ac4c51a1`
  (respaldo `backup/pre-newtermux-20261210` @ `48883611`; espejo
  `feature/upstream-20261210` @ `ac4c51a1`).
- GitHub Actions no acepta disparos en este repo: `workflow_dispatch` devuelve
  HTTP 422 "Actions has been disabled for this repository" (20:12–20:26 UTC) y
  el push a `feature/**` no generó runs. Último run registrado: 2026-10-06.
  Los permisos por API figuran `enabled:true`; parece deshabilitación de
  GitHub o límite de cuenta. Revisar Settings → Actions → General.
- El token local de `gh` carece del scope `workflow` (solo `gist, read:org,
  repo`): los bumps de actions quedaron en la rama local
  `ci/actions-bump-20261210` (`0a0edbf2`) sin pushear. Requiere aprobar
  `gh auth refresh -h github.com -s workflow` en `github.com/login/device`.
- Informe completo entregado en `~/Downloads/NEWTERMUX_ESTADO_2026-12-10.md`.
