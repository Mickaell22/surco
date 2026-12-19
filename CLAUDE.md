# Surco: contexto para Claude

Reproductor de música local para Android en Flutter. Repo **público** `github.com/Mickaell22/surco`, licencia MIT. El dueño es mickaell; las reglas generales (sin emojis, commits solo con permiso, nunca trailers de autoría, no hardcodear) viven en su CLAUDE.md global y mandan sobre todo.

## Prioridades del producto (lo que el dueño pidió explícitamente)

- **Ligera**: poca RAM, pocas dependencias, nada de fuentes descargadas. Antes de agregar un paquete, justificarlo.
- **Sobria**: paleta "ledger" (papel cálido, tinta, un acento) heredada de su Facturador. Nada chillón.
- **Mucha personalización** y cosas aleatorias/festivas (temas de temporada, decoraciones, cambio de paleta al abrir).
- **Métricas "en binario"**: quiere medir todo de su escucha (pendiente, ver abajo).
- Textos de la UI **en español con tildes y eñes** (hubo que corregirlos todos en la 1.2.0; no volver a escribir "cancion", "musica", "Configuracion").

## Flujo de trabajo

- **Conventional Commits** (`feat(tema):`, `fix(biblioteca):`, `chore(release):`, `docs:`...). Lo pidió explícito.
- **Commits chicos, uno por cambio lógico**, no todo de una sola vez. Cada commit debe compilar y pasar tests.
- Antes de cada commit: `flutter analyze` sin issues y `flutter test` en verde. Verificar que el mensaje no tenga `Co-Authored-By` ni similares.
- **Release** = subir `version` en `pubspec.yaml` y `appVersion` en `lib/ui/settings_page.dart`, actualizar `CHANGELOG.md`, `git tag vX.Y.Z && git push origin vX.Y.Z`. GitHub Actions (`.github/workflows/release.yml`) compila los 3 APK, verifica que esten firmados con la llave de siempre (huella `CERT_SHA256`; otra firma rompe el updater) y publica el release con las notas de esa seccion del CHANGELOG. Si version, `appVersion` y CHANGELOG no coinciden con el tag, falla sin publicar. Asi se puede publicar desde cualquier equipo, sin SDK de Android ni la llave en disco; la llave vive en los secrets `SURCO_*` del repo. Probar en el telefono el APK del release.
- **Nombres de los APK del release sin versión** (`surco-arm64-v8a.apk`, `surco-armeabi-v7a.apk`, `surco-x86_64.apk`): el botón "Descargar APK" del README apunta a `releases/latest/download/surco-arm64-v8a.apk` y se rompe si el nombre lleva versión.
- Flutter está en `/opt/flutter/bin` y se corre como el usuario `mickaell` (Claude Code corre como root): `sudo -u mickaell -H bash -c 'export PATH=/opt/flutter/bin:$PATH; cd ...; flutter ...'`. Después de editar como root, `chown -R mickaell:mickaell .`.
- `gh` está logueado como `mickaell`; correrlo con `unset GH_TOKEN` (el GH_TOKEN de root es inválido).

## Probar en el teléfono

- **Compilar exige JDK 21**: el sistema se actualizó a Java 25 (25.0.5-ea) y Gradle 8.14 no lo reconoce ("What went wrong: 25.0.5-ea"). Ya quedó `flutter config --jdk-dir=/usr/lib/jvm/java-21-openjdk-amd64` para mickaell; si vuelve a fallar, revisar eso.
- No borrar archivos del teléfono con `adb shell rm` dentro de `sudo bash -c`: la verificación de seguridad de Claude Code lo bloquea. Pedirle al dueño que borre.
- Para ver decoraciones sin teléfono: un test temporal que pinte `SeasonDecor` en un `RepaintBoundary` y guarde PNG con `toImage` dentro de `tester.runAsync` (se borra antes del commit).

- TECNO POVA 5 (LH7n), Android 14, serial `103953736M000152`, por adb como `mickaell`.
- **Avisar antes de usar adb**: el dueño conecta el cable cuando se le pide. Si está usando el teléfono (la pantalla cambia sola), no tocar.
- `adb install -r` instala encima conservando datos (la firma ya es la de release). Nunca `adb uninstall` sin avisar: borra estadísticas y configuración.
- No capturar ni mostrar la pantalla de letras.
- En pantalla visible la app marca ~230 MB de PSS, pero ~130 MB son búferes de GPU de la pantalla (Graphics); en segundo plano baja a ~105 MB. No es una regresión. Medir con `dumpsys meminfo` mirando la línea `Graphics:`.

