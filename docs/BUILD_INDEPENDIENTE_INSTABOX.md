# NewTermux — compilación independiente (sin GitHub Actions)

Procedimiento reutilizable JolufaSoft: builder x86_64 existente (sandbox
InstaBox `jolufa-android-build`), firma permanente por rotación fuera del
sandbox o desde el vault, publicación en el repo privado de builds.

## Por qué

GitHub Actions devuelve HTTP 422 ("Actions has been disabled for this
repository") en `joselofarias-byte/NewTermux` desde 2026-12-10, pese a que
los permisos por API figuran activos. La compilación no debe depender de
Actions ni del teléfono.

## Piezas existentes reutilizadas

- Sandbox: `jolufa-android-build` (InstaBox, x86_64, 4 vCPU / 8 GB),
  CLI `~/.local/bin/instabox` en el VPS `jolufa-agy-vps`.
- SDK: `~/.local/share/jremote-build/android-sdk` dentro del sandbox
  (platforms android-36, build-tools 35/36, platform-tools).
- Gradle cache compartido: `~/.local/share/jremote-build/gradle`.
- JDK 21 del sandbox (`/usr/lib/jvm/java-21-openjdk-amd64`).
- NDK 29.0.14206865: se instala con sdkmanager si falta (licencias ya
  aceptadas en ese SDK).
- Firma permanente: keystore `.p12` en el vault de InstaBox (ver abajo),
  rotación `testkey (app/testkey_untrusted.jks) -> permanente`, minSdk 33.

## Material de firma en vault (una sola vez, lo siembra el dueño)

En el VPS o donde esté autenticado el CLI de InstaBox, con el `.p12`
existente (el mismo de los secrets `NEWTERMUX_RELEASE_*`; no generar otro):

```bash
# Archivo (queda bajo $HOME del sandbox):
instabox vault set-file .newtermux-signing/newtermux-release.p12 --from /ruta/local/newtermux-release.p12

# Variables (valor por stdin, nunca por argumento ni por chat):
printf '%s' "$STORE_PASS" | instabox vault set NEWTERMUX_RELEASE_STORE_PASSWORD
printf '%s' "$KEY_PASS"   | instabox vault set NEWTERMUX_RELEASE_KEY_PASSWORD
printf '%s' "$ALIAS"      | instabox vault set NEWTERMUX_RELEASE_KEY_ALIAS
printf '%s' "$CERT_SHA"   | instabox vault set NEWTERMUX_RELEASE_CERT_SHA256

instabox vault push jolufa-android-build
instabox vault ls   # solo nombres/tamaños, nunca valores
```

## Compilación (desde el VPS)

```bash
COMMIT=<sha-40-del-commit-a-compilar>
VERSION_NAME=1.6.3-direct.1 VERSION_CODE=202612101   # ajustar por release

# 1) Archive del commit exacto + subida por bloques verificados (SHA-256 por bloque)
git archive --format=tar "$COMMIT" | gzip -9 -n > /tmp/source.tar.gz
# ...split -b 393216 y `instabox exec --stdin` por bloque (patrón jremote)...
# 2) Instalar en el sandbox:
#    ~/.local/share/jremote-build/newtermux/sources/$COMMIT (+ .source-commit)
# 3) Build (script instalado en el sandbox como ~/.local/bin/newtermux-build):
instabox exec jolufa-android-build --timeout 120 -- \
  "nohup setsid ~/.local/bin/newtermux-build $COMMIT >\$HOME/.local/share/jremote-build/newtermux/logs/$COMMIT.log 2>&1 &"
# 4) variables que fija el script: TERMUX_ABIS=arm64-v8a,
#    TERMUX_PACKAGE_VARIANT=apt-android-7, TERMUX_SPLIT_APKS_FOR_RELEASE_BUILDS=1,
#    TERMUX_APP_VERSION_NAME, NEWTERMUX_VERSION_CODE,
#    NEWTERMUX_ALLOW_UNSIGNED_DIRECT_RELEASE=1
#    -> ./gradlew :app:assembleDirectRelease --no-daemon
#    -> zipalign -> releases/$COMMIT/NewTermux-<ver>-direct-arm64-v8a-aligned-unsigned.apk
```

El script completo (`newtermux-build.sh`) vive en
`~/.local/bin/newtermux-build` del sandbox; su fuente se versiona junto a
este documento en el repo (ver `scripts/newtermux-build-instabox.sh`).

## Verificación del APK (antes de firmar)

```bash
# En el sandbox (x86_64, aapt2 disponible):
$SDK/build-tools/36.0.0/aapt2 dump badging <apk>   # com.termux, versionCode/Name, minSdk
# Orden obligatorio COPIAR | PEGAR | CLS en el layout compilado:
#   aapt2 dump resources -> IDs btn_copy_visible/btn_paste_enter/btn_clear_terminal
#   aapt2 dump xmltree --file res/<flattened>.xml  -> secuencia de IDs en orden
# Bootstrap: lib/arm64-v8a/libtermux-bootstrap.so -> bin/login == 
#   #!/data/data/com.termux/files/usr/bin/sh y lib/libandroid-support.so presente
```

## Firma por rotación (con el material del vault)

```bash
# En el sandbox:
TESTKEY=NewTermux/app/testkey_untrusted.jks   # alias 'alias', pass xrj45yWGLbsO7W0v
KS=$HOME/.newtermux-signing/newtermux-release.p12
apksigner rotate --out lineage \
  --old-signer --ks $TESTKEY --ks-key-alias alias --ks-pass pass:xrj45yWGLbsO7W0v --key-pass pass:xrj45yWGLbsO7W0v \
  --new-signer --ks $KS --ks-key-alias "$NEWTERMUX_RELEASE_KEY_ALIAS" \
    --ks-pass "pass:$NEWTERMUX_RELEASE_STORE_PASSWORD" --key-pass "pass:$NEWTERMUX_RELEASE_KEY_PASSWORD"
cp aligned-unsigned.apk final.apk
apksigner sign --ks $TESTKEY ... \
  --next-signer --ks $KS ... --lineage lineage --rotation-min-sdk-version 33 final.apk
apksigner verify --verbose --print-certs final.apk
# V3.1 = certificado permanente (debe coincidir con NEWTERMUX_RELEASE_CERT_SHA256)
# V3.0 = testkey b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1
sha256sum final.apk lineage
```

## Publicación y descarga

```bash
gh release create newtermux-<versionName>-<yyyymmdd> \
  --repo joselofarias-byte/JoseloFarias-Builds \
  --title "NewTermux <versionName> (ARM64, firmado)" \
  NewTermux-<ver>-direct-arm64-v8a.apk.sha256 ...apk

# En el teléfono (Termux):
gh release download newtermux-<tag> --repo joselofarias-byte/JoseloFarias-Builds --dir ~/Download
# (requiere gh autenticado en el teléfono; alternativa: enlace de asset de la release)
```

## Notas

- El VPS `jolufa-agy-vps` es ARM64: ahí `ndk-build` rechaza el host y AAPT2
  x86_64 no corre. Por eso el builder es el sandbox x86_64, no el VPS.
- No se generan claves nuevas ni se firma con debug como sustituto.
- Disco del sandbox: vigilar `df` (20 GB, compartido con JolufaSoft Remote).
