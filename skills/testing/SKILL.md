---
name: testing
description: Heurísticas para escribir pruebas que buscan errores en lugar de confirmar lo que ya se esperaba (propiedades, pruebas de estado, fuzzing, contraejemplos como regresión, CI determinista, mutación). Úsala al escribir, ampliar o revisar tests; al arreglar un bug (primero el test que lo reproduce); al diseñar código con estado (conexiones, sincronización, cachés, colas, deshacer) o parsers, serializadores, validadores y transformaciones; y cuando el usuario mencione property-based testing, Hypothesis, rapid, fuzzing, CrossHair o mutation testing.
---

# testing: que los tests busquen el error

Un test de ejemplos solo comprueba los casos que se le ocurrieron a quien escribió el
código, que es justo quien no vio el error. Estas reglas cambian la pregunta de "¿qué
casos pruebo?" a "¿qué tiene que cumplirse siempre?" y dejan que la máquina busque el
contraejemplo. Detalle por lenguaje: [references/go.md](references/go.md) y
[references/python.md](references/python.md).

## 1. Antes de escribir un test: ¿cuál es el oráculo?

Decide primero cómo sabe el test que el resultado es incorrecto. En orden de preferencia:

| Patrón | Se cumple cuando… | Ejemplos |
|---|---|---|
| Ida y vuelta | `decode(encode(x)) == x` | parsers, serialización, rutas, escapes, i18n |
| Idempotencia | `f(f(x)) == f(x)` | normalizar, formatear, migrar, `apply` dos veces |
| Invariante | algo se conserva tras cualquier operación | sin duplicados, ordenado, suma constante, sin colisiones |
| Referencia | coincide con una versión simple, lenta u obvia | algoritmo optimizado contra uno ingenuo, o contra la versión anterior |
| Metamórfica | transformar la entrada cambia la salida de forma conocida | reordenar la entrada no cambia el resultado; añadir un filtro devuelve un subconjunto |
| Deshacer | `undo(do(s)) == s` | renombrados, ediciones, transacciones |
| No revienta | cualquier entrada da un resultado o un error controlado | fuzzing de todo lo que lee datos de fuera |

- Si el test calcula el resultado esperado con el mismo código que prueba, no prueba nada.
- Los ejemplos siguen sirviendo para documentar un comportamiento exacto y para fijar
  regresiones. Las propiedades los complementan, no los sustituyen.
- Si no encuentras ninguna propiedad, suele ser señal de que la especificación no está
  clara. Pregunta antes de inventarla.

## 2. Reglas

1. **Bug → test que falla → arreglo.** Primero un test mínimo que reproduce el bug y
   falla, y después el arreglo. Si el bug lo encontró una propiedad o un fuzzer, el caso
   reducido se queda como test explícito.
2. **Los contraejemplos van al repo.** El corpus del fuzzer (`testdata/fuzz/` en Go) y
   los casos fijados (`@example` en Hypothesis) se commitean. Las cachés locales
   (`.hypothesis/`) no cuentan como regresión y van en `.gitignore`.
3. **Estado → modelo + operaciones + invariantes.** Cuando el código guarda estado, el
   test define un modelo simple (un mapa, una lista), las operaciones posibles y las
   invariantes, y deja que la herramienta genere secuencias. El modelo y el sistema
   real deben coincidir después de cada paso, no solo al final.
4. **Generadores del dominio real.** Incluye los bordes: vacío, un elemento, duplicados,
   límites numéricos, Unicode, espacios y saltos de línea en nombres y rutas, mayúsculas
   y minúsculas. Si descartas muchas entradas (`assume`/filtros), construye el generador
   de otra forma.
5. **CI determinista y rápido.** En CI las propiedades usan una semilla fija o
   `derandomize` y un presupuesto pequeño. El fuzzing en CI solo reproduce el corpus. Las
   búsquedas largas se lanzan en local (`make fuzz`). Si un test aleatorio falla, no se
   relanza hasta que salga verde: se reproduce con su semilla y se arregla.
6. **Tests aislados.** `HOME` y `XDG_*` temporales, directorios temporales, sin red y sin
   reloj real: inyecta el tiempo y los servicios externos. Ningún test toca los datos
   reales del usuario.
7. **La cobertura no es el objetivo.** Ejecutar todas las líneas no significa comprobar
   nada. Para medir si los tests detectan errores, usa mutación (regla 8).
8. **Mutación de vez en cuando, no en CI.** Pásala sobre los módulos críticos antes de
   una release o tras un refactor grande. Si un mutante sobrevive, falta una aserción o
   el mutante es equivalente (no cambia el comportamiento). No persigas el 100 %.
9. **Ejecución simbólica solo donde encaja.** CrossHair y similares sirven para
   funciones puras con ramas que dependen de condiciones aritméticas o lógicas
   concretas. Con E/S, red o bibliotecas nativas, mejor propiedades normales.

## 3. Makefile

```
make test       rápido y determinista, lo que corre el CI (incluye el corpus de fuzzing)
make fuzz       búsqueda larga en local (fuzzing o propiedades con muchos ejemplos)
make mutate     mutación sobre los módulos críticos (manual, antes de releases)
```

`CONTRIBUTING.md` explica cómo lanzar `make fuzz` y `make mutate` y dónde se guardan los
contraejemplos.

## 4. Qué decirle al usuario

Cuando añadas propiedades o pruebas de estado, di qué propiedad comprueba cada una y qué
no cubre. Una propiedad débil que pasa da una falsa sensación de seguridad.
