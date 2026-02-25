# Pagy 43.2 Initializer
# Use Pagy.options (the modern Pagy 43 way) instead of Pagy::DEFAULT

Pagy.options[:limit] = 25
Pagy.options[:client_max_limit] = 100
Pagy.options[:max_pages] = 1000
Pagy.options[:overflow] = :empty_page
