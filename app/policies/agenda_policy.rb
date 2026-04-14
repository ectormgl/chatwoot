class AgendaPolicy < ApplicationPolicy
  def index?
    true
  end

  def integration_config?
    true
  end
end