## Firma de release

- Llave en `~/.android-keys/` del usuario mickaell (`surco-release.jks` + `surco-key.properties`, permisos 600). `android/key.properties` es un symlink a ese archivo y está en `.gitignore`.
- Si se pierde la llave no se pueden publicar actualizaciones que se instalen encima. Nunca commitearla ni moverla al repo.

## Arquitectura (lib/)

- `main.dart`: singletons globales `settings`, `stats`, `library`, `player` (decisión consciente, ver comentario ponytail). Caché de imágenes limitada a 24 MB.
- `library.dart`: escaneo en isolate + caché JSON + portadas extraídas a disco. **El closure de `Isolate.run` va en una función de nivel superior** (`_runScan`): creado dentro de un método de `Library` arrastra `this` (no enviable) y el escaneo falla en silencio con la lista vacía. Pasó en la 1.1.0.
- Alcance por defecto: solo `Music` y `Download`; `_skipDirs` excluye WhatsApp, grabadoras (PhoneRecord, SoundRecorder...), tonos, notificaciones.
- `player.dart`: just_audio + just_audio_background (notificación, botones Bluetooth), audio_session (pausa al desconectar audífonos), sesión guardada para retomar. Mide tiempo realmente sonado con un Stopwatch.
- Pestañas de inicio: cada lista lleva `PageStorageKey` (TabBarView destruye la pestaña que no se ve y sin la llave volvía al inicio).
- Controles de reproducción: aleatorio y repetir no emiten en `playerStateStream`; `_Controls` escucha también `shuffleModeEnabledStream` y `loopModeStream`.
- `stats.dart`: historial local de escuchas. Regla de Last.fm: cuenta con la mitad de la pista o 4 minutos; pistas < 30 s nunca. Hoy solo guarda escuchas que cuentan.
- `settings.dart`: paletas (14 normales + temporadas), rotación (fija / cada día / al abrir; en "Al abrir" y en temporada, `seasonDraw` es una moneda por apertura que muestra el tema festivo la mitad de las veces; `newOpen()` cuenta como apertura volver desde segundo plano, lo llama el observer de ciclo de vida en `main.dart`), elección manual "solo por hoy", temporadas con fechas móviles (Pascua por Meeus/Jones/Butcher, n-ésimo domingo), cumpleaños configurable.
- `theme.dart`: `Ledger` (ThemeExtension) y `forPalette`. Papel es la paleta original a mano; las demás se derivan de un tono + acento.
- `ui/decor.dart`: decoraciones de temporada dibujadas con CustomPainter (formas propias, nada de imágenes ni personajes de terceros). Una sola animación lenta, `IgnorePointer`, quietas si el sistema reduce animaciones.
- `native.dart` + `MainActivity.kt`: un solo `MethodChannel` (`surco/native`) para lo que Flutter no trae: compartir (FileProvider, autoridad `<paquete>.archivos`), selector de carpetas + copia (SAF, hilo propio, progreso por `backupProgress`), recorte (`MediaExtractor`/`MediaMuxer`), portada cuadrada (Bitmap a JPEG), carpeta Music, ABI e instalar APK. `listenNative` es el único `setMethodCallHandler` del lado Dart: no registrar otro, se pisan.
- `youtube.dart` (youtube_explode_dart): solo streams AAC `.m4a`; webm/opus no admite portada ni letra dentro. Siempre pasa por el recorte nativo aunque no se recorte: YouTube manda MP4 fragmentado y `mp4tags.dart` no escribe en fragmentados.
- `mp4tags.dart`: escritor propio de etiquetas iTunes (moov/udta/meta/ilst), reordena a ftyp, moov, resto y corrige stco/co64. Quita el `moov/meta` que agrega MediaMuxer (com.android.version): con él mutagen no ve las etiquetas.
- Letras: lrclib tiene entradas basura (p. ej. "probe" para una canción famosa). `bestLyrics` descarta textos de menos de 80 caracteres y prefiere sincronizada con duración a ±5 s. El año solo sale de "Released on:" (YouTube Music); el año de subida del video no sirve.
- Vista previa del recorte: usa `player.audio` (just_audio_background admite un solo reproductor). `Player.preview` guarda la cola y `endPreview` la devuelve en pausa; durante la vista previa `queue` está vacía para no guardar sesión ni contar escuchas.
- Volver de compartir, del selector o del instalador dispara el ciclo de vida como si se saliera de la app: `openedSystemScreen` evita que eso cuente como apertura (si no, "Al abrir" cambia la paleta en medio de la tarea).
- **Videos bloqueados por YouTube**: algunos (p. ej. `F1oPP9hGdkI`) exigen PO token; YouTube entrega el primer MB y responde 403 al resto, y youtube_explode_dart reintenta el manifiesto en bucle sin emitir nada. `downloadAudio` escucha el stream a mano con un timer de inactividad de 20 s y cancela sin esperar (`unawaited(sub.cancel())`): un `await for` + `.timeout` se cuelga igual, porque cancelar un generador `async*` espera a que llegue a su próximo `yield`. yt-dlp sí los baja con el cliente `visionos`; replicar clientes "disfrazados" para saltar la verificación anti-bots lo frena el clasificador de permisos de Claude Code: es decisión del dueño, no hacerlo por iniciativa propia. Mientras, esos videos se bajan desde la PC con `bajar.py`.
- **Manos libres** (`voice.dart`, `ListenService.kt`, `ui/voice_guide_page.dart`): Vosk con vocabulario cerrado (comandos, palabras clave de las listas, artistas y atajos). Se descartó el `SpeechRecognizer` de Google: en este teléfono no había paquete offline de español (error 12/13), el modo online fallaba desde el servicio ("ONLINE_NO_PROGRESS") y pedía el foco de audio en cada tanda, cortando o bajando la música con cualquier ruido. Vosk lee el micrófono directo y no toca la música. `libvosk.so` suma ~10 MB al APK (de 21 a 31 MB); el modelo (~40 MB, `vosk-model-small-es-0.42`) se baja aparte a `files/vosk-es`. **Pendiente pedido por el dueño: bajar también `libvosk.so` al activar el modo para devolver el APK a ~21 MB** (le gusta la app compacta). Las palabras de los atajos tienen que existir en el diccionario del modelo.
- Interrupciones de audio: `AudioPlayer(handleInterruptions: false)` y manejo propio en `Player._initSession`. Las de fábrica de just_audio pausan siempre al desconectar audífonos, ignorando "Pausar al desconectar".
- **Servidor de descargas** (`server/`, Python + yt-dlp, Dockerfile): desplegado en Railway, servicio `surco-api` del proyecto `ToolsMicka` en el workspace personal "mickaell22's Projects" (no el de "centro tía Glenda", que es de un cliente), dirección `https://surco-api-production.up.railway.app`. Tope global de peticiones por hora (`MAX_PER_HOUR`, 60 por defecto, responde 429), contado solo después de validar la clave. La clave está en la variable `SURCO_API_TOKEN` de Railway y en `~/.surco-api.env` de mickaell (600); en la app se carga en Configuración, nunca en el código. Desde la IP de Railway YouTube no bloqueaba (probado con `F1oPP9hGdkI`). El login de la CLI quedó como root (`/usr/local/bin/railway`); la de mickaell (`~/.local/bin/railway`) no tiene sesión. El dueño quiere agrupar herramientas chicas (surco-api, UploadImage) en un proyecto "tools".
- `updater.dart`: API pública `releases/latest` de GitHub, elige `surco-<abi>.apk`. Por eso los nombres de los APK del release no llevan versión.
- `ui/brand.dart`: logo `SurcoMark` (disco con surcos), íconos y colores por lista. `tool/make_icon.py` genera el ícono del launcher con el mismo dibujo.

