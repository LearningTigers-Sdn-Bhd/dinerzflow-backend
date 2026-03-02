module SwaggerV1Schemas
  def self.components
    {
      securitySchemes: {
        Bearer: {
          type: :apiKey,
          name: 'Authorization',
          in: :header,
          description: 'Type "Bearer <your-token>"'
        }
      },
      schemas: {
        user: {
          type: :object,
          properties: {
            id: { type: :integer, nullable: true },
            email: { type: :string },
            name: { type: :string, nullable: true },
            role: { type: :string, enum: ['member', 'super_admin', 'admin', 'organizer'] }
          }
        },
        login_input: {
          type: :object,
          properties: {
            'user[email]': { type: :string, example: 's@s.com' },
            'user[password]': { type: :string, format: :password, example: '12345678' }
          },
          required: ['user[email]', 'user[password]']
        },
        register_input: {
          type: :object,
          properties: {
            'user[email]': { type: :string, example: 'new_user@example.com' },
            'user[password]': { type: :string, format: :password, example: '12345678' },
            'user[password_confirmation]': { type: :string, format: :password, example: '12345678' },
            'user[name]': { type: :string, example: 'John Doe' },
            'user[phone_number]': { type: :string, example: '1234567890' }
          },
          required: ['user[email]', 'user[password]', 'user[password_confirmation]']
        },
        standard_response: {
          type: :object,
          properties: {
            success: { type: :boolean },
            message: { type: :string },
            data: { '$ref' => '#/components/schemas/user' }
          }
        },
        error_response: {
          type: :object,
          properties: {
            success: { type: :boolean, example: false },
            message: { type: :string },
            errors: { type: :array, items: { type: :string } }
          }
        },
        restaurant: {
          type: :object,
          properties: {
            id: { type: :integer },
            public_id: { type: :string, format: :uuid },
            slug: { type: :string },
            name: { type: :string },
            description: { type: :string, nullable: true },
            active_status: { type: :boolean },
            payment_status: { type: :boolean },
            webhook_url: { type: :string, nullable: true },
            deleted_at: { type: :string, format: 'date-time', nullable: true },
            created_at: { type: :string, format: 'date-time' },
            updated_at: { type: :string, format: 'date-time' },
            custom_labels: { type: :array, items: { '$ref' => '#/components/schemas/custom_label' } }
          }
        },
        restaurant_input: {
          type: :object,
          properties: {
            'restaurant[name]': { type: :string },
            'restaurant[slug]': { type: :string },
            'restaurant[description]': { type: :string },
            'restaurant[active_status]': { type: :boolean },
            'restaurant[webhook_url]': { type: :string },
            'restaurant[custom_labels_attributes]': {
              type: :array,
              items: {
                type: :object,
                properties: {
                  id: { type: :integer, nullable: true },
                  label: { type: :string },
                  _destroy: { type: :boolean, nullable: true }
                }
              }
            }
          },
          required: ['restaurant[name]', 'restaurant[slug]']
        },
        restaurant_assignment: {
          type: :object,
          properties: {
            id: { type: :integer },
            restaurant_id: { type: :integer },
            user_id: { type: :integer },
            role: { type: :string },
            user_details: {
              type: :object,
              properties: {
                name: { type: :string, nullable: true },
                email: { type: :string }
              }
            },
            restaurant_details: {
              type: :object,
              properties: {
                name: { type: :string },
                slug: { type: :string }
              }
            }
          }
        },
        restaurant_assignment_input: {
          type: :object,
          properties: {
            'restaurant_assignment[restaurant_id]': { type: :integer },
            'restaurant_assignment[user_id]': { type: :integer },
            'restaurant_assignment[role]': { type: :string, enum: ['member', 'admin', 'owner'] }
          },
          required: ['restaurant_assignment[restaurant_id]', 'restaurant_assignment[user_id]', 'restaurant_assignment[role]']
        },
        voucher: {
          type: :object,
          properties: {
            id: { type: :integer },
            public_id: { type: :string, format: :uuid },
            name: { type: :string },
            code: { type: :string },
            description: { type: :string, nullable: true },
            voucher_type: { type: :string, enum: ['percentage', 'fixed', 'free_items'] },
            value: { type: :string, format: :decimal, nullable: true },
            active_status: { type: :boolean },
            valid_from: { type: :string, format: 'date-time', nullable: true },
            valid_until: { type: :string, format: 'date-time', nullable: true },
            is_limited: { type: :boolean },
            count_limit: { type: :integer, nullable: true },
            max_redemption: { type: :integer },
            deleted_at: { type: :string, format: 'date-time', nullable: true },
            created_at: { type: :string, format: 'date-time' },
            updated_at: { type: :string, format: 'date-time' }
          }
        },
        voucher_input: {
          type: :object,
          properties: {
            'voucher[name]': { type: :string },
            'voucher[code]': { type: :string },
            'voucher[description]': { type: :string },
            'voucher[voucher_type]': { type: :string, enum: ['percentage', 'fixed', 'free_items'] },
            'voucher[value]': { type: :number, format: :float },
            'voucher[active_status]': { type: :boolean },
            'voucher[valid_from]': { type: :string, format: 'date-time' },
            'voucher[valid_until]': { type: :string, format: 'date-time' },
            'voucher[is_limited]': { type: :boolean },
            'voucher[count_limit]': { type: :integer },
            'voucher[max_redemption]': { type: :integer }
          },
          required: ['voucher[name]', 'voucher[code]', 'voucher[voucher_type]']
        },
        bulk_ids_input: {
          type: :object,
          properties: {
            ids: {
              type: :array,
              items: { type: :string, format: :uuid },
              description: 'Array of public_ids to operate on'
            }
          },
          required: ['ids']
        },
        bulk_action_response: {
          type: :object,
          properties: {
            success: { type: :boolean },
            message: { type: :string }
          }
        },
        customer_label: {
          type: :object,
          properties: {
            id: { type: :integer },
            custom_label_id: { type: :integer },
            label: { type: :string },
            payload: { type: :string },
            value: { type: :string, nullable: true }
          }
        },
        customer: {
          type: :object,
          properties: {
            id: { type: :integer },
            public_id: { type: :string, format: :uuid },
            email: { type: :string, nullable: true },
            phone: { type: :string, nullable: true },
            gender: { type: :string, enum: ['male', 'female', 'other'], nullable: true },
            age: { type: :integer, nullable: true },
            deleted_at: { type: :string, format: 'date-time', nullable: true },
            created_at: { type: :string, format: 'date-time' },
            updated_at: { type: :string, format: 'date-time' },
            labels: { type: :array, items: { '$ref' => '#/components/schemas/customer_label' } }
          }
        },
        customer_input: {
          type: :object,
          properties: {
            'customer[email]': { type: :string },
            'customer[phone]': { type: :string },
            'customer[gender]': { type: :string, enum: ['male', 'female', 'other'] },
            'customer[age]': { type: :integer }
          }
        },
        custom_label: {
          type: :object,
          properties: {
            id: { type: :integer },
            restaurant_id: { type: :integer },
            label: { type: :string },
            payload: { type: :string },
            created_at: { type: :string, format: 'date-time' },
            updated_at: { type: :string, format: 'date-time' }
          }
        },
        custom_label_input: {
          type: :object,
          properties: {
            'custom_label[label]': { type: :string },
            'custom_label[payload]': { type: :string, nullable: true }
          },
          required: ['custom_label[label]']
        },
        customer_label_input: {
          type: :object,
          properties: {
            custom_label_id: { type: :integer },
            value: { type: :string }
          },
          required: ['custom_label_id']
        },
        customer_log: {
          type: :object,
          properties: {
            id: { type: :integer },
            customer_id: { type: :integer },
            action_name: { type: :string },
            action_description: { type: :string, nullable: true },
            created_at: { type: :string, format: 'date-time' }
          }
        },
        customer_log_input: {
          type: :object,
          properties: {
            'customer_log[action_name]': { type: :string },
            'customer_log[action_description]': { type: :string }
          },
          required: ['customer_log[action_name]']
        }
      }
    }
  end
end
