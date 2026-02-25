module Api
  module V1
    module Premises
      class PremisesController < BaseController
        before_action :set_premise, only: [:show, :update, :destroy, :restore, :force_delete]

        def index
          authorize Premise, policy_class: ::Premises::PremisePolicy
          
          # Use Policy Scope
          scope = policy_scope(Premise, policy_scope_class: ::Premises::PremisePolicy::Scope)
          
          # Filtering
          scope = scope.where("name ILIKE ?", "%#{params[:q]}%") if params[:q].present?
          
          # Visibility Filter
          if params[:status] == 'archived'
            scope = scope.where.not(deleted_at: nil)
          elsif params[:status] == 'all'
            # No filter on deleted_at
          else
            scope = scope.where(deleted_at: nil)
          end

          # Activity Filter
          if params[:active_status] == 'active'
            scope = scope.where(active_status: true)
          elsif params[:active_status] == 'inactive'
            scope = scope.where(active_status: false)
          end

          # Sorting
          sort_by = params[:sort_by] || 'created_at'
          sort_order = params[:sort_order] || 'desc'
          scope = scope.order(sort_by => sort_order)

          # Pagination
          @pagy, @premises = pagy(scope, limit: params[:per_page] || 10)
          
          render_success(
            data: @premises.map { |p| premise_payload(p) },
            meta: pagy_metadata(@pagy)
          )
        end

        def show
          authorize @premise, policy_class: ::Premises::PremisePolicy
          render_success(data: premise_payload(@premise))
        end

        def create
          @premise = Premise.new(premise_params)
          authorize @premise, policy_class: ::Premises::PremisePolicy
          
          if @premise.save
            # Automatically assign the creator as owner
            @premise.premise_users.create(user: current_user, role: :owner)
            render_success(data: premise_payload(@premise), status: :created)
          else
            render_error(errors: @premise.errors.full_messages)
          end
        end

        def update
          authorize @premise, policy_class: ::Premises::PremisePolicy
          if @premise.update(premise_params)
            render_success(data: premise_payload(@premise))
          else
            render_error(errors: @premise.errors.full_messages)
          end
        end

        def destroy
          authorize @premise, policy_class: ::Premises::PremisePolicy
          if @premise.update(deleted_at: Time.current)
            render_success(message: "Premise archived successfully")
          else
            render_error(errors: @premise.errors.full_messages)
          end
        end

        def restore
          authorize @premise, policy_class: ::Premises::PremisePolicy
          if @premise.update(deleted_at: nil)
            render_success(message: "Premise restored successfully", data: premise_payload(@premise))
          else
            render_error(errors: @premise.errors.full_messages)
          end
        end

        def force_delete
          authorize @premise, policy_class: ::Premises::PremisePolicy
          @premise.destroy!
          render_success(message: "Premise permanently deleted")
        end

        private

        def set_premise
          # Support lookup by public_id or slug or id
          @premise = Premise.find_by(public_id: params[:id]) ||
                     Premise.find_by(slug: params[:id]) ||
                     Premise.find_by(id: params[:id])

          render_error(message: "Premise not found", status: :not_found) unless @premise
        end

        def premise_params
          params.require(:premise).permit(:name, :slug, :description, :active_status, :webhook_url)
        end

        def premise_payload(premise)
          # Determine the user's role in the context of this premise
          role = if current_user.super_admin?
                   'super_admin'
                 elsif current_user.admin?
                   'admin'
                 else
                   # Look up the specific assignment for this premise
                   assignment = premise.premise_users.find_by(user_id: current_user.id)
                   "premise_#{assignment.role}" if assignment
                 end

          {
            id: premise.id,
            public_id: premise.public_id,
            slug: premise.slug,
            name: premise.name,
            description: premise.description,
            active_status: premise.active_status,
            payment_status: premise.payment_status,
            webhook_url: premise.webhook_url,
            deleted_at: premise.deleted_at,
            created_at: premise.created_at,
            updated_at: premise.updated_at,
            current_user_role: role
          }
        end
      end
    end
  end
end
