# Go

## Fuzzing nativo (`go test -fuzz`)

Para cualquier cosa que lea datos de fuera: parsers, decodificadores, nombres de
archivo, argumentos, protocolos.

```go
func FuzzParse(f *testing.F) {
	for _, s := range []string{"", "a", "a b", "ñ/ü", "../x"} {
		f.Add(s) // semillas: casos normales y bordes conocidos
	}
	f.Fuzz(func(t *testing.T, s string) {
		v, err := Parse(s)
		if err != nil {
			return // un error controlado es válido; un panic no
		}
		v2, err := Parse(v.String()) // ida y vuelta
		if err != nil || !reflect.DeepEqual(v, v2) {
			t.Fatalf("round trip: %q -> %v -> %v (%v)", s, v, v2, err)
		}
	})
}
```

- `go test ./...` ejecuta solo las semillas y el corpus de `testdata/fuzz/FuzzParse/`.
  Es determinista y es lo que corre el CI.
- Búsqueda en local: `go test -run='^$' -fuzz='^FuzzParse$' -fuzztime=5m ./pkg`
  (`-fuzz` tiene que coincidir con un solo objetivo por paquete).
- Cuando falla, Go guarda la entrada en `testdata/fuzz/FuzzParse/<hash>`. **Commitéala**:
  desde ese momento es un test de regresión.
- `make fuzz` recorre los objetivos uno a uno con un `-fuzztime` corto cada uno.

## Propiedades y estado: `pgregory.net/rapid`

```go
func TestSortProps(t *testing.T) {
	rapid.Check(t, func(t *rapid.T) {
		xs := rapid.SliceOf(rapid.Int()).Draw(t, "xs")
		got := MySort(slices.Clone(xs))
		if !slices.IsSorted(got) || len(got) != len(xs) {
			t.Fatalf("not a sorted permutation: %v -> %v", xs, got)
		}
	})
}
```

Estado: el modelo vive junto al sistema real y `t.Repeat` genera secuencias de
operaciones. La clave `""` se ejecuta después de cada paso y comprueba las invariantes.

```go
func TestQueueModel(t *testing.T) {
	rapid.Check(t, func(t *rapid.T) {
		q, model := NewQueue(), []int{}
		t.Repeat(map[string]func(*rapid.T){
			"push": func(t *rapid.T) {
				v := rapid.Int().Draw(t, "v")
				q.Push(v)
				model = append(model, v)
			},
			"pop": func(t *rapid.T) {
				if len(model) == 0 {
					t.Skip("empty")
				}
				if got := q.Pop(); got != model[0] {
					t.Fatalf("pop = %d, model %d", got, model[0])
				}
				model = model[1:]
			},
			"": func(t *rapid.T) {
				if q.Len() != len(model) {
					t.Fatalf("len = %d, model %d", q.Len(), len(model))
				}
			},
		})
	})
}
```

- Por defecto prueba 100 casos. `-rapid.checks=10000` para una búsqueda larga en local.
- Cuando falla, rapid reduce el caso e imprime cómo reproducirlo (`-rapid.seed` o
  `-rapid.failfile`). Pasa el caso reducido a un test normal antes de arreglar el bug.

## Mutación: gremlins

```bash
go install github.com/go-gremlins/gremlins/cmd/gremlins@latest
gremlins unleash ./internal/core     # solo módulos críticos
```

Los mutantes `LIVED` son los que importan: o falta una aserción o el mutante es
equivalente. Usa `NOT COVERED` como lista de código sin probar, no como objetivo.

## Además

- CI: `go test -race -count=1 ./...`.
- Aislamiento: `t.TempDir()`, `t.Setenv("HOME", t.TempDir())`, y el reloj inyectado
  (`now func() time.Time`).
