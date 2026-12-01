class CreateCompensationSchema < ActiveRecord::Migration[8.1]
  def change
    enable_extension "citext"
    enable_extension "pg_trgm"
    enable_extension "btree_gist"

    create_table :currencies, id: false do |t|
      t.string :code, limit: 3, null: false, primary_key: true
      t.text :name, null: false
      t.integer :minor_unit_exponent, null: false, limit: 2
    end

    create_table :countries, id: false do |t|
      t.string :code, limit: 2, null: false, primary_key: true
      t.text :name, null: false
      t.string :default_currency_code, limit: 3, null: false
    end
    add_foreign_key :countries, :currencies, column: :default_currency_code, primary_key: :code

    create_table :departments do |t|
      t.citext :name, null: false
      t.timestamps
    end
    add_index :departments, :name, unique: true

    create_table :designations do |t|
      t.citext :name, null: false
      t.timestamps
    end
    add_index :designations, :name, unique: true

    create_table :users do |t|
      t.citext :email, null: false
      t.string :encrypted_password, null: false
      t.string :name, null: false
      t.string :role, null: false, default: "hr_manager"
      t.timestamps
    end
    add_index :users, :email, unique: true

    create_table :organization_settings do |t|
      t.string :reporting_currency, limit: 3, null: false
      t.decimal :default_weeks_per_year, precision: 4, scale: 2, null: false, default: "52.00"
      t.decimal :default_weekly_hours, precision: 4, scale: 2, null: false, default: "40.00"
      t.timestamps
    end
    add_foreign_key :organization_settings, :currencies, column: :reporting_currency, primary_key: :code
    add_check_constraint :organization_settings, "id = 1", name: "organization_settings_singleton"

    create_table :employees do |t|
      t.text :employee_code, null: false
      t.text :first_name, null: false
      t.text :last_name, null: false
      t.citext :email, null: false
      t.references :department, null: false, foreign_key: true
      t.references :designation, null: false, foreign_key: true
      t.string :country_code, limit: 2, null: false
      t.date :joined_on, null: false
      t.string :status, null: false
      t.timestamps
    end
    add_foreign_key :employees, :countries, column: :country_code, primary_key: :code
    add_index :employees, :employee_code, unique: true
    add_index :employees, :email, unique: true
    add_index :employees, :status
    add_index :employees, :country_code
    reversible do |direction|
      direction.up do
        execute <<~SQL
          CREATE INDEX index_employees_search ON employees USING gin (
            (lower(first_name || ' ' || last_name || ' ' || (email::text) || ' ' || employee_code)) gin_trgm_ops
          )
        SQL
      end
      direction.down do
        execute "DROP INDEX IF EXISTS index_employees_search"
      end
    end
    add_check_constraint :employees,
      "status IN ('active', 'on_leave', 'terminated')",
      name: "employees_status_known"

    create_table :compensation_records do |t|
      t.references :employee, null: false, foreign_key: true
      t.decimal :amount, precision: 19, scale: 4, null: false
      t.string :currency_code, limit: 3, null: false
      t.string :pay_frequency, null: false
      t.decimal :weekly_hours, precision: 4, scale: 2
      t.decimal :weeks_per_year, precision: 4, scale: 2
      t.virtual :annual_amount, type: :decimal, precision: 19, scale: 4, stored: true, as: <<~SQL.squish
        CASE pay_frequency
          WHEN 'annual' THEN amount
          WHEN 'monthly' THEN round(amount * 12, 4)
          WHEN 'hourly' THEN round(amount * weekly_hours * weeks_per_year, 4)
        END
      SQL
      t.date :effective_on, null: false
      t.date :superseded_on
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.datetime :created_at, null: false
    end
    add_foreign_key :compensation_records, :currencies, column: :currency_code, primary_key: :code
    add_index :compensation_records, [ :employee_id, :effective_on ], unique: true
    add_index :compensation_records, [ :employee_id, :effective_on ], order: { effective_on: :desc }, name: "index_compensation_records_on_employee_and_recent_date"
    add_index :compensation_records, :employee_id, unique: true, where: "superseded_on IS NULL", name: "index_one_open_compensation_per_employee"
    add_index :compensation_records, [ :currency_code, :annual_amount ], where: "superseded_on IS NULL", name: "index_open_compensation_on_currency_and_annual_amount"
    add_check_constraint :compensation_records, "amount > 0", name: "compensation_records_amount_positive"
    add_check_constraint :compensation_records,
      "pay_frequency IN ('annual', 'monthly', 'hourly')",
      name: "compensation_records_pay_frequency_known"
    add_check_constraint :compensation_records,
      "superseded_on IS NULL OR superseded_on > effective_on",
      name: "compensation_records_window_ordered"
    add_check_constraint :compensation_records, <<~SQL.squish, name: "compensation_records_frequency_factors"
      (
        pay_frequency = 'hourly'
        AND weekly_hours IS NOT NULL
        AND weeks_per_year IS NOT NULL
        AND weekly_hours > 0 AND weekly_hours <= 80
        AND weeks_per_year >= 1 AND weeks_per_year <= 52
      ) OR (
        pay_frequency IN ('annual', 'monthly')
        AND weekly_hours IS NULL
        AND weeks_per_year IS NULL
      )
    SQL

    reversible do |direction|
      direction.up do
        execute <<~SQL
          ALTER TABLE compensation_records
          ADD CONSTRAINT compensation_records_no_overlap
          EXCLUDE USING gist (
            employee_id WITH =,
            daterange(effective_on, superseded_on, '[)') WITH &&
          )
        SQL
      end
      direction.down do
        execute "ALTER TABLE compensation_records DROP CONSTRAINT compensation_records_no_overlap"
      end
    end

    create_table :exchange_rates do |t|
      t.string :base_currency, limit: 3, null: false
      t.string :quote_currency, limit: 3, null: false
      t.decimal :rate, precision: 20, scale: 10, null: false
      t.date :as_of, null: false
      t.text :source, null: false
      t.references :created_by, foreign_key: { to_table: :users }
      t.datetime :created_at, null: false
    end
    add_foreign_key :exchange_rates, :currencies, column: :base_currency, primary_key: :code
    add_foreign_key :exchange_rates, :currencies, column: :quote_currency, primary_key: :code
    add_index :exchange_rates, [ :base_currency, :quote_currency, :as_of ], unique: true, name: "index_exchange_rates_on_pair_and_date"
    add_check_constraint :exchange_rates, "rate > 0", name: "exchange_rates_rate_positive"

    create_table :audit_logs do |t|
      t.references :actor, foreign_key: { to_table: :users }
      t.text :action, null: false
      t.text :record_type, null: false
      t.bigint :record_id, null: false
      t.references :employee, foreign_key: true
      t.jsonb :changeset, null: false, default: {}
      t.datetime :created_at, null: false
    end
    add_index :audit_logs, [ :employee_id, :created_at ]
  end
end
