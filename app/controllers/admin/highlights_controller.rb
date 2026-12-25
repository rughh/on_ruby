# frozen_string_literal: true

module Admin
  class HighlightsController < ApplicationController
    before_action(only: %i[edit update destroy]) { @highlight = find_record(Highlight) }

    def index
      @highlights = list(search(records(Highlight), :description).order(end_at: :desc))
    end

    def new
      @highlight = Highlight.new
      render :form
    end

    def edit
      render :form
    end

    def create
      @highlight = Highlight.new(highlight_params)
      save @highlight
    end

    def update
      @highlight.assign_attributes(highlight_params)
      save @highlight
    end

    def destroy
      remove @highlight
    end

    private def highlight_params
      params.expect(highlight: %i[description url start_at end_at])
    end
  end
end
