email = ENV.fetch("HR_MANAGER_EMAIL")
password = ENV.fetch("HR_MANAGER_PASSWORD")

actor = User.find_or_initialize_by(email: email)
if actor.new_record?
  actor.name = "HR Manager"
  actor.password = password
  actor.role = "hr_manager"
  actor.save!
end

WorkforceSeed.call(count: 10_000, actor: actor)
