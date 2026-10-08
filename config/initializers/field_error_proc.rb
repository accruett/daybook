# Don't wrap invalid fields in <div class="field_with_errors">: it breaks Bootstrap's
# `.is-invalid ~ .invalid-feedback` styling. Views mark invalid fields themselves.
Rails.application.config.action_view.field_error_proc = proc { |html_tag, _instance| html_tag }
