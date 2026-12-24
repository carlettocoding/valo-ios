# 🍏 Valo iOS — Conversor & Herramientas Financieras (100% SwiftUI Nativo)

Versión nativa para iPhone y iPad de **Valo (`v1.10.2`)**, desarrollada íntegramente en **Swift y SwiftUI** sobre el SDK de **iOS 26 (Apple Liquid Glass)** manteniendo compatibilidad desde **iOS 17+**.

---

## ✨ Novedades y Ventajas Nativas

* **💧 Barra Inferior con Apple Liquid Glass:** Navegación `TabView` nativa en la parte inferior compilada con **Xcode 26 (`macos-26`)** para habilitar el cristal refractivo oficial de iOS 26.
* **🎨 Diseño 100% Sistema Apple Puro:** Inspirado en *Apple Bolsa (Stocks)*, *Wallet* y *Ajustes* (`List .insetGrouped`, `SF Symbols` jerárquicos, `SF Pro Rounded` monoespaciado, *swipe-to-delete*, *pull-to-refresh* y barra matemática sobre el teclado numérico nativo del iPhone).
* **🖼️ Icono Adaptativo del Home Screen:** Compatible con todos los modos de personalización del iPhone (**Claro**, **Oscuro transparente**, **Teñido / Tinted** y **Cristal / Clear**).
* **🔔 Avisos de Nueva Tasa BCV en Segundo Plano:** Integración con `BGAppRefreshTask` + `UNUserNotificationCenter` compatible con **SideStore** (Apple ID gratuito), notificando en formato simple (`Bs. XXX,XX`) cuando el BCV publica la cotización del siguiente día hábil.
* **⚖️ Paridad Funcional con Valo `v1.10.2`:**
  * **Calculadora:** Dólar BCV, Euro BCV, USDT P2P, **Tasa Promedio** (`BCV + USDT`), Tasa Propia, consulta histórica por calendario y copiado inteligente según dirección.
  * **5 Herramientas + Mercado Pro (Beta):** *Datos de Pago Móvil* (con los **27 bancos SUDEBAN/BCV** diferenciando `0102` BDV y `0175` BDT, y modos *Solo mis datos* vs *Datos + Monto*), *Comparador de Precios*, *Calculadora de Vuelto Mixto*, **Mercado y Lista de Compras** (con conmutador entre *Mercado Pro* — escáner EAN/UPC nativo, comparador multi-comercio y selector de tamaño de texto `Aa` — y *Lista Simple* offline) y *Proyección Cambiaria* con `Swift Charts`.
  * **Historial Unificado:** *Tasas Históricas* con gráfica táctil `Swift Charts` (rangos rápidos y filtro Mes a Mes) y *Mis Cálculos*.

---

## 📦 ¿Cuál archivo `.ipa` instalar en SideStore / Sideloadly?

Cada lanzamiento en [Releases](../../releases) publica automáticamente **dos variantes** con el mismo Bundle ID (`com.carlitos.valoMobile`) para que puedas actualizar encima de tu instalación previa sin perder tus datos:

| Instalador | Consumo de App IDs (Cuenta Gratuita) | Contenido |
| :--- | :---: | :--- |
| **`Valo-iOS-Lite.ipa`** | **1 App ID** *(0 nuevos si ya tenías Valo)* | App principal completa (3 pestañas, 5 herramientas, notificaciones BCV e icono adaptativo). Ideal cuando tienes pocos espacios libres en SideStore. |
| **`Valo-iOS-Full.ipa`** | **2 App IDs** *(App + 1 Extensión)* | Todo lo anterior **+ Paquete completo de Widgets** para Pantalla de Inicio (*2×2, 4×2, 4×4 con gráfica, Tabla Rápida y Pago Móvil*) y Pantalla de Bloqueo (*Rectangular, En línea y Circular*). |

---

## 🛠️ Compilación en la Nube (GitHub Actions)

No necesitas una Mac local: el flujo `.github/workflows/release-ios.yml` utiliza `XcodeGen` y `xcodebuild` en `macos-26` para compilar ambos esquemas (`Valo` y `ValoLite`) y adjuntar los archivos `.ipa` directamente en GitHub Releases al publicar un tag `v*`.

---

## 👤 Autor

Hecho por **Carlitos :p** — Parte del ecosistema [calculadora-arbitraje](https://github.com/carlettocoding/calculadora-arbitraje).
