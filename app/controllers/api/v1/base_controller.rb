module Api
    module V1
        class BaseController < ApplicationController
            include ApiResponders
            before_action :authenticate_user!

            private

            def respond_with(resource, options = {})
              if resource.errors.empty?
                render_success(data: resource, **options)
              else
                render_error(errors: resource.errors.full_messages)
              end
            end
        end
    end
end
