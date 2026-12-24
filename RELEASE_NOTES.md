## 🚀 Valo iOS v1.10.2 (Build 10) — SwiftUI Nativo, Liquid Glass & Mercado Pro (Beta)

Versión **100% nativa en SwiftUI** compilada con **Xcode 26 (`macos-26`)**, alineada en funcionalidades y versión con `Valo Web v1.10.2` y soporte de pantalla completa *edge-to-edge* en toda la familia iPhone e iPad.

### ✨ Qué incluye esta versión (`v1.10.2 • Build 10`)
* **💡 Registro de Productos No Listados en REF (`USD $` / `EUR €`) en Mercado Pro:** Opción directa para cargar productos que no aparezcan en los catálogos con soporte de moneda referencial en **Dólares (`$`) o Euros (`€`)** y nota preventiva sobre fluctuación/devaluación en Bolívares.
* **📱 Pantalla Completa Nativa + Apple Liquid Glass:** Resolución completa sin franjas negras y `TabView` inferior compilado con el SDK de iOS 26.
* **🎨 Estética Sistema Apple Puro:** Interfaz inspirada en *Bolsa*, *Wallet* y *Ajustes* de Apple, con barra de operadores matemáticos acoplada al teclado numérico oficial de iOS y gráficas interactivas **Swift Charts**.
* **🖼️ Icono Multi-Apariencia Nativo:** Variantes nativas para los modos **Claro**, **Oscuro**, **Teñido (`Tinted`)** y **Cristal (`Clear`)** del Home Screen del iPhone.
* **🔔 Notificaciones de Tasa Nueva BCV (`XXX,XX`):** Chequeo periódico en segundo plano (`BGAppRefreshTask`) compatible con cuentas gratuitas en SideStore, enviando alertas en formato simple de 2 decimales cuando se publica la tasa del siguiente día hábil.
* **👤 Beneficiario Opcional en Pago Móvil y Tasa Propia Transversal:** Ahora puedes añadir el nombre del *Beneficiario / Titular* en tus cuentas de Pago Móvil (compatible con pegado inteligente bancario) y elegir cualquiera de las **5 tasas** (*Dólar BCV, Euro BCV, Promedio, USDT y Tasa Propia*) tanto en *Lista de Compras*, *Mercado Pro*, *Vuelto Mixto* como en *Comparador de Precios*, además de fechas exactas con calendario SUDEBAN en alertas BCV.
* **🛒 Nuevo Módulo de Prueba `Valo Mercado Pro` (en Herramientas → Mercado y Lista de Compras):** Integra escáner nativo HD de códigos de barras (`AVFoundation` con Zoom `1x / 1.5x / 2x`, linterna, cambio de lente y enfoque) + lectura por foto (`Vision`), comparativa multi-supermercado (28+ cadenas venezolanas y comercios personalizados), selector de tamaño de texto **`Aa`** (*Compacto, Normal, Amplio y Extra Grande*) y conmutador instantáneo hacia la *Lista Simple* offline.
* **🛠️ Las 5 Herramientas + Tasa Promedio:** Incluye *Tasa Promedio (BCV + USDT)*, *Datos de Pago Móvil* (con los **27 bancos SUDEBAN/BCV**, modos *Solo mis datos* multi-línea y *Datos + Monto*), *Comparador de Precios*, *Vuelto Mixto*, *Mercado Pro / Lista de Compras* y *Proyección Cambiaria*.

### 📲 ¿Qué archivo `.ipa` descargar para SideStore?
* **`Valo-iOS-Lite.ipa` (Recomendado para ahorrar cupo en SideStore):** Usa el mismo Bundle ID `com.carlitos.valoMobile` de tu versión preliminar, por lo que **la reemplaza directamente sin consumir ninguno de tus 3 espacios libres**.
* **`Valo-iOS-Full.ipa` (Con Widgets de Inicio y Bloqueo):** Añade la extensión `ValoWidgetBundle` (Widgets *2×2*, *4×2*, *4×4 con Swift Charts*, *Tabla de Bolsillo*, *Tarjeta de Pago Móvil* y los 3 widgets de *Lock Screen*), ocupando 1 App ID adicional.
