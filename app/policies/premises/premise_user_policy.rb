module Premises
  class PremiseUserPolicy < ApplicationPolicy
    def index?
      user.super_admin? || user.admin? || user_is_premise_admin?
    end

    def show?
      user.super_admin? || user.admin? || user_is_premise_admin? || record.user_id == user.id
    end

    def create?
      user.super_admin? || user.admin? || user_is_premise_admin?
    end

    def create_member?
      user.super_admin? || user.admin? || user_is_premise_admin?
    end

    def update?
      user.super_admin? || user.admin? || user_is_premise_admin?
    end

    def destroy?
      user.super_admin? || user.admin? || user_is_premise_admin?
    end

    private

    def user_is_premise_admin?
      premise = record.is_a?(PremiseUser) ? record.premise : record
      return false unless premise.is_a?(Premise)
      
      premise.premise_users.exists?(user_id: user.id, role: ['admin', 'owner'])
    end
  end
end
