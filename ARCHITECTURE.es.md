# Notas de arquitectura

[English](ARCHITECTURE.md) | Español

Detalle de las decisiones que resume el [README](README.es.md).

## Arquitectura

Las tres capas de Clean Architecture son tres módulos de un paquete local de Swift, `Packages/CountriesKit`: `CountriesDomain`, `CountriesData` y `CountriesPresentation`. He preferido módulos a carpetas porque las carpetas son solo una convención, mientras que `Package.swift` declara las dependencias: Data y Presentation dependen de Domain, y Domain no depende de nada. Una compilación limpia falla si un módulo importa otro que no ha declarado. Una incremental puede dejar pasar el import con un aviso, porque el otro módulo ya está compilado, y el último argumento del comando de tests convierte ese aviso en un error.

El target de la app solo junta las piezas. `CompositionRoot.swift` es el único fichero que importa los tres módulos, y monta el grafo entero una sola vez, al arrancar.

En el dominio, `SearchCountriesUseCase` hace dos cosas. Ordena los resultados, poniendo primero los nombres que empiezan por el texto, y lanza un error en vez de devolverlos si la búsqueda se canceló mientras el repositorio respondía. Recibe una `SearchQuery`, que solo se puede crear con un texto al que le queden 2 caracteres o más tras recortarle los espacios y pasarlo a minúsculas. Una sola letra coincide con demasiados países, y gastaría una petición con la primera tecla de cada búsqueda.

La capa de datos tiene un solo `SessionManager` y un solo `NetworkClient` para toda la app, creados una vez en `CompositionRoot` y compartidos por los dos repositorios. `SessionManager` es el dueño de la `URLSession`, de la URL base y de la clave, y `DefaultNetworkClient` convierte los códigos de estado en errores y decodifica el cuerpo. La imagen de la bandera es la única descarga que no es una llamada a la API. Viene de `flags.restcountries.com`, un servidor público, y aun así pasa por ese cliente y esa sesión, como un simple GET que no lleva la clave. Por eso no he usado `AsyncImage`, que se habría saltado el cliente y la caché. La bandera tiene un repositorio propio, `DefaultFlagImageRepository`, pero no un caso de uso, porque no había ninguna regla que poner en él.

La presentación es MVVM. `SearchViewModel` y `CountryDetailViewModel` son clases `@Observable` en el actor principal, y las vistas pintan su estado. Una búsqueda que falla le llega a la vista como uno de cuatro errores de dominio (sin conexión, demasiadas peticiones, clave rechazada, servicio no disponible) y la vista elige las palabras. Todos ofrecen "Try Again" menos el de la clave rechazada, porque volver a buscar daría la misma respuesta.

## Caché

`DefaultCountryRepository` guarda el resultado de cada consulta en una `TTLCache` durante 5 minutos. Si buscas "spain", borras el campo y vuelves a buscar "spain" antes de que pasen, la segunda búsqueda no toca la red. Pasados los 5 minutos vuelve a la API, y el resultado nuevo sustituye al antiguo. La clave de cada entrada es la `SearchQuery`, que ya está normalizada: " Spain " y "spain" comparten entrada.

Un resultado vacío se guarda como cualquier otro. Un error no, porque un error guardado impediría que el siguiente intento llegara a la red.

`TTLCache` es un actor. Mide el tiempo con `ContinuousClock` y no con la fecha del dispositivo, que se puede cambiar mientras una entrada sigue viva.

He desactivado la caché HTTP (la `URLSession` es efímera y su `urlCache` es `nil`) porque quería una sola caché, con una caducidad que pudiera probar.

Las imágenes de las banderas tienen una segunda `TTLCache`, con la URL como clave y los mismos 5 minutos.

## Concurrencia

`SearchViewModel` tiene como mucho una tarea de búsqueda. Cuando el texto pasa a ser una consulta distinta, cancela esa tarea y empieza otra. El debounce va dentro de la tarea, que empieza esperando 350 ms, así que una pulsación cancela la espera o la petición, lo que la tarea estuviera haciendo en ese momento. Escribir "portugal" sin pausas envía una sola petición. Añadir un espacio al final no envía ninguna, porque la consulta es la misma.

La cancelación llega hasta el final, y `URLSession` cancela la petición en curso. Aun así, una búsqueda cancelada puede terminar, porque su respuesta puede estar ya de camino cuando se pulsa la siguiente tecla. Dos cosas impiden que llegue a la pantalla. Los resultados antiguos se quitan en cuanto cambia el texto, no cuando llegan los nuevos. Y todo lo que devuelve una búsqueda, sean resultados o un error, pasa por un único `guard !Task.isCancelled` antes de asignarse al estado. El `guard` y `cancel()` se ejecutan los dos en el actor principal, sin ningún `await` entre la comprobación y la asignación, así que la búsqueda no puede ser sustituida entre medias.

Compruebo la cancelación y no el texto. Si escribes "spain", luego "france" y luego "spain" otra vez, la primera búsqueda coincide con el texto actual, y comparar textos la dejaría pasar.

En el detalle, la bandera se carga en un `.task`. Si vuelves atrás antes de que llegue, la descarga se cancela. Si falla, la pantalla enseña el emoji de la bandera que venía con los resultados de la búsqueda.

Todo el proyecto compila en el modo de lenguaje de Swift 6, sin ningún `@unchecked Sendable` ni `nonisolated(unsafe)`.

## Limitaciones

La clave queda fuera del repositorio, pero no fuera de la app. La compilación la copia de `Config/Secrets.xcconfig`, que git ignora, al `Info.plist`, donde la lee `AppConfiguration` y donde también puede leerla cualquiera que tenga la app.

Las dos cachés viven en memoria y no tienen límite de tamaño. Se pierden al cerrar la app.

Una búsqueda devuelve una página de hasta 100 países y no he paginado. Si coinciden más, la lista se corta ahí.
