# Authorization for the single HR manager role.
#
# A signed-in user whose role is "hr_manager" can manage every resource.
# Anyone else, including a signed-out request, is denied.
class Ability
  include CanCan::Ability

  def initialize(user)
    return if user.blank? || !user.hr_manager?

    can :manage, :all
  end
end
