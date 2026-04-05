# frozen_string_literal: true

# Pagy Initializer
# Use Pagy::OPTIONS directly instead of the deprecated Pagy.options

Pagy::OPTIONS[:limit] = 25
Pagy::OPTIONS[:client_max_limit] = 100
Pagy::OPTIONS[:max_pages] = 1000
Pagy::OPTIONS[:overflow] = :empty_page
