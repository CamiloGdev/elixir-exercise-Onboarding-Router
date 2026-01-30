# OnboardingRouter - Microservicio de Validación de Usuarios

## Estructura del Evento de Entrada
# Cada evento es un mapa que tiene la siguiente forma:

#     %{
#       status: atom(),   # Estado del usuario: :new, :active, etc.
#       risk: atom(),     # Nivel de riesgo: :low, :high, etc.
#       country: String.t() # Código del país: "CO", "US", "MX", etc.
#     }

# Orden de evaluación

# | Prioridad | Status   | Risk   | Country | Resultado        |
# |-----------|----------|--------|---------|------------------|
# | 1         | :active  | *any*  | *any*   | :noop            |
# | 2         | *any*    | *any*  | "CO"    | :audit_required  |
# | 3         | :new     | :low   | *any*   | :auto_approve    |
# | 4         | :new     | :high  | *any*   | :manual_review   |
# | 5         | *default*| *any*  | *any*   | :reject          |

## Justificación del Orden

# 1. **`:active` primero**: La nota especifica que los usuarios activos NO deben
#    pasar por auditoría de "CO". Por lo tanto, esta regla tiene la mayor prioridad.

# 2. **`"CO"` segundo**: Después de filtrar usuarios activos, Colombia requiere
#    auditoría obligatoria independientemente del status o risk.

# 3. **`:new` + `:low` tercero**: Aprobación automática para nuevos usuarios de bajo riesgo.

# 4. **`:new` + `:high` cuarto**: Revisión manual para nuevos usuarios de alto riesgo.

# 5. **Default último**: Cualquier combinación no contemplada se rechaza.

# Retornar un átomo que represente la acción a tomar:

#   - `:noop` - No hacer nada (usuario activo)
#   - `:audit_required` - Requiere auditoría (usuarios de Colombia, excepto activos)
#   - `:auto_approve` - Aprobación automática (nuevo + bajo riesgo)
#   - `:manual_review` - Revisión manual (nuevo + alto riesgo)
#   - `:reject` - Rechazar (caso por defecto)

## Ejemplos

# Usuario activo - no hacer nada, incluso si es de Colombia
# OnboardingRouter.route(%{status: :active, risk: :high, country: "CO"})
# :noop

# Usuario de Colombia (no activo) - requiere auditoría
# OnboardingRouter.route(%{status: :new, risk: :low, country: "CO"})
# :audit_required

# Usuario nuevo de bajo riesgo (no Colombia)
# OnboardingRouter.route(%{status: :new, risk: :low, country: "US"})
# :auto_approve

# Usuario nuevo de alto riesgo (no Colombia)
# OnboardingRouter.route(%{status: :new, risk: :high, country: "MX"})
# :manual_review

# Cualquier otro caso
# OnboardingRouter.route(%{status: :pending, risk: :medium, country: "AR"})
# :reject

defmodule OnboardingRouter do
  def route(%{status: :active, risk: _risk, country: _country}) do
    :noop
  end

  def route(%{status: _status, risk: _risk, country: "CO"}) do
    :audit_required
  end

  def route(%{status: :new, risk: :low, country: _country}) do
    :auto_approve
  end

  def route(%{status: :new, risk: :high, country: _country}) do
    :manual_review
  end

  def route(_event) do
    :reject
  end
end