## Trampas conocidas

- **Abrir carpetas** (`openFolder` en `MainActivity.kt`): sin `FLAG_GRANT_READ_URI_PERMISSION`. La carpeta es del proveedor de almacenamiento, no de Surco, y el TECNO (Android 14) rechaza ceder ese acceso con `SecurityException`. En Waydroid (Android 13) no falla: que ande ahí no prueba que ande en el teléfono.
- **Fechas**: nunca sumar/restar días con `Duration` para lógica de calendario: cruza el cambio de horario y corre la fecha un día (pasó dos veces: en un test y en el cálculo de Carnaval). Usar `DateTime(y, m, d ± n)`.
- **Prioridad de paletas**: elección manual de hoy > cumpleaños > temporada (solo en la primera apertura del día, o siempre si la rotación es fija) > rotación > fija. Si se toca esto, actualizar `test/settings_test.dart`.
- **SnackBar con acción** se queda fijo por defecto en esta versión de Flutter: usar `persist: false`.
- **Borde a borde**: la app dibuja bajo la barra de navegación; toda lista larga necesita `MediaQuery.paddingOf(context).bottom` al final (el `MiniPlayer` reserva ese espacio cuando no suena nada).
- **Plugins fijados**: `permission_handler_android` 13.0.1 y `audio_session` 0.2.2 en `dependency_overrides`; las versiones nuevas exigen AGP 9 y Flutter 3.38 trae AGP 8.11.
- **No guardar datos personales en el código** (repo público): el cumpleaños del dueño se configura en la app, no va en el código.

