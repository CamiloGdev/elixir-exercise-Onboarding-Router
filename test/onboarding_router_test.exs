defmodule OnboardingRouterTest do
  use ExUnit.Case
  doctest OnboardingRouter

  # ============================================================================
  # TESTS PARA CLÁUSULA 1: Usuario Activo → :noop
  # ============================================================================
  # Estos tests verifican que :active SIEMPRE retorna :noop,
  # independientemente del riesgo o país (incluyendo "CO")

  describe "Regla 1: Usuario :active → :noop" do
    test "usuario activo con riesgo bajo y país cualquiera retorna :noop" do
      event = %{status: :active, risk: :low, country: "US"}
      assert OnboardingRouter.route(event) == :noop
    end

    test "usuario activo con riesgo alto y país cualquiera retorna :noop" do
      event = %{status: :active, risk: :high, country: "MX"}
      assert OnboardingRouter.route(event) == :noop
    end

    test "CASO CRÍTICO: usuario activo de Colombia retorna :noop (NO :audit_required)" do
      # Este test verifica la nota: ":active tiene prioridad sobre CO"
      event = %{status: :active, risk: :low, country: "CO"}
      assert OnboardingRouter.route(event) == :noop
    end

    test "usuario activo de Colombia con riesgo alto retorna :noop" do
      event = %{status: :active, risk: :high, country: "CO"}
      assert OnboardingRouter.route(event) == :noop
    end
  end

  # ============================================================================
  # TESTS PARA CLÁUSULA 2: País Colombia → :audit_required
  # ============================================================================
  # Estos tests verifican que "CO" retorna :audit_required para usuarios NO activos

  describe "Regla 2: País 'CO' (no activo) → :audit_required" do
    test "usuario nuevo de Colombia con riesgo bajo requiere auditoría" do
      # Nota: sin la regla de CO, esto sería :auto_approve
      event = %{status: :new, risk: :low, country: "CO"}
      assert OnboardingRouter.route(event) == :audit_required
    end

    test "usuario nuevo de Colombia con riesgo alto requiere auditoría" do
      # Nota: sin la regla de CO, esto sería :manual_review
      event = %{status: :new, risk: :high, country: "CO"}
      assert OnboardingRouter.route(event) == :audit_required
    end

    test "usuario pendiente de Colombia requiere auditoría" do
      event = %{status: :pending, risk: :medium, country: "CO"}
      assert OnboardingRouter.route(event) == :audit_required
    end

    test "usuario suspendido de Colombia requiere auditoría" do
      event = %{status: :suspended, risk: :low, country: "CO"}
      assert OnboardingRouter.route(event) == :audit_required
    end
  end

  # ============================================================================
  # TESTS PARA CLÁUSULA 3: Nuevo + Bajo Riesgo → :auto_approve
  # ============================================================================
  # Estos tests verifican aprobación automática para :new + :low (excluye CO)

  describe "Regla 3: :new + :low (no CO) → :auto_approve" do
    test "usuario nuevo con riesgo bajo de USA se aprueba automáticamente" do
      event = %{status: :new, risk: :low, country: "US"}
      assert OnboardingRouter.route(event) == :auto_approve
    end

    test "usuario nuevo con riesgo bajo de México se aprueba automáticamente" do
      event = %{status: :new, risk: :low, country: "MX"}
      assert OnboardingRouter.route(event) == :auto_approve
    end

    test "usuario nuevo con riesgo bajo de Argentina se aprueba automáticamente" do
      event = %{status: :new, risk: :low, country: "AR"}
      assert OnboardingRouter.route(event) == :auto_approve
    end
  end

  # ============================================================================
  # TESTS PARA CLÁUSULA 4: Nuevo + Alto Riesgo → :manual_review
  # ============================================================================
  # Estos tests verifican revisión manual para :new + :high (excluye CO)

  describe "Regla 4: :new + :high (no CO) → :manual_review" do
    test "usuario nuevo con riesgo alto de USA requiere revisión manual" do
      event = %{status: :new, risk: :high, country: "US"}
      assert OnboardingRouter.route(event) == :manual_review
    end

    test "usuario nuevo con riesgo alto de México requiere revisión manual" do
      event = %{status: :new, risk: :high, country: "MX"}
      assert OnboardingRouter.route(event) == :manual_review
    end

    test "usuario nuevo con riesgo alto de España requiere revisión manual" do
      event = %{status: :new, risk: :high, country: "ES"}
      assert OnboardingRouter.route(event) == :manual_review
    end
  end

  # ============================================================================
  # TESTS PARA CLÁUSULA 5: Caso por Defecto → :reject
  # ============================================================================
  # Estos tests verifican que combinaciones no contempladas se rechazan

  describe "Regla 5: Caso default → :reject" do
    test "usuario pendiente con riesgo medio se rechaza" do
      event = %{status: :pending, risk: :medium, country: "US"}
      assert OnboardingRouter.route(event) == :reject
    end

    test "usuario suspendido se rechaza" do
      event = %{status: :suspended, risk: :low, country: "MX"}
      assert OnboardingRouter.route(event) == :reject
    end

    test "usuario nuevo con riesgo medio se rechaza (no es :low ni :high)" do
      event = %{status: :new, risk: :medium, country: "AR"}
      assert OnboardingRouter.route(event) == :reject
    end

    test "usuario con status desconocido se rechaza" do
      event = %{status: :unknown, risk: :low, country: "US"}
      assert OnboardingRouter.route(event) == :reject
    end

    test "usuario bloqueado se rechaza" do
      event = %{status: :blocked, risk: :high, country: "PE"}
      assert OnboardingRouter.route(event) == :reject
    end
  end

  # ============================================================================
  # TESTS DE INTEGRACIÓN: Verifican el orden correcto de prioridades
  # ============================================================================

  describe "Verificación de orden de prioridades" do
    test "prioridad: :active > CO (usuario activo de Colombia no requiere auditoría)" do
      # Si el orden fuera incorrecto, esto retornaría :audit_required
      event = %{status: :active, risk: :high, country: "CO"}
      assert OnboardingRouter.route(event) == :noop
    end

    test "prioridad: CO > :new/:low (colombiano nuevo/bajo requiere auditoría, no auto_approve)" do
      # Si CO no tuviera prioridad, esto retornaría :auto_approve
      event = %{status: :new, risk: :low, country: "CO"}
      assert OnboardingRouter.route(event) == :audit_required
    end

    test "prioridad: CO > :new/:high (colombiano nuevo/alto requiere auditoría, no manual_review)" do
      # Si CO no tuviera prioridad, esto retornaría :manual_review
      event = %{status: :new, risk: :high, country: "CO"}
      assert OnboardingRouter.route(event) == :audit_required
    end
  end
end
