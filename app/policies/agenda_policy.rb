class AgendaPolicy < ApplicationPolicy
  def index?
    true
  end

  def integration_config?
    true
  end

  def show?
    true
  end

  def create?
    true
  end

  def update?
    true
  end

  def destroy?
    true
  end
end