## La música del dueño (fuera del repo)

- 294 canciones `.m4a` con portada, tags limpios y letra embebida, más 11 listas `.m3u` por ánimo, en `~/Desktop/Musica` y en el teléfono en `Music/Musica`.
- Script de descarga: `/root/ytm-tool/bajar.py` + `songs.tsv` (yt-dlp con YouTube Music, letras de lrclib, cookies de Firefox vía `YTM_COOKIES_BROWSER`). Re-ejecutable: salta lo ya bajado.
- **Música nueva (flujo preferido por el dueño)**: cuando diga "analiza de nuevo mi YouTube", hacerlo Claude completo (no quiere un comando suyo): leer el historial de Firefox (`~/.mozilla/firefox/nitiqjou.default-esr/places.sqlite`, copiarlo antes de abrirlo) desde la última vez, descartar lo ya bajado o que no es música, mostrar candidatas al dueño, bajar y clasificar en las listas por ánimo. Nunca más de 1 petición a la vez a YouTube (con 12 en paralelo bloqueó la IP como bot).

## Pendiente (pedido por el dueño)

- **Decoraciones de temporada mucho más cargadas** (Halloween ya hecho en la 1.3.0; faltan las demás) ("que alguien lo vea y diga waos, qué personalizado lo tienes"). Hoy Halloween es solo una telaraña, una araña y dos murciélagos y se siente vacío. Idea ya pensada para Halloween (`lib/ui/decor.dart`, `_DecorPainter`): viñeta morada suave en los bordes, luna tras los íconos de la barra, telarañas en 3-4 esquinas, 2 arañas colgando, 5 murciélagos de tamaños distintos, 2-3 fantasmas translúcidos que flotan, niebla que se mueve abajo, calabazas con brillo que titila en el hueco de la barra superior entre el logo y la lupa (solo en inicio: allí la barra termina en `anchorTop - 46`; en reproducción no hay hueco). Cuidar: nada encima de portadas, botón de play ni menús ⋮; en tema claro los fantasmas blancos no se ven (usar tinta con poca opacidad). Después subir igual el resto de temporadas (Navidad más nieve y acumulación, Muertos con pétalos de cempasúchil y velas, Año Nuevo con fuegos artificiales, etc.). Para revisar el diseño sin tocar el teléfono: un test que pinte `SeasonDecor` con override de paleta y `matchesGoldenFile`.

- **Métricas 1.3.0**: registrar también los saltos (hoy solo se guardan escuchas válidas), más saltadas, menos escuchadas, nunca escuchadas, por hora del día, racha de días, % que terminas, todo filtrable (rango, escuchas vs tiempo, cuántas mostrar), exportar el historial a JSON y **resumen semanal el domingo a las 20:00 con notificación** (requiere `flutter_local_notifications`; revisar compatibilidad con AGP 8.11).
- **Personalización**: tamaño de letra, forma de portadas, densidad de lista, acento a elección, estilo del reproductor.
- Descargas de YouTube: agregar la canción a una lista al guardarla (las `.m3u` copiadas por adb son del usuario shell y la app no puede escribirlas; habría que crear listas propias de Surco). La portada recorta el centro de la miniatura: en videos con persona la corta; en los de YouTube Music ("- Topic") sale bien.
- Copia de seguridad: probada solo hasta el selector de carpetas; falta una corrida completa a una SD o USB real.
- **Sincronizar la música** subida a algún lado para usarla en otros dispositivos (anotado para después, sin diseño todavía).
- README: el título (`docs/screenshots/title.svg`) tiene fondo **transparente** (una tarjeta clara se veía como un bloque blanco en GitHub oscuro) y colores que se leen sobre claro y oscuro: wordmark en el acento, subtítulo gris medio, disco con aro claro. No volver a `<picture>`. Verificar el primer cuadro con `rsvg-convert -b '#ffffff'` y `-b '#0d1117'` antes de publicar.
- Capturas del README: con portadas y canciones (el dueño lo decidió el 31-oct-2026: sin ellas no se muestra nada); sin barra de estado ni barra de navegación. Capturas actuales: reproductor, descarga de YouTube y Halloween arriba; Listas y Configuración en sus secciones.
