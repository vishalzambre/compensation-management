class User < ApplicationRecord
  devise :database_authenticatable, :validatable

  validates :name, presence: true
  validates :role, presence: true

  def hr_manager?
    role == "hr_manager"
  end
end
