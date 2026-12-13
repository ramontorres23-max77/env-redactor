<div align="center">

<img src="icon.png" width="128" alt="Icono de Env Redactor">

# Env Redactor

**Una app para macOS, privada y sin conexión, para tus archivos `.env`.**
Oculta secretos antes de compartirlos, rellena comandos con valores reales, filtra logs y corrige URLs de conexión — con todo cifrado en tu Mac.

[English](README.md) · [Português (Brasil)](README.pt-BR.md) · **Español** · [简体中文](README.zh-CN.md)

[Descargar para macOS](https://github.com/ramontorres23-max77/env-redactor/releases/latest) · macOS 13 Ventura o posterior · Apple Silicon e Intel

</div>

![Pestaña Env](docs/screenshots/env.png)

## Por qué

Pegar un `.env` en un chat, un ticket o un asistente de IA filtra todos sus secretos. Env Redactor guarda tus envs por proyecto y te da una **copia oculta con un atajo**: claves de API, contraseñas, tokens y credenciales dentro de URLs se convierten en `*******`, mientras que los valores inofensivos (`PORT`, `NODE_ENV`, URLs públicas) siguen legibles, para que quien te ayude entienda la configuración.

Sin cuenta, sin nube, sin acceso a la red. Tus datos nunca salen de tu Mac.

## ⭐ La función que más uso

> **Ocultar el env para enviarlo con seguridad a agentes de IA y LLMs.**
>
> Para esto creé Env Redactor. Antes de desplegar, copio el env oculto (`⇧⌘C`), lo pego en Claude, ChatGPT o un agente de código y pregunto: *"¿La estructura es correcta? ¿Falta o sobra algo?"*
>
> El asistente ve todas las KEYs, los comentarios y los valores inofensivos (`PORT`, `NODE_ENV`, URLs), así que puede detectar una variable que falta, una duplicada, un error en el nombre de una clave o un resto de una configuración antigua — **sin ver nunca un secreto real**. Las credenciales dentro de URLs también se ocultan, así que `DATABASE_URL` conserva su forma (`postgres://user:*******@host:5432/db`) y se puede revisar igual.
>
> 🔒 **Obtienes una revisión real de tu configuración sin exponer datos en la conversación.** Nada sensible queda en el historial del chat, en los logs del proveedor ni en el contexto del agente.
>
> Si el asistente reorganiza el archivo, **Aplicar plantilla** vuelve a poner tus valores reales.

## Funciones

### 🗂 Proyectos
- Un env por proyecto (p. ej. *Producción*, *Staging*, *Desarrollo local*) en la barra lateral.
- Crea (`⌘N`), renombra y elimina proyectos. Cada cambio se guarda automáticamente.

### 🔑 Env — ocultar y copiar
- Editor nativo con búsqueda (`⌘F`, `⌘G` / `⇧⌘G` para saltar entre coincidencias).
- **Copiar oculto** (`⇧⌘C`): copia el env con cada secreto reemplazado por `*******`. Un contador indica cuántos valores se ocultarán.
- **Copiar sin ocultar**: copia los valores reales, para pegarlos en tu propio panel de hosting.
- **Modo estricto**: también oculta IDs públicos, usuarios, correos, teléfonos e IDs numéricos largos de cuentas.
- **Duplicados**: resalta cada línea cuya KEY aparece más de una vez.
- Detección inteligente:
  - claves con `SECRET`, `PASSWORD`, `PASS`, `TOKEN`, `CREDENTIAL`, `AUTH`, `HASH` o `DSN`;
  - claves que contienen `API_KEY`, `PRIVATE_KEY`, `ACCESS_KEY`, `CLIENT_SECRET`, `DATABASE_URL` y similares;
  - credenciales dentro de URLs: `postgres://user:clave@host` → `postgres://user:*******@host`.

### 🧩 Aplicar plantilla — deja que una IA organice tu env de forma segura
1. Copia el env oculto y pide a un asistente de IA que lo agrupe por categorías (la app te da un prompt listo).
2. Pega la respuesta en **Aplicar plantilla**.
3. La app conserva los comentarios y encabezados del asistente y vuelve a poner cada valor real en lugar de `*******`. Las claves que el asistente olvidó pueden añadirse en una sección **Otros**, así no se pierde nada.

![Aplicar plantilla](docs/screenshots/merge.png)

### 💻 Comandos — rellena marcadores con valores reales
Pega un comando y la app completa los valores con el env del proyecto:

| Marcador | Ejemplo |
|---|---|
| `${KEY}` | `curl -H "Authorization: Bearer ${API_TOKEN}"` |
| `{{KEY}}` | `{{DATABASE_URL}}` |
| `$KEY` | `psql $DATABASE_URL` |
| `<KEY>` | `<STRIPE_SECRET_KEY>` |
| texto libre | `<tu token de sesión>` → se asocia a la clave del env más parecida |

- Las coincidencias exactas se rellenan solas; para el resto, la app sugiere las claves más cercanas.
- Puedes elegir otra clave o escribir un valor manual, que se guarda en el proyecto (útil para JWT de corta duración).
- **Rellenar claves** reemplaza los valores junto a los nombres de claves en un comando que copiaste de otro lugar.

![Comandos](docs/screenshots/commands.png)

### 📜 Logs — encuentra las líneas importantes
- Pega un log y fíltralo por una o más palabras.
- Modo **Cualquiera** (O) o **Todas** (Y), con opción de distinguir mayúsculas.
- Las coincidencias se resaltan, con el número de línea original. Copia solo las líneas filtradas.

![Logs](docs/screenshots/logs.png)

### 🔗 Codificar — corrige URLs de conexión
- Las contraseñas con `@`, `$`, `#`, `?`, `/`, `[`, `]` o `%` rompen cadenas de conexión como `REDIS_URL` y `DATABASE_URL`.
- La app aplica percent-encoding solo a la contraseña y muestra cada carácter cambiado (`@ → %40`).
- Atajos de un clic para cada URL del proyecto actual, y un codificador suelto para cualquier texto.

![Codificar](docs/screenshots/encoder.png)

### 🪙 Tokens — tus claves de un vistazo
- Cada `KEY=valor` del proyecto en una lista, oculto por defecto.
- Muestra, copia o elimina un token, o añade uno nuevo.

![Tokens](docs/screenshots/tokens.png)

## Seguridad

| Capa | Qué hace |
|---|---|
| **Cifrado en reposo** | Todos los proyectos se guardan en `vault.enc`, cifrado con **AES-256-GCM** (Apple CryptoKit). Nada se escribe en texto plano. |
| **Clave en el llavero** | Se crea una clave aleatoria de 256 bits en el primer arranque y se guarda en el llavero de macOS, nunca junto a los datos. |
| **Bloqueo con Touch ID** | La app pide Touch ID (o la contraseña del Mac) al abrirse y se bloquea de nuevo al pasar a segundo plano. |
| **Sin conexión** | Sin código de red, sin analíticas, sin actualizaciones que llamen a casa. |
| **A prueba de fallos** | Si la bóveda no se puede descifrar, la app muestra un error y se niega a guardar, así tu archivo nunca se sobrescribe. |

Si vienes de una versión anterior: un `projects.json` en texto plano se cifra automáticamente en el primer arranque. La app vuelve a leer el archivo cifrado y lo comprueba antes de borrar el original.

**De qué no protege:** alguien con sesión iniciada en tu cuenta de macOS puede desbloquear tu llavero, así que el cifrado es tan fuerte como la contraseña de tu Mac. Protege tus datos en copias de seguridad, carpetas sincronizadas, archivos copiados y frente a otros usuarios del mismo Mac.

## Instalación

1. Descarga `EnvRedactor-1.0.0-macOS.zip` desde la [última versión](https://github.com/ramontorres23-max77/env-redactor/releases/latest) y descomprímelo.
2. Mueve **EnvRedactor.app** a **Aplicaciones**.
3. La app es de código abierto y está firmada ad-hoc (no notarizada por Apple), así que macOS la bloquea la primera vez:
   - Ábrela una vez, ve a **Ajustes del Sistema → Privacidad y seguridad** y pulsa **Abrir igualmente**; o
   - ejecuta en Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/EnvRedactor.app
     ```
4. En el primer arranque macOS puede pedir permiso para que la app use el llavero: pulsa **Permitir siempre**.

## Compilar desde el código

Solo necesitas las Command Line Tools de Xcode (`xcode-select --install`):

```bash
git clone https://github.com/ramontorres23-max77/env-redactor.git
cd env-redactor
./build.sh
open EnvRedactor.app
```

`build.sh` compila un binario universal (Apple Silicon + Intel), incluye las traducciones y firma la app ad-hoc. Usa `BUNDLE_ID=com.tu.envredactor ./build.sh` para definir tu propio bundle identifier.

## Pruébala con datos de demostración

```bash
open -n EnvRedactor.app --args --demo
```

El modo demo usa su propia carpeta (`EnvRedactor-Demo`) y su propia clave en el llavero, y omite la pantalla de bloqueo. No puede leer tus datos reales.

## Personaliza qué se oculta

Crea `~/Library/Application Support/EnvRedactor/keys.json` con tus propios nombres de claves:

```json
{
  "neverRedact": ["MY_PUBLIC_BASE_URL", "FEATURE_FLAG_X"],
  "strictOnly": ["MY_ACCOUNT_ID"]
}
```

- `neverRedact`: siempre se muestran tal cual.
- `strictOnly`: se ocultan solo con el Modo estricto activado.

## Tus datos

| Qué | Dónde |
|---|---|
| Proyectos cifrados | `~/Library/Application Support/EnvRedactor/vault.enc` |
| Clave de cifrado | Acceso a Llaveros → elemento **EnvRedactor** (cuenta `vault-key`) |
| Listas de claves personalizadas | `~/Library/Application Support/EnvRedactor/keys.json` |

Para pasarte a otro Mac, usa el Asistente de Migración (también traslada el llavero). Copiar solo `vault.enc` no basta sin la clave.

Para desinstalar, borra la app, la carpeta de arriba y el elemento del llavero:

```bash
rm -rf ~/Library/Application\ Support/EnvRedactor
security delete-generic-password -s EnvRedactor -a vault-key
```

## Idiomas

La app y este README están disponibles en English, Português (Brasil), Español y 简体中文. La app sigue el idioma de tu macOS.

## Licencia

[MIT](LICENSE)
