# List endpoints take page and per_page. per_page defaults to 25 and cannot exceed 100.
Pagy::OPTIONS[:limit] = 25
Pagy::OPTIONS[:client_limit] = 100
Pagy::OPTIONS[:limit_key] = "per_page"
Pagy::OPTIONS.freeze
