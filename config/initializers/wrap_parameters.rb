# The API contract uses a flat JSON body. Do not nest it under the controller name.
ActiveSupport.on_load(:action_controller) do
  wrap_parameters false
end
