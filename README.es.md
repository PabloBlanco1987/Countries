# Countries

[English](README.md) | Español

Una app de iOS con dos pantallas en SwiftUI: un campo de búsqueda que lista los países cuyo nombre coincide con lo que escribes, y un detalle (bandera, nombres, región, capital, población, idiomas).

## La API

[REST Countries](https://restcountries.com) v5. Exige una clave en cada petición (`Authorization: Bearer <clave>`) y el plan gratuito permite 1000 peticiones al mes, así que la app hace debounce al escribir y pide una página con solo los campos que usa. El detalle reutiliza el país de la lista y no hace ninguna petición.

## Cómo ejecutarla

1. Consigue una clave gratuita en <https://restcountries.com/sign-up>.
2. `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig` y pon la clave tras el signo igual, sin comillas.
3. Abre `Countries.xcodeproj` y ejecuta el esquema `Countries` en un simulador de iPhone.

Sin clave la app arranca pero muestra la pantalla "Missing API Key". Sin dependencias de terceros. Compilada con Xcode 27.2 (y 26.6). La versión mínima es iOS 18.6, la más antigua en la que he pasado los tests.

## Tests

```bash
xcodebuild test \
  -project Countries.xcodeproj \
  -scheme Countries \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  DIAGNOSE_MISSING_TARGET_DEPENDENCIES=YES_ERROR
```

Pon el nombre de un simulador que tengas. El último argumento es opcional: convierte en error un import que rompe las reglas de módulos, también en compilaciones incrementales. 138 tests, ninguno necesita clave ni red. Domain se prueba con repositorios escritos a mano; Data con un cliente de red falso, un stub de `URLProtocol` y JSON grabado; los view models con un reloj manual. El tiempo se inyecta, así que los 5 minutos y el debounce de 350 ms se comprueban sin esperar.

## Decisiones principales

- **Arquitectura:** Data, Domain y Presentation son tres módulos de un paquete local (`Packages/CountriesKit`). `Package.swift` declara las dependencias (Data y Presentation dependen de Domain, Domain de nada). `CompositionRoot.swift` es el único fichero que conoce los tres. MVVM con view models `@Observable`.
- **Caché:** `DefaultCountryRepository` guarda cada consulta en una `TTLCache` (un actor) durante 5 minutos. Una entrada válida responde sin tocar la red; una caducada se refresca desde la API. La clave es la consulta normalizada (" Spain " y "spain" comparten entrada). Los resultados vacíos se guardan, los errores no. La caché HTTP está desactivada, así que solo hay una.
- **Cancelación:** `SearchViewModel` tiene como mucho una tarea de búsqueda. Una consulta nueva la cancela, debounce incluido, y `URLSession` cancela la petición. Todo resultado, o error, pasa por un único `guard !Task.isCancelled`, así que una búsqueda sustituida nunca llega a la pantalla.
- **Swift 6** en modo de lenguaje completo, sin `@unchecked Sendable`.

Más detalle en [ARCHITECTURE.es.md](ARCHITECTURE.es.md).

## Limitaciones

Las dos cachés (resultados y banderas) viven en memoria y no tienen límite. Una búsqueda devuelve una página de hasta 100 países, sin paginar. La clave acaba en el `Info.plist`, donde puede leerla cualquiera que tenga la app.
