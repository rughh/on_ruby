# frozen_string_literal: true

module Admin
  class MaterialsController < ApplicationController
    before_action(only: %i[edit update destroy]) { @material = find_record(Material) }

    def index
      @materials = list(search(records(Material), :name).order(created_at: :desc).includes(:user, :event))
    end

    def new
      @material = Material.new(event_id: params[:event_id])
      render :form
    end

    def edit
      render :form
    end

    def create
      @material = Material.new(material_params)
      save @material
    end

    def update
      @material.assign_attributes(material_params)
      save @material
    end

    def destroy
      remove @material
    end

    private def material_params
      with_user_id(params.expect(material: %i[name description url user_id event_id topic_id preview_type preview_code]))
    end
  end
end
