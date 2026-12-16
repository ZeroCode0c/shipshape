# Python

Pytest sigue siendo el ejecutor. Encima van Hypothesis para propiedades y estado y,
opcionalmente, mutmut y CrossHair.

```bash
uv add --dev pytest hypothesis            # base
uv add --dev mutmut "hypothesis[crosshair]"  # opcional, uso manual
```

`.gitignore`: `.hypothesis/`, `mutants/`.

## Perfiles: CI determinista, búsqueda larga en local

`tests/conftest.py`:

```python
import os
from hypothesis import settings

settings.register_profile("ci", derandomize=True, max_examples=100, deadline=None, print_blob=True)
settings.register_profile("dev", max_examples=200)
settings.register_profile("deep", max_examples=20_000, deadline=None)
settings.load_profile(os.environ.get("HYPOTHESIS_PROFILE", "dev"))
```

- CI: `HYPOTHESIS_PROFILE=ci pytest`. `make fuzz`: `HYPOTHESIS_PROFILE=deep pytest`.
- `print_blob=True` imprime un `@reproduce_failure(...)` para repetir exactamente un fallo del CI.

## Propiedades

```python
from hypothesis import example, given, strategies as st

@given(st.text())
@example("")            # regresión fijada: un contraejemplo que ya falló
@example("a\nb")
def test_roundtrip(s):
    assert decode(encode(s)) == s
```

- Un contraejemplo encontrado se queda como `@example(...)`. La base de datos de
  `.hypothesis/` es local y no cuenta como regresión.
- Si necesitas `assume()` o `.filter()` a menudo, construye el generador de otra forma
  (`st.builds`, `st.composite`).

## Estado: `RuleBasedStateMachine`

```python
from hypothesis import strategies as st
from hypothesis.stateful import RuleBasedStateMachine, invariant, precondition, rule

class QueueModel(RuleBasedStateMachine):
    def __init__(self):
        super().__init__()
        self.q, self.model = Queue(), []

    @rule(v=st.integers())
    def push(self, v):
        self.q.push(v)
        self.model.append(v)

    @precondition(lambda self: self.model)
    @rule()
    def pop(self):
        assert self.q.pop() == self.model.pop(0)

    @invariant()
    def same_len(self):
        assert len(self.q) == len(self.model)

TestQueue = QueueModel.TestCase
```

Usa `Bundle` cuando las operaciones crean cosas a las que otras operaciones hacen
referencia (conexiones, archivos, ids).

## CrossHair (opcional)

```python
@settings(backend="crosshair")
@given(st.integers(), st.integers())
def test_calculate(x, y):
    assert calculate(x, y) > 0
```

Úsalo solo en funciones puras con ramas que dependen de condiciones concretas. Es lento
y no sirve con E/S ni extensiones en C. No va en CI por defecto.

## Mutación: mutmut

```bash
mutmut run          # configuración en [tool.mutmut] de pyproject.toml
mutmut results      # lista los supervivientes
```

Pásalo sobre los módulos críticos antes de una release, no en CI.

## Además

- Aislamiento: `tmp_path` y `monkeypatch.setenv("HOME", str(tmp_path))`, y el reloj
  inyectado.
- Para fuzzing guiado por cobertura sobre los mismos tests de Hypothesis existe
  HypoFuzz. Solo merece la pena en proyectos con parsers o protocolos importantes.
