module Api
  module V1
    module Premises
      class PremiseAssignmentsController < BaseController
        before_action :set_assignment, only: [:show, :update, :destroy]

        def index
          # Allow filtering by premise_id (id or public_id)
          scope = PremiseUser.all
          
          if params[:premise_id].present?
            premise = Premise.find_by(public_id: params[:premise_id]) || Premise.find_by(id: params[:premise_id])
            
            if premise
              scope = scope.where(premise_id: premise.id)
              authorize premise, :index?, policy_class: ::Premises::PremiseUserPolicy
            else
              render_error(message: "Premise not found", status: :not_found)
              return
            end
          else
            authorize PremiseUser, policy_class: ::Premises::PremiseUserPolicy
          end

          # Filtering by user name or email
          if params[:q].present?
            scope = scope.joins(:user).where("users.name ILIKE :q OR users.email ILIKE :q", q: "%#{params[:q]}%")
          end

          # Role Filtering
          if params[:role].present? && params[:role] != "all"
            scope = scope.where(role: params[:role])
          end

          # Sorting
          sort_by = params[:sort_by] || 'created_at'
          sort_order = params[:sort_order] || 'desc'
          
          if sort_by == 'name'
            scope = scope.joins(:user).order("users.name #{sort_order}")
          else
            scope = scope.order(sort_by => sort_order)
          end

          # Pagination
          @pagy, @assignments = pagy(scope, limit: params[:per_page] || 10)

          render_success(
            data: @assignments.map { |a| assignment_payload(a) },
            meta: pagy_metadata(@pagy)
          )
        end

        def create_member
          premise = Premise.find_by(public_id: params[:premise_id]) || Premise.find_by(id: params[:premise_id])
          
          if premise.nil?
            render_error(message: "Premise not found", status: :not_found)
            return
          end

          # Pundit check - can the current user create a member for this premise?
          authorize premise, :create_member?, policy_class: ::Premises::PremiseUserPolicy

          ActiveRecord::Base.transaction do
            @user = User.new(member_user_params)
            # Default role for new users created this way is member
            @user.role = :member 
            
            if @user.save
              @assignment = PremiseUser.new(
                premise: premise,
                user: @user,
                role: params[:role] || :member
              )
              
              if @assignment.save
                render_success(
                  message: "Member created and assigned successfully",
                  data: assignment_payload(@assignment),
                  status: :created
                )
              else
                render_error(errors: @assignment.errors.full_messages)
                raise ActiveRecord::Rollback
              end
            else
              render_error(errors: @user.errors.full_messages)
              raise ActiveRecord::Rollback
            end
          end
        rescue Pundit::NotAuthorizedError
          render_error(message: "You are not authorized to create members for this premise", status: :forbidden)
        end

        def available_users
          premise = Premise.find_by(public_id: params[:premise_id]) || Premise.find_by(id: params[:premise_id])
          
          if premise.nil?
            render_error(message: "Premise not found", status: :not_found)
            return
          end

          # Users with role member who are not in this premise
          scope = User.where(role: :member)
                      .where.not(id: premise.users.select(:id))

          if params[:q].present?
            scope = scope.where("name ILIKE :q OR email ILIKE :q OR phone_number ILIKE :q", q: "%#{params[:q]}%")
          end

          # Sorting
          sort_by = params[:sort_by] || 'created_at'
          sort_order = params[:sort_order] || 'desc'
          scope = scope.order(sort_by => sort_order)

          @users = scope.all

          render_success(
            data: @users.map { |u| { id: u.id, name: u.name, email: u.email, phone_number: u.phone_number, role: u.role } }
          )
        end

        def show
          authorize @assignment, policy_class: ::Premises::PremiseUserPolicy
          render_success(data: assignment_payload(@assignment))
        end

        def create
          # Support lookup by public_id if premise_id is a string
          if params[:premise_assignment][:premise_id].is_a?(String)
            premise = Premise.find_by(public_id: params[:premise_assignment][:premise_id])
            params[:premise_assignment][:premise_id] = premise&.id
          end

          # Support lookup by email
          if params[:premise_assignment][:email].present?
            user = User.find_by(email: params[:premise_assignment][:email])
            params[:premise_assignment][:user_id] = user&.id
          end

          @assignment = PremiseUser.new(assignment_params)
          authorize @assignment, policy_class: ::Premises::PremiseUserPolicy
          
          if @assignment.save
            render_success(data: assignment_payload(@assignment), status: :created)
          else
            render_error(errors: @assignment.errors.full_messages)
          end
        end

        def update
          authorize @assignment, policy_class: ::Premises::PremiseUserPolicy
          if @assignment.update(assignment_params)
            render_success(data: assignment_payload(@assignment))
          else
            render_error(errors: @assignment.errors.full_messages)
          end
        end

        def destroy
          authorize @assignment, policy_class: ::Premises::PremiseUserPolicy
          @assignment.destroy!
          render_success(message: "Assignment removed successfully")
        end

        private

        def set_assignment
          @assignment = PremiseUser.find(params[:id])
        rescue ActiveRecord::RecordNotFound
          render_error(message: "Assignment not found", status: :not_found)
        end

        def assignment_params
          params.require(:premise_assignment).permit(:premise_id, :user_id, :role, :email)
        end

        def member_user_params
          params.require(:user).permit(:email, :password, :password_confirmation, :name, :phone_number)
        end

        def assignment_payload(assignment)
          {
            id: assignment.id,
            premise_id: assignment.premise_id,
            user_id: assignment.user_id,
            role: assignment.role,
            created_at: assignment.created_at,
            updated_at: assignment.updated_at,
            user_details: {
              name: assignment.user.name,
              email: assignment.user.email
            },
            premise_details: {
              name: assignment.premise.name,
              slug: assignment.premise.slug
            }
          }
        end
      end
    end
  end
end
