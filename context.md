# Contexto Técnico — Valo iOS (SwiftUI Nativo)

Este documento actúa como la **Fuente de Verdad** del proyecto independiente **`valo-ios`** (`carlettocoding/valo-ios`).

---

## 1. Propósito y Decisión de Diseño Reversible (Apple Puro vs PWA)

* **Objetivo actual:** Evaluar **Valo** con una experiencia **100% nativa del sistema Apple** (*Stocks / Wallet / Settings* + **Apple Liquid Glass** en iOS 26), dejando atrás el renderizado intermedio en Dart/Flutter (`valo-mobile` se mantiene intacto en su propio repositorio).
* **Arquitectura Reversible:** Toda la lógica financiera, cliente HTTP, evaluador matemático, catálogo bancario y almacenamiento (`Sources/Shared/*` y `Sources/App/Store/ValoStore.swift`) está **completamente desacoplada de las vistas SwiftUI (`Sources/App/Views/*`)**.
  * **Nota clave:** Si tras probar este diseño Apple Puro en el iPhone el usuario prefiere regresar a la estética *Dark Cosmic Slate / Glassmorphism* de la PWA web, basta con reemplazar o tematizar la capa `Views/` sin tocar el núcleo de datos ni el pipeline de compilación.

---

## 2. Identificadores y Optimización para SideStore

* **Bundle ID Principal:** `com.carlitos.valoMobile` (idéntico al generado originalmente en la versión preliminar de Dart para sobrescribirla en **SideStore** sin gastar App IDs adicionales).
* **Dos Esquemas en `project.yml` (`XcodeGen`):**
  1. `ValoLite` ➔ `Valo-iOS-Lite.ipa` (`1` solo App ID).
  2. `Valo` ➔ `Valo-iOS-Full.ipa` (App + `com.carlitos.valoMobile.ValoWidget`, `2` App IDs en total).
* **App Icon Multi-Apariencia:** `AppIcon-Light.png` (opaco), `AppIcon-Dark.png` (RGBA transparente) y `AppIcon-Tinted.png` (escala de grises luminosa sobre transparente).

---

## 3. Reglas Financieras y Notificaciones

* **Proveedores:** `rates.dolarvzla.com/bcv/current.json` (fallback `ve.dolarapi.com`) y **CriptoYa** (`criptoya.com/api/binancep2p/USDT/VES/1`). **Prohibido Yadio.**
* **Notificaciones BCV (`BcvNotificationManager`):** Doble motor nativo en segundo plano usando modificadores de escena SwiftUI (`.backgroundTask(.appRefresh(...))` + daemon diferido `URLSessionConfiguration.background` / `nsurlsessiond` con `sessionSendsLaunchEvents = true`), 100% compatibles con cuentas gratuitas y re-firmado en SideStore, mostrando las tasas nuevas en **formato simple de 2 decimales (`XXX,XX`)**.
* **Pago Móvil:** Catálogo completo de **27 bancos SUDEBAN/BCV** diferenciando `0102 - Banco de Venezuela (BDV)` y `0175 - Banco Digital de los Trabajadores (BDT)`, con menús desplegables nativos en línea para documento/prefijo y modos `Solo mis datos` (líneas separadas) y `Datos + Monto`.

---

## 4. Control de Versiones y Módulo de Prueba `Mercado Pro`

* **Versión visible actual:** `MARKETING_VERSION: "1.10.2"` y `CURRENT_PROJECT_VERSION: "10"` (`v1.10.2 • Build 10`), homologada con las integraciones de `Valo Web v1.10.2`.
* **Mostrar número de Build en Ajustes:** `SettingsSheetView` en `Sources/App/ValoApp.swift` lee dinámicamente `CFBundleShortVersionString` y `CFBundleVersion` del `Info.plist` para mostrar `v1.10.2 (Build 10 • SwiftUI)`, además de selector global de tamaño de texto (`Compacto`, `Normal`, `Amplio`, `Extra Grande`).
* **Integración de Prueba `Valo Mercado Pro` (Exclusiva en iOS):**
  * Ubicada dentro de `Herramientas -> Mercado y Lista de Compras` (`ShoppingHubToolView`), con conmutador instantáneo entre **`✨ Mercado Pro`** y **`📝 Lista Simple`** (offline).
  * Incluye escáner nativo HD (`AVFoundation` con Zoom `1x/1.5x/2x`, linterna, cambio de lente y enfoque), decodificador de códigos en fotos (`Apple Vision`), conexión en vivo al backend de Cloudflare (`https://valo-mercado.carlettocoding.workers.dev`), catálogo de 28+ cadenas venezolanas + comercios personalizados, vinculador inteligente `?hint=`, guardado colaborativo de precios en D1 (`POST /api/price`) y selector de tamaño de texto **`Aa`** (`Compacto`, `Normal`, `Amplio`, `Extra Grande`).
  * **Conexión Nativa Directa + Pared de Bloqueo (`X-Valo-Pin`):** La interfaz SwiftUI de `valo-ios` se conecta directamente a la API del Worker sin incrustar la página web, solicitando una sola vez el **PIN de desarrollo** (guardado como Secret en Cloudflare, jamás hardcodeado en el repositorio público de iOS) mientras deja la `📝 Lista Simple` 100% libre y offline.
