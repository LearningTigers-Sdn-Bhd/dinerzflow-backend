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
            role: { type: :integer, enum: [0, 1, 2, 3], description: '0: member, 1: super_admin, 2: admin, 3: organizer' }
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
        premise: {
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
            updated_at: { type: :string, format: 'date-time' }
          }
        },
        premise_input: {
          type: :object,
          properties: {
            'premise[name]': { type: :string },
            'premise[slug]': { type: :string },
            'premise[description]': { type: :string },
            'premise[active_status]': { type: :boolean },
            'premise[webhook_url]': { type: :string }
          },
          required: ['premise[name]', 'premise[slug]']
        },
        premise_assignment: {
          type: :object,
          properties: {
            id: { type: :integer },
            premise_id: { type: :integer },
            user_id: { type: :integer },
            role: { type: :string },
            user_details: {
              type: :object,
              properties: {
                name: { type: :string, nullable: true },
                email: { type: :string }
              }
            },
            premise_details: {
              type: :object,
              properties: {
                name: { type: :string },
                slug: { type: :string }
              }
            }
          }
        },
        premise_assignment_input: {
          type: :object,
          properties: {
            'premise_assignment[premise_id]': { type: :integer },
            'premise_assignment[user_id]': { type: :integer },
            'premise_assignment[role]': { type: :string, enum: ['member', 'admin', 'owner'] }
          },
          required: ['premise_assignment[premise_id]', 'premise_assignment[user_id]', 'premise_assignment[role]']
        }
      }
    }
  end
end
