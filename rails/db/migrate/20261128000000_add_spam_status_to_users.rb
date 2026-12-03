class AddSpamStatusToUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :users, :spam_status, :string, default: 'unreviewed', null: false
  end
end
