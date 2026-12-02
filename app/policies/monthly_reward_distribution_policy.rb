# frozen_string_literal: true

class MonthlyRewardDistributionPolicy < ApplicationPolicy
  def index?
    superadmin?
  end

  def create?
    superadmin?
  end

  def tiers?
    superadmin?
  end

  def retry?
    superadmin?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      user&.superadmin? ? scope.all : scope.none
    end
  end

  private

  def superadmin?
    user&.superadmin? || false
  end
end
