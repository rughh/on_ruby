# frozen_string_literal: true

module Admin
  # The pages for the organizers of a community. SuperAdmin inherits from these controllers
  # and includes AllCommunities.
  class ApplicationController < ::ApplicationController
    prepend_view_path Rails.root.join('app/views_2026')
    layout 'admin'

    before_action :authenticate_area!
    before_action { I18n.locale = :en }

    helper_method :area, :all_communities?

    private def authenticate_area! = authenticate_admin_user!

    # The namespace of the routes, for links like [:edit, area, event]
    private def area = :admin

    private def all_communities? = false

    private def records(model) = model.all

    private def find_record(model)
      records = records(model)
      model.respond_to?(:from_param) ? records.from_param(params[:id]) : records.find(params[:id])
    end

    private def list(records) = records.page(params[:page]).per(30)

    # Columns are names or, for other tables, attributes like User.arel_table[:name]
    private def search(records, *columns)
      return records if params[:q].blank?

      term = "%#{records.klass.sanitize_sql_like(params[:q].strip)}%"
      columns = columns.map { |column| column.is_a?(Symbol) ? records.klass.arel_table[column] : column }
      records.where(columns.map { |column| column.matches(term) }.reduce(:or))
    end

    private def save(record, path = index_path)
      if record.save
        redirect_to (path.respond_to?(:call) ? path.call : path), notice: 'Saved.'
      else
        render :form, status: :unprocessable_content
      end
    end

    private def remove(record)
      record.destroy!
      redirect_to index_path, notice: 'Deleted.'
    end

    private def index_path = { action: :index, community: params[:community].presence }

    # The field for people sends "Ada Lovelace (42)"
    private def with_user_id(attributes)
      attributes[:user_id] = attributes[:user_id].to_s[/\A\d+\z|(?<=\()\d+(?=\)\z)/] if attributes.key?(:user_id)
      attributes
    end
  end
end
