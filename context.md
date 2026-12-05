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
* **Notificaciones BCV (`BcvNotificationManager`):** Basadas en `BGAppRefreshTask` (`com.carlitos.valoMobile.bcvrefresh`) + `UNUserNotificationCenter` (compatibles con cuentas gratuitas en SideStore), mostrando las tasas nuevas en **formato simple de 2 decimales (`XXX,XX`)**.
* **Pago Móvil:** Catálogo completo de **27 bancos SUDEBAN/BCV** diferenciando `0102 - Banco de Venezuela (BDV)` y `0175 - Banco Digital de los Trabajadores (BDT)`, con modos `Solo mis datos` (líneas separadas) y `Datos + Monto`.
