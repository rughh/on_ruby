# frozen_string_literal: true

module Admin
  class JobsController < ApplicationController
    before_action(only: %i[edit update destroy]) { @job = find_record(Job) }

    def index
      @jobs = list(search(records(Job), :name).order(created_at: :desc).includes(:location))
    end

    def new
      @job = Job.new
      render :form
    end

    def edit
      render :form
    end

    def create
      @job = Job.new(job_params)
      save @job
    end

    def update
      @job.assign_attributes(job_params)
      save @job
    end

    def destroy
      remove @job
    end

    private def job_params
      params.expect(job: %i[name url location_id])
    end
  end
end
