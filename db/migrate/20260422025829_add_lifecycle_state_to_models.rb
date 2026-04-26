# frozen_string_literal: true

class AddLifecycleStateToModels < ActiveRecord::Migration[8.1]
  def up
    # Add lifecycle_state to restaurants
    add_column :restaurants, :lifecycle_state, :string, default: "active", null: false
    execute <<-SQL
      UPDATE restaurants SET lifecycle_state = CASE WHEN active_status = true THEN 'active' ELSE 'archived' END;
    SQL
    remove_column :restaurants, :active_status

    # Add lifecycle_state to vouchers
    add_column :vouchers, :lifecycle_state, :string, default: "active", null: false
    execute <<-SQL
      UPDATE vouchers SET lifecycle_state = CASE WHEN active_status = true THEN 'active' ELSE 'archived' END;
    SQL
    remove_column :vouchers, :active_status

    # Add lifecycle_state to customers
    add_column :customers, :lifecycle_state, :string, default: "active", null: false
    # Customers might not have active_status, but they have deleted_at. 
    # V2 says "lifecycle_state for archive/restore visibility semantics"
    execute <<-SQL
      UPDATE customers SET lifecycle_state = CASE WHEN deleted_at IS NULL THEN 'active' ELSE 'archived' END;
    SQL

    add_index :restaurants, :lifecycle_state
    add_index :vouchers, :lifecycle_state
    add_index :customers, :lifecycle_state
  end

  def down
    add_column :restaurants, :active_status, :boolean, default: true, null: false
    execute <<-SQL
      UPDATE restaurants SET active_status = CASE WHEN lifecycle_state = 'active' THEN true ELSE false END;
    SQL
    remove_column :restaurants, :lifecycle_state

    add_column :vouchers, :active_status, :boolean, default: true, null: false
    execute <<-SQL
      UPDATE vouchers SET active_status = CASE WHEN lifecycle_state = 'active' THEN true ELSE false END;
    SQL
    remove_column :vouchers, :lifecycle_state

    remove_column :customers, :lifecycle_state
  end
end
