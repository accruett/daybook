class EntriesController < ApplicationController
  before_action :set_subscription, only: %i[ new create ]
  before_action :set_entry, only: %i[ show edit update destroy ]
  helper_method :finance_trackers

  def new
    logged_on = date_param || Date.current
    return head :not_found unless @subscription.loggable_on?(logged_on)

    @entry = @subscription.entries.new(logged_on:)
  end

  def create
    data = Entries::PlaceTimes.call(tracker: @subscription.tracker, data: data_params,
      logged_on: date_param)
    @entry = Entries::Create.call(subscription: @subscription, logged_on: date_param,
      data:, source: "web", note: entry_params[:note])

    if @entry.persisted?
      refresh_page notice: "#{@subscription.tracker.name} logged."
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  def edit
  end

  def update
    logged_on = entry_input.key?(:logged_on) ? date_param : @entry.logged_on
    days_moved = logged_on ? (logged_on - @entry.logged_on).to_i : 0
    data = Entries::PlaceTimes.call(tracker: @entry.tracker, data: data_params,
      logged_on:, stored: @entry.data, days_moved:)
    Entries::Update.call(entry: @entry, data:, note: entry_params[:note], logged_on:)

    if @entry.errors.none?
      refresh_page notice: "Entry updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @entry.destroy
    refresh_page notice: "Entry deleted."
  end

  private
    def finance_trackers
      Tracker.built_in.finance.ordered
    end

    def set_subscription
      @subscription = Current.user.tracker_subscriptions.active
        .find_by!(tracker_id: params[:tracker_id])
    end

    def set_entry
      @entry = Current.user.entries.find(params[:id])
    end

    def date_param
      date = params[:date] || entry_input[:logged_on]
      Date.iso8601(date) if date.is_a?(String)
    rescue Date::Error
      nil
    end

    def entry_input
      hash_param(params[:entry])
    end

    def hash_param(value)
      value.is_a?(ActionController::Parameters) ? value : ActionController::Parameters.new
    end

    def entry_params
      entry_input.permit(:note)
    end

    def data_params
      tracker = (@subscription || @entry).tracker
      permitted = tracker.fields.map do |field|
        field["type"] == "duration" ? { field["key"] => %i[ hours minutes ] } : field["key"]
      end
      hash_param(entry_input[:data]).permit(*permitted).to_h
    end
end
