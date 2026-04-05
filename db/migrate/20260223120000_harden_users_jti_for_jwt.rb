# frozen_string_literal: true

class HardenUsersJtiForJwt < ActiveRecord::Migration[8.1]
  def up
    require 'securerandom'

    users_without_jti = execute("SELECT id FROM users WHERE jti IS NULL OR jti = ''")
    users_without_jti.each do |row|
      execute("UPDATE users SET jti = '#{SecureRandom.uuid}' WHERE id = #{row['id']}")
    end

    remove_index :users, :jti if index_exists?(:users, :jti)
    change_column_default :users, :jti, ''
    change_column_null :users, :jti, false
    add_index :users, :jti, unique: true
  end

  def down
    remove_index :users, :jti if index_exists?(:users, :jti)
    change_column_null :users, :jti, true
    change_column_default :users, :jti, nil
    add_index :users, :jti
  end
end
