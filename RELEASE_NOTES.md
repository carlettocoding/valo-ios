## 🚀 Valo iOS v1.9.1 — Soporte Pantalla Completa Nativa (Edge-to-Edge) & Liquid Glass

 Corrección de resolución nativa a pantalla completa para todas las diagonales modernas de iPhone (Mini, estándar, Plus, Pro, Pro Max) e iPad, preservando `UILaunchScreen` y permisos de segundo plano en el binario compilado.

### ✨ Qué incluye esta versión (`v1.9.1`)
* **📱 Pantalla Completa Real (Sin franjas negras):** Soporte nativo 100% *edge-to-edge* respetando Dynamic Island, Safe Areas e indicadores inferiores en cualquier tamaño de pantalla Apple.
* **💧 Navegación Inferior con Apple Liquid Glass:** `TabView` nativo de iOS (*Calculadora*, *Herramientas* e *Historial*) compilado con el SDK de iOS 26.
* **🎨 Estética Sistema Apple Puro:** Interfaz inspirada en *Bolsa*, *Wallet* y *Ajustes* de Apple, con barra de operadores matemáticos acoplada al teclado numérico oficial de iOS y gráficas interactivas **Swift Charts**.
* **🖼️ Icono Multi-Apariencia Nativo:** Variantes nativas para los modos **Claro**, **Oscuro**, **Teñido (`Tinted`)** y **Cristal (`Clear`)** del Home Screen del iPhone.
* **🔔 Notificaciones de Tasa Nueva BCV (`XXX,XX`):** Chequeo periódico en segundo plano (`BGAppRefreshTask`) compatible con cuentas gratuitas en SideStore, enviando alertas en formato simple de 2 decimales cuando se publica la tasa del siguiente día hábil.
* **🛠️ Las 5 Herramientas + Tasa Promedio:** Incluye *Tasa Promedio (BCV + USDT)*, *Datos de Pago Móvil* (con los **27 bancos SUDEBAN/BCV**, modos *Solo mis datos* multi-línea y *Datos + Monto*), *Comparador de Precios*, *Vuelto Mixto*, *Lista de Compras y Presupuesto* y *Proyección Cambiaria*.

### 📲 ¿Qué archivo `.ipa` descargar para SideStore?
* **`Valo-iOS-Lite.ipa` (Recomendado para ahorrar cupo en SideStore):** Usa el mismo Bundle ID `com.carlitos.valoMobile` de tu versión preliminar, por lo que **la reemplaza directamente sin consumir ninguno de tus 3 espacios libres**.
* **`Valo-iOS-Full.ipa` (Con Widgets de Inicio y Bloqueo):** Añade la extensión `ValoWidgetBundle` (Widgets *2×2*, *4×2*, *4×4 con Swift Charts*, *Tabla de Bolsillo*, *Tarjeta de Pago Móvil* y los 3 widgets de *Lock Screen*), ocupando 1 App ID adicional.
