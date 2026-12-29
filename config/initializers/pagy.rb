# frozen_string_literal: true

# Pagy Initializer
# Use Pagy::OPTIONS directly instead of the deprecated Pagy.options

Pagy::OPTIONS[:limit] = 25
Pagy::OPTIONS[:client_limit] = 100
Pagy::OPTIONS[:overflow] = :empty_page
